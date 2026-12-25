"""The app's test list, whatever it looks like, and the settings of device-test.json.

The list is the source of truth and keeps its own format. All that's needed is
Markdown boxes («- [ ]»). A box's name comes from `checklist.ids`:

  position  C4.12 is section 4, twelfth box. With parts inside a section,
            C10.Q5.2 is section 10, Part Q5, second box. Sections are the
            headings with a number («## 4. Swiping»), or all of them in order if
            none has one. Boxes inside boxes count too, in order.
  number    The number the list already gives each one: «- [ ] **12 ★** …» is 12
            and «**M1**» is M1. A box inside it is 12.1, 12.2… One without a
            number is S3.2: second box of the third heading that has boxes.

Either way a name depends on its place, so boxes are never moved or taken out,
and new ones go at the end of their section.
"""

import json
import re
from dataclasses import dataclass
from functools import cache
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]

# Who does each box. The longest first: «🤖✋» also starts with «🤖».
MARKS = ["🤖✋", "🤖", "📸", "📋", "✋"]
FOR_THE_ROBOT = {"🤖✋", "🤖", "📸"}

# What a box's name looks like: C4.12, C10.Q5.2, 12, 5.3, M1, S3.2.
ID = r"[A-Z]?\d\w*(?:\.\w+)*"

LINE = re.compile(r"^(\s*)[-*] \[([ xX])\] (.*)$")
HEADING = re.compile(r"^(#{2,4}) (.*)$")
SECTION = re.compile(r"(\d+\w?)[.):]\s")


@dataclass
class Box:
    id: str
    mark: str       # «» if nobody has decided it yet
    text: str
    heading: str
    line: int       # From 0
    ticked: bool


@cache
def settings():
    return json.loads((HERE / "device-test.json").read_text())


def place(path):
    """A path of device-test.json: from the repo's root, or with ~."""
    found = Path(path).expanduser()
    return found if found.is_absolute() else ROOT / found


def list_path():
    return place(settings()["checklist"]["path"])


def split_mark(text):
    for mark in MARKS:
        if text.startswith(mark):
            return mark, text[len(mark):].strip()
    return "", text


def read_boxes(text, ids="position", part=None):
    """The boxes of a list, in order."""
    lines = text.splitlines()
    headings = [found for line in lines if (found := HEADING.match(line))]
    has_numbers = any(SECTION.match(found[2]) for found in headings)
    boxes, in_code = [], False
    section, level, piece, count, heading, order, is_new = None, 0, None, 0, "", 0, False
    parent, inside = None, 0

    for number, line in enumerate(lines):
        if line.strip().startswith("```"):
            in_code = not in_code
        if in_code:
            continue
        if found := HEADING.match(line):
            parent, is_new = None, True
            numbered = SECTION.match(found[2])
            if ids == "position" and has_numbers:
                if numbered:
                    section, level, piece, count, heading = numbered[1], len(found[1]), None, 0, found[2]
                elif len(found[1]) <= level:
                    section = None      # «When it's all green», after the last section.
            else:
                piece, heading = None, found[2]
            continue
        if ids == "position" and section and part and (found := re.match(part, line)):
            piece, count = next(filter(None, found.groups()), "?"), 0
            heading = line.split("**")[1] if line.count("**") > 1 else line
            continue
        if not (found := LINE.match(line)):
            continue

        indent, tick, words = found[1], found[2] != " ", found[3]
        mark, words = split_mark(words)
        if is_new and not (ids == "position" and has_numbers):
            order, count, is_new = order + 1, 0, False
            section = str(order)
        if ids == "number":
            own = re.match(r"\*\*([A-Z]?\d+\w*)\b", words)
            if not mark and own:
                # The mark can also go after the number: «**12 ★** 🤖 …».
                rest = words.split("**", 2)
                mark = split_mark(rest[2].strip())[0] if len(rest) > 2 else ""
            if own:
                name = parent = own[1]
                inside = 0
            elif indent and parent:
                inside += 1
                name = f"{parent}.{inside}"
            else:
                count += 1
                name = parent = f"S{order}.{count}"
                inside = 0
        else:
            if section is None:
                continue
            count += 1
            name = ".".join(filter(None, [f"C{section}", piece, str(count)]))
        boxes.append(Box(name, mark, words, heading, number, tick))
    return boxes


def read_checklist():
    path, how = list_path(), settings()["checklist"]
    if not path.exists():
        print(f"   the test list isn't at {path}")
        return []
    return read_boxes(path.read_text(), how.get("ids", "position"), how.get("part"))


if __name__ == "__main__":
    # The boxes as the scripts see them, to check that the names are right.
    found = read_checklist()
    for box in found:
        print(f"{'x' if box.ticked else ' '} {box.id:<9} {box.mark or '·':<3} {box.text[:90]}")
    counts = {mark: sum(box.mark == mark for box in found) for mark in MARKS + [""]}
    print(f"{len(found)} boxes: " + " · ".join(f"{mark or 'nobody yet'} {count}" for mark, count in counts.items() if count))
