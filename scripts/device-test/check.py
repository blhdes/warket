#!/usr/bin/env python3
"""Everything that's checked before the iPhone is touched.

  check.py settings             device-test.json, for device-test.sh
  check.py robot                does the robot look for things that exist?
  check.py safety APP ROBOT     can the built test app reach anything real?
  check.py binary FILE          the same for one program (mac-checks/run.sh)
  check.py same BEFORE AFTER    two App Store builds: is it still the same app?

`safety` says no to everything it knows that isn't in `safety.mayCall` of
device-test.json, each with its reason:
  {"kind": "pasteboard", "why": "it only copies invented text"}
  {"kind": "music", "only": "MusicLibraryRequestable", "why": "a name, it reads nothing"}
With `only`, the calls that don't match it are still a no.
"""

import json
import plistlib
import re
import shlex
import subprocess
import sys
from pathlib import Path

from checklist import FOR_THE_ROBOT, ROOT, list_path, place, read_checklist, settings
from results import boxes_in, checks_folder

# ── What can reach something real ────────────────────────────────────────────

# Each kind: how its calls look in a built program (as they are, and with
# Swift's names spelled out), and the frameworks it can't do without.
KINDS = {
    "photos": (r"\bPH(?!ASE)[A-Z]\w+|PhotosUI\.|PhotosPicker", ["Photos", "PhotosUI", "_PhotosUI_SwiftUI"]),
    "music": (r"MusicKit\.\w*(?:Library|Authorization|Player|Request|Subscription)\w*|MusicKit\..*\.with\(|\bMP(?:MediaQuery|MediaLibrary|MusicPlayer\w*|MediaPicker\w*)\b", ["MediaPlayer"]),
    "contacts": (r"\bCN(?:Contact|Mutable|Group|Container|SaveRequest|ChangeHistory)\w*|ContactAccessButton", ["Contacts", "ContactsUI", "_ContactsUI_SwiftUI"]),
    "calendar": (r"\bEK(?:Event|Reminder|Calendar|Source)\w*", ["EventKit", "EventKitUI"]),
    "health": (r"\bHK[A-Z]\w+", ["HealthKit", "HealthKitUI"]),
    "location": (r"\bCL(?:LocationManager|LocationUpdate|Monitor|Geocoder|BackgroundActivitySession)\b|LocationButton", []),
    "camera and microphone": (r"\bAVCapture\w+|\bUIImagePickerController\b|VNDocumentCamera\w+|DataScannerViewController|\bAVAudio(?:Recorder|Application)\b|\bSFSpeech\w+|SpeechAnalyzer", []),
    "internet": (r"\bNSURLSession\w*|\bNSURLConnection\b|\bURLSession\b|\bNW(?:Connection|Listener|Browser)\b|\bnw_connection\w*|\bWKWebView\b|WebKit\.WebView|AsyncImage|\bLPMetadataProvider\b|SFSafariViewController|CFReadStreamCreateForHTTP|\bgetaddrinfo\b|\bMK(?:MapView|LocalSearch\w*|Directions)\b|MapKit\.Map\b", ["WebKit", "SafariServices"]),
    "purchases": (r"\bSK(?:Payment|Product|StoreReview)\w*|StoreKit\.\w+|RequestReviewAction", ["StoreKit", "_StoreKit_SwiftUI"]),
    "icloud": (r"\bCK(?:Container|Database|SyncEngine|Record)\w*|\bNSUbiquitousKeyValueStore\b|\bNSPersistentCloudKit\w+|\bNSMetadataQuery\b", ["CloudKit"]),
    "sharing": (r"\bUIActivityViewController\b|SwiftUI\.ShareLink|\bUIDocumentInteractionController\b|\bMF(?:Mail|Message)Compose\w+", ["MessageUI"]),
    "files": (r"\bUIDocument(?:Picker|Browser)\w+|fileImporter|fileExporter", []),
    "notifications": (r"\bUNUserNotificationCenter\b", ["UserNotifications"]),
    "keychain": (r"\bSecItem(?:Add|CopyMatching|Update|Delete)\b", []),
    "pasteboard": (r"\bUIPasteboard\b|PasteButton", []),
    "devices around": (r"\bCB(?:Central|Peripheral)Manager\b|\bHMHomeManager\b|\bMCSession\b|\bNISession\b|\bCM(?:MotionActivity|Pedometer|Altimeter)\w*", ["CoreBluetooth", "HomeKit", "MultipeerConnectivity"]),
    "tracking": (r"\bATTrackingManager\b|\bASIdentifierManager\b", ["AppTrackingTransparency", "AdSupport"]),
}


class Unsafe(Exception):
    pass


