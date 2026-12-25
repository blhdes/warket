"""What the app writes down while it works (DeviceTestLog.swift).

Some boxes are answered by those lines and not by the screen: how long something
took, or that nothing was done twice. The two lists are this app's own. Empty,
the report just leaves that part out.
"""

import html
import re
from datetime import datetime

# «Opened again»: only what comes after the test's second launch.
AGAIN = r"(?s)── launch .*── launch .*"

# The box, what it means, its test, the lines there must be, and the ones there mustn't.
#   ("C2.4", "A small import doesn't need the background", "S02_Import/test2", [r"\d+ songs in [\d.]+s"], [r"background task"]),
BOXES = []

# What's worth copying from the real app in Debug, for the 📋 boxes: a title, what
# the lines have in them, and how many of the last ones.
#   ("Import", "[import]", 10),
PARTS = []


def by_test(file, since):
    """The run's part of the log, one piece for each test: {"S04_Deck/test1_…": lines}."""
    pieces = {}
    for launch in re.split(r"(?=── launch )", file.read_text(errors="replace")):
        when = re.match(r"── launch (\S+) ──", launch)
        # Each time the robot opens the app, it says which test it's for.
        test = re.search(r"\[sandbox\] ── .*?(\w+) (test\w+)\]", launch)
        if when and test and (not since or datetime.fromisoformat(when[1].replace("Z", "+00:00")) >= since):
            name = f"{test[1]}/{test[2]}"
            pieces[name] = pieces.get(name, "") + launch
    return pieces


def from_the_robot(file, since, written, troubles):
    """The checks that the log answers, for the tests that wrote something down."""
    if not written or not BOXES:
        return
    if not file.exists():
        print("   without the test app's log, the boxes that it answers are missing")
        return
    pieces = by_test(file, since)
    for box, title, test, wanted, unwanted in BOXES:
        name = next((name for name in written if name.startswith(test)), None)
        if not name:
            continue
        check = {"id": box, "title": title, "test": name}
        if all(done["status"] == "skip" for done in written[name]):
            yield check | {"status": "skip", "note": written[name][0]["note"]}
            continue
        text = pieces.get(name, "")
        found = {line: re.search(line, text) for line in wanted}
        extra = [match[0] for line in unwanted if (match := re.search(line, text))]
        notes = [match[0].splitlines()[-1] for match in found.values() if match]
        notes += [f"Missing: {line.removeprefix(AGAIN)}" for line, match in found.items() if not match]
        notes += [f"It shouldn't say «{line}»" for line in extra]
        status = "pass"
        if extra or not all(found.values()):
            # If the test stopped, the line may be one it never got to.
            status = "lost" if name in troubles and not extra else "fail"
        yield check | {"status": status, "note": " · ".join(notes)}


def by_hand(file):
    """The lines of the real app that the 📋 boxes ask for, to copy them."""
    if not file.exists():
        return ""
    lines = file.read_text(errors="replace").splitlines()
    out = []
    for title, prefix, most in PARTS:
        if mine := [line for line in lines if prefix in line][-most:]:
            out.append(f"<h3>{title}</h3><pre>{html.escape(chr(10).join(mine))}</pre>")
    return "".join(out) or "<p>El registro no tiene ninguna de las líneas que pide la lista.</p>"
