"""What a run of the robot left, by box of the test list.

A check is {"id", "title", "status", "note", "test"}, as the robot writes it
down (SandboxCase.swift). How boxes are named: checklist.py.
"""

import json
import re
import shutil
import subprocess

from checklist import ID, place, settings
from recording import cut

WRITTEN = re.compile(r"^(checks|moments)__")
PICTURE = re.compile(rf"^({ID}|lost)__(.+)$")
# Xcode puts «_0_<UUID>» into each name, before what it takes for its extension. In
# «C4.6__after» that's «.6__after»: it comes out as «C4_0_<UUID>.6__after.png».
ADDED = re.compile(r"_\d+_[0-9A-Fa-f]{8}(?:-[0-9A-Fa-f]{4}){3}-[0-9A-Fa-f]{12}")
# From fine to wrong. A box is as bad as the worst of its checks.
STATUS = {"skip": "⏭️", "pass": "✅", "review": "👀", "lost": "⚠️", "fail": "❌"}
RANK = list(STATUS)


def checks_folder():
    return place(settings()["robot"]) / "Checks"


def pieces_of(file):
    """A file of checks, cut into its functions."""
    return re.split(r"\n    (?=(?:private )?func )", file.read_text())


def boxes_in(source, words):
    """The boxes named in calls to these functions. In `covers` all of them are
    boxes; in the others, only what goes first."""
    source = re.sub(r"^\s*//.*$", "", source, flags=re.M)
    found = []
    for name, rest in re.findall(rf"\b({words})\(([^\n]*)", source):
        named = re.findall(rf'"({ID})"', rest)
        found += named if name == "covers" else re.findall(rf'^"({ID})"', rest)
    return list(dict.fromkeys(found))


def lost_pictures(items, known):
    """Pictures of the robot that no box got: the report must never lose them quietly."""
    return [item for item in items if item["exportedFileName"].endswith((".png", ".jpg", ".jpeg", ".heic")) and item["exportedFileName"] not in known]


def shrink(source, target):
    """A smaller copy: a whole screen weighs megabytes, and there can be hundreds."""
    made = subprocess.run(["sips", "-s", "format", "jpeg", "-Z", "1300", source, "--out", target], capture_output=True, text=True)
    if made.returncode:
        print(f"   couldn't read the picture {source.name}: {made.stderr.strip()}")


def read_attachments(run):
    """The checks of each test, and the pictures of each box."""
    written, pictures = {}, {}
    folder = run / "attachments"
    if not (folder / "manifest.json").exists():
        return written, pictures
    shots = run / "pictures"
    shutil.rmtree(shots, ignore_errors=True)   # Made again each time, from the attachments.
    shots.mkdir()
    for test in json.loads((folder / "manifest.json").read_text()):
        name = test["testIdentifier"].removesuffix("()")
        items, moments, last_seen, known = test.get("attachments", []), [], [], set()
        for item in items:
            source = folder / item["exportedFileName"]
            title = re.sub(r"\.(?:png|jpe?g|heic|json)$", "", ADDED.sub("", item["suggestedHumanReadableName"]))
            if found := WRITTEN.match(title):
                things = json.loads(source.read_text())
                if found[1] == "moments":
                    moments += things
                else:
                    written.setdefault(name, []).extend(check | {"test": name} for check in things)
            elif found := PICTURE.match(title):
                stem = re.sub(r"[^\w.-]+", "-", f"{found[1]}__{found[2]}__{name}")[:120]
                # Two of the same name in one test: both stay.
                file = next(file for n in range(1, 999) if not (file := shots / f"{stem}{f'-{n}' if n > 1 else ''}.jpg").exists())
                shrink(source, file)
                known.add(item["exportedFileName"])
                if found[1] == "lost":
                    last_seen.append((found[2], file.name))
                else:
                    pictures.setdefault(found[1], []).append((found[2], file.name))
        if missed := lost_pictures(items, known):
            print(f"   ⚠️ {name}: {len(missed)} pictures without a box, like «{missed[0]['suggestedHumanReadableName']}»")
        for moment, file in cut(folder, items, moments, shots, name):
            pictures.setdefault(moment["id"], []).append((moment["name"], file))
        # What was in front when the robot stopped goes with the boxes it didn't get to.
        for check in written.get(name, []):
            if check["status"] == "lost":
                pictures.setdefault(check["id"], []).extend(last_seen)
    return written, pictures


def read_troubles(run):
    """Why Xcode says that each test stopped, for those that did."""
    troubles = {}

    def look(node):
        if node["nodeType"] == "Test Case" and node.get("result") == "Failed":
            told = [child["name"] for child in node.get("children", []) if child["nodeType"] == "Failure Message"]
            troubles[node["nodeIdentifier"].removesuffix("()")] = told[0] if told else "Xcode doesn't say why"
        for child in node.get("children", []):
            look(child)

    if (run / "tests.json").exists():
        for node in json.loads((run / "tests.json").read_text())["testNodes"]:
            look(node)
    return troubles


def not_reached(run, written, troubles):
    """What the robot couldn't say itself: the boxes of the tests that iOS or
    Xcode cut short or never ran, and the ones left halfway when a test stopped.
    Without this they'd be missing from the page, or look finished."""
    asked = run / "wanted.txt"
    wanted = set(asked.read_text().split()) if asked.exists() else set()

    for file in sorted(checks_folder().glob("S*.swift")):
        pieces = pieces_of(file)
        shared = [box for piece in pieces if not piece.startswith("func test") for box in boxes_in(piece, "covers")]
        for piece in pieces:
            found = re.match(r"func (test\w+)\(\)", piece)
            name = f"{file.stem}/{found[1]}" if found else ""
            if name and name not in written and {file.stem, name} & wanted:
                why = troubles.get(name, "it never ran")
                for box in boxes_in(piece, "covers") or shared:
                    yield {"id": box, "title": "Its test left nothing", "status": "lost", "note": f"{name}: {why}", "test": name}
            elif name in written and name in troubles:
                done = [check for check in written[name] if check["status"] != "lost"]
                last = done[-1]["title"] if done else ""
                # Only what comes after the last thing it wrote down, if that can be found.
                rest = piece.split(last, 1)[1] if last and last in piece else piece
                for box in boxes_in(rest, "check|note|audit"):
                    if any(check["id"] == box for check in done):
                        yield {"id": box, "title": "The robot stopped before the rest of this one", "status": "lost", "note": troubles[name], "test": name}


def worst_of(checks):
    return max((check["status"] for check in checks), key=RANK.index)


def who_covers():
    """The tests that answer each box, from what the robot's code promises."""
    tests = {}
    for file in sorted(checks_folder().glob("S*.swift")):
        pieces = pieces_of(file)
        # A test without boxes of its own answers the ones of the function they all share.
        shared = [box for piece in pieces if not piece.startswith("func test") for box in boxes_in(piece, "covers")]
        for piece in pieces:
            if found := re.match(r"func (test\w+)\(\)", piece):
                for box in boxes_in(piece, "covers") or shared:
                    tests.setdefault(box, set()).add(f"{file.stem}/{found[1]}")
    return tests