def ask(*command):
    done = subprocess.run([str(word) for word in command], capture_output=True, text=True, errors="replace")
    if done.returncode:
        raise Unsafe(f"{Path(command[-1]).name} can't be read: {done.stderr.strip()[:200]}")
    return done.stdout


def is_program(path):
    # Read whole, with no pipe in between: `| grep -q` with pipefail misses things in long outputs.
    return path.is_file() and not path.is_symlink() and "Mach-O" in ask("file", "-b", path)


def calls_of(binary):
    """The names it asks other libraries for: as they are, and spelled out."""
    raw = ask("nm", "-u", binary)
    told = subprocess.run(["xcrun", "swift-demangle", "-compact"], input=raw, capture_output=True, text=True)
    if told.returncode:
        raise Unsafe(f"the Swift names of {binary.name} can't be read: {told.stderr.strip()[:200]}")
    # `_OBJC_CLASS_$_PHAsset` and `_PHAsset…` → `PHAsset`, so that every name starts at a word's edge.
    return [re.sub(r"^_(?:OBJC_(?:META)?CLASS_\$_)?", "", line.strip()) for line in told.stdout.splitlines() if line.strip()]


def look_into(binary, allowed):
    """Problems of one program, and what it may call that was found."""
    calls = calls_of(binary)
    loads = [Path(line.split(" (")[0].strip()).name for line in ask("otool", "-L", binary).splitlines()[1:]]
    problems, noted = [], []
    for kind, (pattern, frameworks) in KINDS.items():
        found = [call for call in calls if re.search(pattern, call)]
        rule = next((rule for rule in allowed if rule["kind"] == kind), None)
        if rule and "only" in rule:
            extra = [call for call in found if not re.search(rule["only"], call)]
        else:
            extra = [] if rule else found
        if extra:
            names = list(dict.fromkeys(match[0].strip() for call in extra if (match := re.search(pattern, call))))
            problems.append(f"{binary.name} calls {kind}: {', '.join(names[:4])}{'…' if len(names) > 4 else ''}")
        elif found:
            noted.append(f"{binary.name} calls {kind}, as device-test.json allows: {rule['why']}")
        if loaded := [name for name in loads if name in frameworks and not rule]:
            problems.append(f"{binary.name} loads {', '.join(loaded)}")
    return problems, noted


def shared_places(bundle, groups):
    """App groups, iCloud and shared keychains: rooms with a door to the real app."""
    problems = []
    signed = subprocess.run(["codesign", "-d", "--entitlements", "-", "--xml", str(bundle)], capture_output=True)
    rights = plistlib.loads(signed.stdout) if signed.returncode == 0 and signed.stdout.strip() else None
    for key, value in (rights or {}).items():
        if key == "com.apple.security.application-groups" or "icloud" in key or "ubiquity" in key:
            names = value if isinstance(value, list) else [str(value)]
        elif key == "keychain-access-groups":
            # Its own one is «TEAM.bundle». Xcode's wildcard is «TEAM.*», which holds nothing by itself.
            own = plistlib.loads((bundle / "Info.plist").read_bytes())["CFBundleIdentifier"]
            names = [name for name in value if not name.endswith((own, ".*"))]
        else:
            continue
        problems += [f"{bundle.name} can get into «{name}»" for name in names if name not in groups]
    return problems, rights is not None


def group_names(binary):
    """Groups written in the code, for builds that aren't signed. Only the long ones can be seen."""
    return set(re.findall(r"\b(?:group|iCloud)\.[A-Za-z0-9-]+(?:\.[A-Za-z0-9-]+)+", ask("strings", "-a", "-", binary)))


