#!/bin/bash
# The app's real code against its invented data, on the Mac: no window, no
# simulator, nothing written in the repo. Takes about a minute.
#
# It goes in scripts/device-test/mac-checks/, next to Checks.swift (the checks,
# YOURS) and any stand-in for what the Mac doesn't have. device-test.json says
# which files stay out (the one with @main, always) and how the app is compiled.
#
# Before it's run, the program goes through the same search as the test app: on
# this Mac there are photos, music and calendars too.

set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
cd "$here/../../.."
settings="$(python3 -B "$here/../check.py" settings)"
eval "$settings"

once="$(mktemp -d)"
trap 'rm -rf "$once"' EXIT
name="device-test-mac-checks"

# A copy: the checks can open up what's private in it, and the repo stays as it is.
files=()
while IFS= read -r folder; do
  mkdir -p "$once/$folder"
  cp -R "$folder/." "$once/$folder/"
  while IFS= read -r file; do
    [ -n "$file" ] && [ -e "$once/$file" ] && rm -rf "${once:?}/$file"
  done <<<"$macLeaveOut"
  while IFS= read -r -d '' file; do files+=("$file"); done < <(find "$once/$folder" -name '*.swift' -print0)
done <<<"$code"
if [ -f "$here/prepare.sh" ]; then bash "$here/prepare.sh" "$once"; fi

sdk="$(xcrun --sdk macosx --show-sdk-path)"
system="$(xcrun --sdk macosx --show-sdk-version | cut -d. -f1)"
read -r -a flags <<<"$macFlags"
if ! xcrun swiftc -Onone -module-name "$(printf '%s' "$product" | tr -c 'A-Za-z0-9' '_')" \
    -target "$(uname -m)-apple-ios$system.0-macabi" -sdk "$sdk" \
    -Fsystem "$sdk/System/iOSSupport/System/Library/Frameworks" -I "$sdk/System/iOSSupport/usr/lib/swift" -L "$sdk/System/iOSSupport/usr/lib/swift" \
    ${flags[@]+"${flags[@]}"} -D APP_SANDBOX -Xlinker -dead_strip_dylibs \
    "${files[@]}" "$here"/*.swift -o "$once/$name" >"$once/build.log" 2>&1; then
  grep "error:" "$once/build.log" | sort -u | head -30 || true
  echo "It doesn't compile for the Mac. What only the iPhone has goes in macChecks.leaveOut, with a stand-in here."
  exit 1
fi

echo "== can it reach anything of this Mac?"
python3 -B "$here/../check.py" binary "$once/$name"

echo "== the checks"
mkdir -p "$once/home/tmp" "$once/home/Library/Application Support" "$once/home/Library/Caches"
status=0
CFFIXED_USER_HOME="$once/home" HOME="$once/home" TMPDIR="$once/home/tmp" "$once/$name" >"$once/out.txt" 2>"$once/errors.txt" || status=$?
grep -E '^(✅|❌|—)' "$once/out.txt" || true
# Its settings can end up in this Mac's own folder, whatever HOME says.
defaults delete "$name" 2>/dev/null || true
if [ "$status" -ne 0 ]; then echo "It stopped halfway:"; tail -5 "$once/errors.txt"; exit 1; fi
if grep -q '^❌' "$once/out.txt"; then exit 1; fi
if ! grep -q '^✅' "$once/out.txt"; then echo "There wasn't one check in it"; exit 1; fi
