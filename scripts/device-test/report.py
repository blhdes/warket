#!/usr/bin/env python3
"""Turns one run of the robot into one page: REPORT.html.

Reads what device-test.sh left in the run's folder:
  wanted.txt     the checks it was for
  tests.json     how each one ended, from Xcode
  attachments/   what the robot wrote down, its pictures and the recordings
  sandbox.log    what the test app wrote down meanwhile
  real.log       the same from the real app in Debug, after the boxes by hand
and the test list, for the text of each box. Beside the page it leaves
results.json, with the same results for Claude and for tick.py. Once a run's
recordings are deleted, the page is made again from there.

Usage: report.py <run folder>
"""

import html
import json
import re
import sys
from datetime import datetime
from pathlib import Path

from checklist import FOR_THE_ROBOT, read_checklist, settings
from logs import by_hand, from_the_robot
from results import RANK, STATUS, not_reached, read_attachments, read_troubles, worst_of

STYLE = """
:root { color-scheme: light dark; font: 16px/1.5 -apple-system, sans-serif }
body { max-width: 1000px; margin: 40px auto 120px; padding: 0 20px }
h1 { font-size: 30px; margin: 0 0 4px } h2 { font-size: 22px; margin: 64px 0 8px }
h3 { font-size: 16px; margin: 32px 0 2px } p { margin: 0 0 8px; opacity: .7 }
ul { margin: 6px 0; padding-left: 0; list-style: none } small { opacity: .65 }
.frames { display: flex; gap: 14px; overflow-x: auto; padding: 8px 0 } figure { margin: 0; flex: none }
img, video { height: 420px; border-radius: 14px; display: block } figcaption { font-size: 13px; opacity: .65 }
.strip img { height: 260px } pre { font-size: 13px; overflow-x: auto; opacity: .85 } summary { cursor: pointer }
"""


def plain(text):
    """The list's Markdown, as plain text."""
    return html.escape(re.sub(r"\[\[[^|\]]*\|?([^\]]*)\]\]|\*\*|`", lambda m: m[1] or "", text))


def frames(pictures):
    out = []
    for name, file in pictures:
        kind = "strip" if "strip" in file else "one"
        media = f'<video src="pictures/{file}" controls muted></video>' if file.endswith(".mp4") else f'<a href="pictures/{file}"><img src="pictures/{file}" loading="lazy"></a>'
        out.append(f'<figure class="{kind}">{media}<figcaption>{html.escape(name)}</figcaption></figure>')
    return f'<div class="frames">{"".join(out)}</div>' if out else ""


def box_part(name, checks, pictures, boxes):
    lines = []
    for check in sorted(checks, key=lambda c: -RANK.index(c["status"])):
        note = f" <small>{html.escape(check['note'])}</small>" if check["note"] else ""
        lines.append(f"<li>{STATUS[check['status']]} {html.escape(check['title'])}.{note}</li>")
    text = plain(boxes[name].text) if name in boxes else "Esta casilla no está en la lista."
    return f"<h3>{name}</h3><p>{text}</p><ul>{''.join(lines)}</ul>{frames(pictures)}"


def page(run, checks, worst, pictures, boxes, log):
    order = {name: place for place, name in enumerate(boxes)}
    answered = sorted(checks, key=lambda name: order.get(name, 9999))
    having = {status: [name for name in answered if worst[name] == status] for status in STATUS}
    left = [box for box in boxes.values() if "✋" in box.mark]
    absent = [box.id for box in boxes.values() if box.mark in FOR_THE_ROBOT and box.id not in checks]

    counts = {status: len(found) for status, found in having.items()}
    summary = f"✅ {counts['pass']} · ❌ {counts['fail']} · ⚠️ {counts['lost']} no llegó · 👀 {counts['review']} para mirar · ✋ {len(left)} a mano"
    if counts["skip"]:
        summary += f" · ⏭️ {counts['skip']} no son para este iPhone"
    if absent:
        summary += f" · {len(absent)} del robot no estaban en esta pasada"
    app = html.escape(settings()["app"])
    out = [f"<h1>{app}, por el robot</h1><p>{run}</p><p>{summary}</p>"]
    for status, title, text in [
        ("fail", "Mal", ""),
        ("lost", "No llegó", "El robot se paró antes de estas. La última imagen es lo que tenía delante."),
        ("review", "Para mirar", "Ninguna máquina sabe si están bien. Una tira son cuatro momentos de un gesto, sacados de la grabación."),
    ]:
        if having[status]:
            out.append(f"<h2>{title}</h2>" + (f"<p>{text}</p>" if text else ""))
            out += [box_part(name, checks[name], pictures.get(name, []), boxes) for name in having[status]]
    if fine := having["pass"] + having["skip"]:
        # With their pictures: they show faults that the checks can't see.
        out.append(f"<h2>Bien</h2><details><summary>{len(fine)} casillas</summary>")
        out += [box_part(name, checks[name], pictures.get(name, []), boxes) for name in fine]
        out.append("</details>")
    if absent:
        out.append(f"<h2>Fuera de esta pasada</h2><p>{', '.join(absent)}</p>")
    if left:
        out.append("<h2>A mano</h2>")
        heading = None
        for box in left:
            if box.heading != heading:
                out.append(f"<h3>{plain(box.heading)}</h3>")
                heading = box.heading
            out.append(f"<p>{box.mark} {box.id} {plain(box.text)}</p>")
    if log:
        out.append("<h2>Lo que apuntó la app real (Debug)</h2>" + log)
    return f'<!doctype html><html lang="es"><meta charset="utf-8"><title>{app} {run}</title><style>{STYLE}</style>' + "\n".join(out), summary


def main():
    run = Path(sys.argv[1])
    try:
        since = datetime.strptime(run.name[:15], "%Y-%m-%d-%H%M").astimezone()
    except ValueError:
        since = None   # Not one of the script's folders: the whole log.

    checks, saved = {}, run / "results.json"
    if saved.exists() and not (run / "attachments/manifest.json").exists():
        # Without this, a run already cleaned would look as if no test had ever run.
        told = json.loads(saved.read_text())
        checks = {box["box"]: box["checks"] for box in told}
        pictures = {box["box"]: box.get("pictures", []) for box in told}
    else:
        written, pictures = read_attachments(run)
        troubles = read_troubles(run)
        for check in [*sum(written.values(), []), *not_reached(run, written, troubles), *from_the_robot(run / "sandbox.log", since, written, troubles)]:
            checks.setdefault(check["id"], []).append(check)
    worst = {name: worst_of(found) for name, found in checks.items()}

    boxes = {box.id: box for box in read_checklist()}
    text, summary = page(run.name, checks, worst, pictures, boxes, by_hand(run / "real.log"))
    (run / "REPORT.html").write_text(text)
    saved.write_text(json.dumps(
        [{"box": name, "status": worst[name], "checks": found, "pictures": pictures.get(name, [])} for name, found in checks.items()], ensure_ascii=False, indent=1))
    print(f"   {summary}")
    for name, status in worst.items():
        if status in ("fail", "lost"):
            print(f"   {STATUS[status]} {name}: {next(check['title'] for check in checks[name] if check['status'] == status)}")


if __name__ == "__main__":
    main()
