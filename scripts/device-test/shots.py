#!/usr/bin/env python3
"""Puts each App Store screenshot in its language's folder.

A language that didn't get to the end keeps the ones it had: half a set of new
ones mixed with old ones would go unseen.

Usage: shots.py RUN FOLDER    (device-test.sh shots calls it)
"""

import json
import re
import shutil
import sys
from pathlib import Path


def tests(nodes):
    for node in nodes:
        if node.get("nodeType") == "Test Case":
            yield node["name"].removeprefix("test_").removesuffix("()").replace("_", "-"), node.get("result")
        yield from tests(node.get("children", []))


def main():
    run, folder = Path(sys.argv[1]), Path(sys.argv[2])
    asked = [line.rpartition("/test_")[2].replace("_", "-") for line in (run / "wanted.txt").read_text().split()]
    results = dict(tests(json.loads((run / "tests.json").read_text())["testNodes"]))
    found = {}
    for test in json.loads((run / "attachments/manifest.json").read_text()):
        for picture in test["attachments"]:
            # Xcode adds `_0_<its number>` to the name.
            if match := re.match(r"shot__([\w-]+?)__([a-z0-9-]+)", picture.get("suggestedHumanReadableName", "")):
                found.setdefault(match[1], {})[match[2]] = run / "attachments" / picture["exportedFileName"]
    wrong = 0
    for locale in asked:
        pictures = found.get(locale, {})
        if results.get(locale) != "Passed" or not pictures:
            wrong += 1
            print(f"   ❌ {locale}: it stopped after {len(pictures)}. The ones from before are still there")
            continue
        target = folder / locale
        shutil.rmtree(target, ignore_errors=True)
        target.mkdir(parents=True)
        for name, file in pictures.items():
            shutil.copy(file, target / f"{name}.png")
        print(f"   ✅ {locale}: {len(pictures)}")
    sys.exit(1 if wrong else 0)


if __name__ == "__main__":
    main()
