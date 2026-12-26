#!/usr/bin/env python3
"""Turns some of the iPhone's accessibility settings on for a run, and puts them back.

They are the person's own settings: device-test.sh only calls this with --settings, which
is their yes for that run. How they were is written down before anything changes, in a
file that goes away once they're back. If a run is cut short (the cable, a Mac that goes
to sleep) the file stays, and «device-test.sh settings-back» finishes the job.

  device_settings.py on     # reads its ID from the environment, IPHONE_ID
  device_settings.py back
"""

import json
import os
import subprocess
import sys
import tempfile
from pathlib import Path

BEFORE = Path(os.environ.get("DEVICE_TEST_SETTINGS", Path.home() / "Library/Caches/device-test.settings.json"))
NAMES = {"contrast": "more contrast", "transparency": "less transparency", "motion": "less motion", "voiceover": "VoiceOver"}
FLAGS = {"contrast": "--increase-contrast", "transparency": "--reduce-transparency", "motion": "--reduce-motion"}


def devicectl(*words):
    """What Apple's own tool answers. Its errors carry the iPhone's ID, so they're told without it."""
    device = os.environ["IPHONE_ID"]
    with tempfile.NamedTemporaryFile(suffix=".json") as answer:
        done = subprocess.run(
            ["xcrun", "devicectl", "device", *words, "--device", device, "--json-output", answer.name],
            capture_output=True, text=True, timeout=60,
        )
        if done.returncode:
            sys.exit(f"device_settings.py: «{' '.join(words)}» failed: {done.stderr.replace(device, 'the iPhone').strip()[:300]}")
        return json.loads(Path(answer.name).read_text())["result"]


def read():
    looks, voice = devicectl("info", "appearance"), devicectl("info", "voiceover")
    return {
        "contrast": bool(looks["increaseContrast"]),
        "transparency": bool(looks["reduceTransparency"]["enabled"]),
        "motion": bool(looks["reduceMotion"]["enabled"]),
        "voiceover": bool(voice["enabled"]),
    }


def put(wanted):
    """Puts them so, and makes sure: False if one of them didn't take it."""
    now = read()
    flags = [word for name, flag in FLAGS.items() if now[name] != wanted[name] for word in (flag, "on" if wanted[name] else "off")]
    if flags:
        devicectl("settings", "appearance", *flags)
    if now["voiceover"] != wanted["voiceover"]:
        devicectl("settings", "voiceover", "--enable" if wanted["voiceover"] else "--disable")
    after = read()
    for name, value in wanted.items():
        if after[name] != value:
            print(f"   ⚠️ {NAMES[name]} is {'on' if after[name] else 'off'}, and it had to be {'on' if value else 'off'}")
    return after == wanted


def back():
    if not BEFORE.exists():
        print("   the iPhone's settings are as they were")
        return True
    if not put(json.loads(BEFORE.read_text())):
        return False
    BEFORE.unlink()
    print("   the iPhone's settings are back as they were")
    return True


def turn_on():
    # One from a run that was cut short: what's on now isn't how the person had it.
    if not back():
        return False
    before = read()
    BEFORE.write_text(json.dumps(before))
    print("   before: " + ", ".join(f"{NAMES[name]} {'on' if value else 'off'}" for name, value in before.items()))
    # VoiceOver is turned on by the robot itself, only for its own check.
    return put({**before, "contrast": True, "transparency": True, "motion": True})


if __name__ == "__main__":
    what = {"on": turn_on, "back": back}.get(sys.argv[1] if len(sys.argv) == 2 else "")
    if not what:
        sys.exit(__doc__)
    sys.exit(0 if what() else 1)