def safety(app, robot, has_to_be_signed=False):
    rules, bundle = settings()["safety"], settings()["testBundle"]
    allowed, groups = rules.get("mayCall", []), set(rules.get("groups", []))
    # Written in the app's code, but it has no key to them: iOS doesn't open the door.
    only_names = set(rules.get("groupNames", []))
    if not app.is_dir() or not robot.is_dir():
        raise Unsafe("the app or the robot isn't where it should be")
    if bundle == settings()["realBundle"]:
        raise Unsafe("device-test.json gives the test app the real one's ID")
    for rule in allowed:
        if rule.get("kind") not in KINDS or not rule.get("why"):
            raise Unsafe(f"device-test.json allows something without saying what or why: {rule}")

    problems, noted, programs, is_signed = [], [], 0, True
    for one in [app, *app.rglob("*.appex")]:
        info = plistlib.loads((one / "Info.plist").read_bytes())
        own = info["CFBundleIdentifier"]
        if own != bundle if one == app else not own.startswith(bundle + "."):
            problems.append(f"{one.name} is {own}, not {bundle}")
        # Without these texts iOS closes an app that touches the thing.
        for key in info:
            if key.startswith("NS") and key.endswith("UsageDescription") and key not in rules.get("permissions", []):
                problems.append(f"{one.name} could ask for permission: {key}")
        # With this one iOS could open the test app instead of the real one, or the other way round.
        schemes = [scheme for kind in info.get("CFBundleURLTypes", []) for scheme in kind.get("CFBundleURLSchemes", [])]
        noted += [f"{one.name} answers to «{scheme}://»: the real app must not have the same one" for scheme in schemes]
        found, has_rights = shared_places(one, groups)
        problems += found
        is_signed = is_signed and has_rights

    for folder in (app, robot):
        for file in sorted(folder.rglob("*")):
            if not is_program(file):
                continue
            programs += 1
            found, fine = look_into(file, allowed)
            problems += found
            noted += fine
            problems += [f"{file.name} has the name of a shared place in it: «{name}»" for name in group_names(file) if name not in groups | only_names]
    if programs < 2:
        raise Unsafe("the app or the robot isn't where it should be")

    for line in dict.fromkeys(noted):
        print(f"   · {line}")
    if problems:
        raise Unsafe("\n   ❌ ".join(["it can reach something real:", *dict.fromkeys(problems)]))
    if not is_signed and has_to_be_signed:
        raise Unsafe("it isn't signed, so there's no way to tell which shared places it can get into")
    if not is_signed:
        print("   · not signed: the shared places are looked at again before installing")
    print(f"   no: {bundle} can't, in any of its {programs} programs, and neither can the robot")


# ── Does the robot look for things that exist? ───────────────────────────────

# These would change something on the iPhone, or open another app.
FORBIDDEN = ["resetAuthorizationStatus", "XCUIDevice.shared.appearance", "voiceOverService", "siriService", "XCUIApplication()", "system.open("]
# VoiceOver is the person's own setting. Only this file turns it on, and only a check that
# starts with `try changesSettings()` can use it: that stops without their yes for the run.
VOICE = "Voice.swift"


def without_a_yes(source):
    """The checks of a file that use VoiceOver before asking whether they may."""
    for name, body in re.findall(r"func (\w+)\([^\n]*\{\n(.*?)\n    \}\n", source, re.S):
        used = body.find("Voice(self)")
        if used >= 0 and not 0 <= body.find("try changesSettings()") < used:
            yield name


def robot_problems():
    ours = settings()
    robot = {file: file.read_text() for file in sorted(place(ours["robot"]).rglob("*.swift"))}
    code = "\n".join(file.read_text() for folder in ours["code"] for file in place(folder).rglob("*.swift"))
    strings = {}
    for catalog in ours["catalogs"]:
        if not place(catalog).exists():
            yield f"there's no {catalog}"
            continue
        strings |= json.loads(place(catalog).read_text())["strings"]
    texts, by_variable = 0, 0
    if not robot:
        yield f"there's nothing in {ours['robot']}"

    for file in [*robot, HERE_JSON, *(f for folder in ours["code"] for f in place(folder).rglob("Sandbox*.swift"))]:
        if left := re.search(r"__[A-Z][A-Z_]+__", file.read_text()):
            yield f"{file.name}: {left[0]} was never filled in"

    allowed_apps = {"SandboxCase.bundleIdentifier", f'"{ours["testBundle"]}"', *(f'"{app}"' for app in ours["safety"].get("mayLookAt", []))}
    for file, source in robot.items():
        source = re.sub(r"^\s*//.*$", "", source, flags=re.M)

        # The texts asked for by name, and the lists of them.
        keys = re.findall(r'\bt\("((?:[^"\\]|\\.)*)"', source)
        for found in re.findall(r'\[((?:"[^"]*",?\s*)+)\]\.\w+(?:\(where:)? ?\{[^}\n]*\bt\(\$0', source):
            keys += re.findall(r'"([^"]*)"', found)
        for name in set(re.findall(r"\bt\((\w+)\[", source)):
            for found in re.findall(rf"let {name} = \[(.*?)\]", source, flags=re.S):
                keys += re.findall(r'"([^"]*)"', found)
        by_variable += len(re.findall(r"(?<!func )\bt\((?![\"$])\w", source))
        for key in dict.fromkeys(k.replace('\\"', '"') for k in keys):
            texts += 1
            if not ours["catalogs"]:
                # An app in one language: its texts are only in its code.
                if f'"{key}"' not in code:
                    yield f"{file.name}: «{key}» isn't in the app's code"
                continue
            if key not in strings:
                yield f"{file.name}: «{key}» isn't in the catalog"
                continue
            if strings[key].get("shouldTranslate") is False:
                continue
            translations = strings[key].get("localizations", {})
            missing = [language for language in ours["languages"] if not translations.get(language)]
            if missing:
                yield f"{file.name}: «{key}» isn't translated to {', '.join(missing)}"

        # Names like "home.start", also when they end in a variable.
        bare = re.sub(r'\bt\("(?:[^"\\]|\\.)*"', "", source)
        for name in set(re.findall(r'"([a-z][A-Za-z0-9]*(?:\.[A-Za-z0-9]+)+)"', bare) + re.findall(r'"((?:[a-z][A-Za-z0-9]*\.)+)\\\(', bare)):
            if not name.startswith(("com.", ours["testBundle"], "public.")) and f'"{name}' not in code:
                yield f"{file.name}: nothing in the app is called {name}"

        for app in re.findall(r"bundleIdentifier: ?([^)\s]+)", source) + re.findall(r"bundleIdentifier = (\S+)", source):
            if app not in allowed_apps:
                yield f"{file.name}: it would open {app}"
        for name in re.findall(r'let (\w+) = XCUIApplication\(bundleIdentifier: ?"com\.apple', source):
            if re.search(rf"\b{name}\b[^\n]*\.(?:tap|doubleTap|press|swipe\w+|typeText|terminate|launch)\(", source):
                yield f"{file.name}: it touches {name}, and it may only look at it"
        for word in FORBIDDEN:
            if word in source and not (word == "voiceOverService" and file.name == VOICE):
                yield f"{file.name}: it uses {word}"
        for name in without_a_yes(source):
            yield f"{file.name}: {name} uses VoiceOver without `try changesSettings()` first"
        if file.name == VOICE and "try robot.changesSettings()" not in source:
            yield f"{file.name}: it turns VoiceOver on without asking whether it may"

    print(f"   {texts} texts and their translations looked up" + (f", and {by_variable} that can't be: their key is in a variable" if by_variable else ""))


