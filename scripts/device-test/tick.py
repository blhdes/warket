#!/usr/bin/env python3
"""Ticks in the test list what has really been checked, and nothing else.

  🤖    if every test that answers it passed. With something «for a look», also --seen
  📸    once Claude has looked at its pictures: --seen
  📋    once its lines have been read in the log: --seen
  🤖✋  if the robot's half passed, and the other half has been told: --told
  ✋    only what the person says they did and is right: --told

What failed or wasn't reached stays as it is, and it's said. Only «[ ]» turns into
«[x]»: no box is moved, rewritten or taken out, and none is unticked without --untick.

Usage:
  tick.py                                    # the last run: what it would tick
  tick.py --go                               # ticks it
  tick.py test-results/2026-01-31-1200 …     # several runs: for each test, the last one counts
  tick.py --seen C1.3,C4.2 --told C7.1 --go
  tick.py --untick C2.4 --go                 # it was ticked, and now it fails
"""

import argparse
import json
import sys
from pathlib import Path

from checklist import ROOT, list_path, read_checklist
from results import STATUS, who_covers, worst_of


def last_runs():
    found = sorted((ROOT / "test-results").glob("20*/results.json"))
    return [found[-1].parent] if found else []


def merged(runs):
    """{box: {test: its checks}}, where a later run of a test takes the place of an earlier one."""
    boxes = {}
    for run in sorted(runs, key=lambda run: run.name):
        fresh = {}
        for box in json.loads((run / "results.json").read_text()):
            for check in box["checks"]:
                fresh.setdefault(check["test"], {}).setdefault(box["box"], []).append(check)
        for test, answered in fresh.items():
            for box in boxes.values():
                box.pop(test, None)
            for name, checks in answered.items():
                boxes.setdefault(name, {})[test] = checks
    return {name: tests for name, tests in boxes.items() if tests}


def verdict(box, answered, expected, seen, told):
    """Whether to tick it, and why not. «None» if there's nothing to say about it."""
    robot = ""
    if box.mark in ("🤖", "📸", "🤖✋"):
        missing = sorted(expected - answered.keys())
        if not answered and not (box.id in seen or box.id in told):
            return None, "no estaba en estas pasadas"
        worst = worst_of(sum(answered.values(), [])) if answered else "lost"
        if worst in ("fail", "lost"):
            why = next((check["title"] for checks in answered.values() for check in checks if check["status"] == worst), "el robot no la ha hecho")
            return False, f"{STATUS[worst]} {why}"
        if missing:
            return False, f"⚠️ falta por pasar: {', '.join(missing)}"
        if worst == "skip":
            return False, "⏭️ no es para este iPhone"
        if worst == "review" or box.mark == "📸":
            robot = "👀 hay que mirar sus capturas (--seen)" if box.id not in seen else ""
    if box.mark == "📋" and box.id not in seen:
        return None, "📋 hay que leer el registro (--seen)"
    if robot:
        return False, robot
    if "✋" in box.mark and box.id not in told:
        return (False, "✋ le falta la mitad a mano (--told)") if box.mark == "🤖✋" else (None, "✋ a mano (--told)")
    if not box.mark:
        return None, "nadie ha decidido aún quién la hace"
    return True, ""


def main():
    options = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    options.add_argument("runs", nargs="*")
    for name in ("seen", "told", "untick"):
        options.add_argument(f"--{name}", default="")
    options.add_argument("--go", action="store_true")
    asked = options.parse_args()
    seen, told, untick = ({name.strip() for name in getattr(asked, key).split(",") if name.strip()} for key in ("seen", "told", "untick"))

    runs = [Path(run) for run in asked.runs] or last_runs()
    if missing := [str(run) for run in runs if not (run / "results.json").exists()]:
        sys.exit(f"tick.py: there's no results.json in {', '.join(missing)}")
    answered, expected, boxes = merged(runs), who_covers(), read_checklist()
    names = {box.id for box in boxes}
    if unknown := (seen | told | untick) - names:
        sys.exit(f"tick.py: these aren't in the list: {', '.join(sorted(unknown))}")

    lines = list_path().read_text().split("\n")
    changed, waiting, broken, blanks, quiet = [], [], [], [], 0
    for box in boxes:
        fine, why = verdict(box, answered.get(box.id, {}), expected.get(box.id, set()), seen, told)
        if box.ticked:
            if box.id in untick:
                changed.append((box, "[x]", "[ ]"))
            elif fine is False and why[0] in "❌⚠":
                broken.append(f"{box.id}: {why}")
        elif fine:
            changed.append((box, "[ ]", "[x]"))
            if "___" in box.text:
                blanks.append(box.id)
        elif fine is False:
            waiting.append(f"{box.id}: {why}")
        else:
            quiet += 1

    print(f"Pasadas: {', '.join(run.name for run in runs) or 'ninguna'}")
    for what, found in [
        ("Marcadas" if asked.go else "Se marcarían", [box.id for box, _, new in changed if new == "[x]"]),
        ("Desmarcadas" if asked.go else "Se desmarcarían", [box.id for box, _, new in changed if new == "[ ]"]),
    ]:
        if found:
            print(f"{what}: {len(found)} · {', '.join(found)}")
    for what, found in [("Sin marcar", waiting), ("⚠️ Ya estaban marcadas y ahora no salen bien (--untick)", broken)]:
        if found:
            print(f"{what}: {len(found)}")
            print("\n".join(f"  {line}" for line in found))
    if blanks:
        print(f"Tienen huecos por rellenar (___): {', '.join(blanks)}")
    print(f"{sum(box.ticked for box in boxes)} ya lo estaban · {quiet} no tocaban · {len(boxes)} en total")

    if not asked.go:
        print("No se ha cambiado nada: --go lo hace.")
        return
    for box, old, new in changed:
        line = lines[box.line]
        # An «[X]» from another editor counts as ticked too.
        lines[box.line] = line.replace(old, new, 1) if old in line else line.replace("[X]", new, 1)
    if changed:
        list_path().write_text("\n".join(lines))


if __name__ == "__main__":
    main()
