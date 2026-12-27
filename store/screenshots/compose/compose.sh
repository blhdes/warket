#!/bin/bash
# The App Store pictures, from the robot's captures: caption, ground, frame and size. Nothing is uploaded.
#
#   store/screenshots/compose/compose.sh                # in every language of the listing
#   store/screenshots/compose/compose.sh es-ES          # only in this one
#   store/screenshots/compose/compose.sh 'StoreShots({"font":"Inter",…})'   # the workshop's line
#
# Reads store/screenshots/raw/en-US/ (device-test.sh shots --go) and leaves
# store/screenshots/final/<language>/iphone/. The app is in English, so the screens are the same in
# all of them. Both are out of git: there are other people's logos in
# them. Without a line it uses DEFAULTS, in shots.js. Drawn with HyperFrames, on this Mac.

set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
store="$(dirname "$here")"
raw="$store/raw/en-US"
stop() { echo "compose.sh: $1" >&2; exit 1; }
# Apple's own frame can't be passed on, so it stays out of the repo.
frame="$HOME/Pictures/Recursos/Marcos iPhone/iPhone 17/iPhone 17/iPhone 17 - Black - Portrait.png"
style=""; locales=()
for word in "$@"; do
  case "$word" in "StoreShots("*) style="${word#StoreShots(}"; style="${style%)}" ;; *) locales+=("$word") ;; esac
done
known="$(node --input-type=module -e "import { LOCALES } from '$here/shots.js'; console.log(Object.keys(LOCALES).join(' '))")"
[ ${#locales[@]} -gt 0 ] || read -ra locales <<<"$known"
for locale in "${locales[@]}"; do case " $known " in *" $locale "*) ;; *) stop "there are no captions in «$locale»: $known" ;; esac; done

plugin="$(ls -d "$HOME"/.claude/plugins/cache/hyperframes/hyperframes/*/skills/hyperframes/scripts/plugin-cli.mjs 2>/dev/null | sort -V | tail -1)"
hyperframes() { if [ -n "$plugin" ]; then node "$plugin" "$@"; else npx hyperframes "$@"; fi; }

names=(); files=()
while read -r name file; do names+=("$name"); files+=("$file"); done < <(node --input-type=module -e "
import { DEFAULTS, names, files } from '$here/shots.js';
const style = { ...DEFAULTS, ...JSON.parse(process.argv[1] || '{}') }, all = files(style);
names(style).forEach((name, place) => console.log(name, all[place]));" "$style")
[ ${#names[@]} -gt 0 ] || stop "that line can't be read"
for file in "${files[@]}"; do [ -f "$raw/$file.png" ] || stop "there's no $file.png: scripts/device-test/device-test.sh shots --go"; done

[ -f "$frame" ] || stop "Apple's frame isn't in $frame (developer.apple.com/design/resources, Product Bezels)"

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
page="$work/page"
mkdir -p "$page"
ln -s "$raw" "$page/raw"
ln -s "$here/../../../warket-ios/warket/Theme/Fonts" "$page/fonts"
mkdir "$page/frames"
cp "$frame" "$page/frames/iphone-17-black.png"
for locale in "${locales[@]}"; do
  final="$store/final/$locale/iphone"
  seconds="$(node "$here/page.mjs" "$page" "$style" "$locale")"
  echo "== $locale: does every caption fit?"
  hyperframes check "$page" --at "$seconds" --json >"$work/check.json" 2>"$work/check.log" || true
  python3 -I "$here/fits.py" "$work/check.json" ${#names[@]} || stop "a caption doesn't fit, or the check didn't run: $(tail -3 "$work/check.log")"
  rm -rf "$page/out"
  hyperframes snapshot "$page" --at "$seconds" --no-end --output "$page/out" >"$work/snapshot.log" 2>&1 || stop "HyperFrames stopped: $(tail -5 "$work/snapshot.log")"
  rm -rf "$final"; mkdir -p "$final"
  second=0
  for name in "${names[@]}"; do
    drawn="$(ls "$page"/out/frame-*-at-"$second".5s.png)"
    # The App Store takes no transparency.
    magick "$drawn" -background white -alpha remove -alpha off -strip "PNG24:$final/$name.png"
    [ "$(magick identify -format '%wx%h' "$final/$name.png")" = "1206x2622" ] || stop "$name.png isn't 1206x2622"
    second=$((second + 1))
  done
  echo "   ✅ ${#names[@]} at 1206x2622, in store/screenshots/final/$locale/iphone/"
done