def box_problems():
    """The list and the robot must say the same."""
    if not list_path().exists():
        yield f"the test list isn't at {list_path()}"
        return
    boxes = read_checklist()
    names = [box.id for box in boxes]
    for name in sorted({name for name in names if names.count(name) > 1}):
        yield f"two boxes of the list are called {name}"
    marks = {box.id: box.mark for box in boxes}
    covered = {}
    for file in sorted(checks_folder().glob("S*.swift")):
        for name in boxes_in(file.read_text(), "covers|check|note|audit|snap"):
            covered.setdefault(name, file.name)
    from logs import BOXES
    for name, *_ in BOXES:
        covered.setdefault(name, "logs.py")
    for name, file in covered.items():
        if name not in marks:
            yield f"{file}: there's no box {name} in the list"
        elif marks[name] not in FOR_THE_ROBOT:
            yield f"{file}: {name} is the robot's, and the list says {marks[name] or 'nothing'}"
    waiting = [name for name in names if marks[name] in FOR_THE_ROBOT and name not in covered]
    print(f"   {len(covered)} boxes of the list have their check")
    if waiting:
        print(f"   ⚠️ {len(waiting)} are the robot's in the list and have none yet: {', '.join(waiting)}")


def recording_problems():
    """Xcode deletes the recordings of the tests that pass, unless the scheme says
    no. Then the gestures have no pictures, and it isn't seen until they're needed."""
    ours = settings()
    project = place(ours["project"])
    schemes = [file for folder in (project, *project.parent.glob("*.xcodeproj")) for file in folder.glob(f"xcshareddata/xcschemes/{ours['scheme']}.xcscheme")]
    if not schemes:
        yield f"the scheme «{ours['scheme']}» isn't in xcshareddata/xcschemes/, so only one Mac has it"
        return
    test = re.search(r"<TestAction\b[^>]*>", schemes[0].read_text())
    if not test or 'systemAttachmentLifetime = "keepAlways"' not in test[0] or 'preferredScreenCaptureFormat = "screenshots"' in test[0]:
        yield f"the scheme «{ours['scheme']}» doesn't keep the recordings of what goes well: systemAttachmentLifetime = \"keepAlways\" (in XcodeGen, deleteScreenshotsWhenEachTestSucceeds: false)"


def private_problems():
    """An iPhone's ID must never be in a repo. (`\\b` means nothing to git on a Mac.)"""
    found = subprocess.run(["git", "grep", "-lE", "--untracked", r"(^|[^0-9A-Fa-f-])[0-9A-F]{8}-[0-9A-F]{16}($|[^0-9A-Fa-f])"], cwd=ROOT, capture_output=True, text=True)
    for name in found.stdout.splitlines():
        yield f"{name} has what looks like an iPhone's ID in it"


# ── The App Store build ──────────────────────────────────────────────────────

def same(before, after):
    """What changed between two builds of the real app. Its code can't be compared
    byte by byte (each build has its own dates and IDs, and the compiler gives other
    names to its own helpers), so: its files, its Info.plist, what it loads and what
    it calls. And nothing of the test app can be in it."""
    def files(app):
        return {str(file.relative_to(app)) for file in app.rglob("*") if file.is_file() and "_CodeSignature" not in file.parts}

    changes = [f"only {when}: {name}" for when, names in (("before", files(before) - files(after)), ("now", files(after) - files(before))) for name in sorted(names)]
    for name in sorted(files(before) & files(after)):
        old, new = before / name, after / name
        if name.endswith("Info.plist"):
            one, two = (plistlib.loads(file.read_bytes()) for file in (old, new))
            changes += [f"{name}: {key} was {one.get(key)!r} and is {two.get(key)!r}" for key in sorted({*one, *two}) if one.get(key) != two.get(key)]
        elif is_program(old):
            for what, command in (("loads", ("otool", "-L")), ("calls", ("nm", "-u"))):
                one, two = (set(ask(*command, file).splitlines()[1:]) for file in (old, new))
                if one != two:
                    some = [f"+{line.strip()}" for line in sorted(two - one)[:3]] + [f"-{line.strip()}" for line in sorted(one - two)[:3]]
                    changes.append(f"{name}: other {what} (+{len(two - one)} -{len(one - two)}): {' '.join(some)}")
    for file in sorted(after.rglob("*")):
        if is_program(file):
            # Names of source files are only notes for the debugger, that archiving takes out.
            words = "\n".join(line for line in (ask("strings", "-a", "-", file) + ask("nm", "-j", file)).splitlines() if not line.endswith((".swift", ".o")))
            if left := sorted(set(re.findall(r"\w*(?:[Ss]andbox(?:Start|World|Screen|Senses|Share|\.\w+)|SANDBOX_|DeviceTestLog|device-test\.log)\w*", words))):
                changes.append(f"{file.relative_to(after)}: the test app is in it: {', '.join(left[:4])}")
    for change in changes:
        print(f"   ❌ {change}")
    if not changes:
        print("   the same files, Info.plist, libraries and calls, and nothing of the test app")
    return not changes


# ── Doing it ─────────────────────────────────────────────────────────────────

HERE_JSON = Path(__file__).resolve().parent / "device-test.json"


def main():
    what, paths = sys.argv[1] if len(sys.argv) > 1 else "", [Path(path) for path in sys.argv[2:]]
    if what == "settings":
        ours = settings()
        project = ours["project"]
        flat = {key: ours[key] for key in ("app", "testBundle", "realBundle", "scheme", "product", "robot")}
        flat |= {"project": project, "projectFlag": "-workspace" if project.endswith(".xcworkspace") else "-project", "keepRuns": str(ours.get("keepRuns", 1))}
        flat |= {"macLeaveOut": "\n".join(ours.get("macChecks", {}).get("leaveOut", [])), "macFlags": " ".join(ours.get("macChecks", {}).get("flags", [])), "code": "\n".join(ours["code"])}
        store = ours.get("store", {})
        flat |= {"shotsFolder": store.get("folder", "store/screenshots/raw"), "shotPhotos": str(Path(store["photos"]).expanduser()) if store.get("photos") else ""}
        for key, value in flat.items():
            print(f"{key}={shlex.quote(value)}")
    elif what == "robot":
        problems = [*robot_problems(), *box_problems(), *recording_problems(), *private_problems()]
        for problem in problems:
            print(f"   ❌ {problem}")
        sys.exit(1 if problems else 0)
    elif what in ("safety", "binary"):
        try:
            if what == "safety":
                safety(*paths[:2], has_to_be_signed=len(paths) > 2 and paths[2].name == "signed")
            else:
                problems, noted = look_into(paths[0], settings()["safety"].get("mayCall", []))
                for line in noted:
                    print(f"   · {line}")
                if problems:
                    raise Unsafe("\n   ❌ ".join(["it can reach something real:", *problems]))
                print("   it can't reach anything real")
        except (Unsafe, OSError, KeyError, plistlib.InvalidFileException) as why:
            print(f"   ❌ {why}")
            sys.exit(1)
    elif what == "same":
        sys.exit(0 if same(*paths) else 1)
    else:
        sys.exit(__doc__)


if __name__ == "__main__":
    main()
