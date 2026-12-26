#!/bin/bash
# The robot goes through the app's test list by itself, on the iPhone and never
# on the simulator. What's this app's own is in device-test.json.
#
# It only installs and opens the test app: the real one's code with invented
# data, which can't reach anything of the iPhone. The real app and its data are
# never touched. This script checks that on the built app every time, and stops
# before installing anything if it isn't so.
#
# Usage (from anywhere):
#   scripts/device-test/device-test.sh             # says what it would do
#   scripts/device-test/device-test.sh build       # builds and checks it, no iPhone needed
#   scripts/device-test/device-test.sh --go        # every section, on the iPhone
#   scripts/device-test/device-test.sh --go 4 S09_Languages S07_Search/test2_tooFast
#   scripts/device-test/device-test.sh --go again  # what went wrong or wasn't reached last time
#   scripts/device-test/device-test.sh --go --settings 10   # the checks that need the iPhone's own
#                                                  # settings changed: ⛔ only with its owner's yes
#   scripts/device-test/device-test.sh settings-back   # puts them back, if a run was cut short
#   scripts/device-test/device-test.sh shots       # the App Store screenshots: says what it would take
#   scripts/device-test/device-test.sh shots --go  # takes them, in every language
#   scripts/device-test/device-test.sh shots --go es-ES ja   # only in these
#   scripts/device-test/device-test.sh report      # writes the last run's page again
#   scripts/device-test/device-test.sh collect     # after the boxes by hand from Xcode: adds
#                                                  # to that page what the real app wrote down
#   scripts/device-test/device-test.sh clean       # which recordings could go, and how much they take
#   scripts/device-test/device-test.sh clean --go  # deletes them: never the reports nor their pictures
#   scripts/device-test/device-test.sh clean all --go   # the last run's too, once it's been looked at
#
# Each run leaves test-results/<date-time>/REPORT.html, out of git. The screenshots
# go to store/screenshots/raw/<language>/, and their recording is deleted.
#
# Needs the iPhone connected and unlocked, with Developer Mode and
# Settings → Developer → Enable UI Automation on. And Do Not Disturb, so no
# call or message gets in the robot's way. With more than one connected,
# IPHONE="18 Pro" picks it by its model. Its ID is never written to a file of the repo.

set -euo pipefail
cd "$(dirname "$0")/../.."
here="scripts/device-test"
derived="build/device-test"

stop() { echo "device-test.sh: $1" >&2; exit 1; }

settings="$(python3 -B "$here/check.py" settings)" || stop "device-test.json can't be read"
eval "$settings"
checks="$robot/Checks"
shots="$robot/StoreShots.swift"
target="$(basename "$robot")"
products="$derived/Build/Products/Sandbox-iphoneos"

# ── What to do ───────────────────────────────────────────────────────────────

last_run() {
  local run
  run="$(find test-results -mindepth 1 -maxdepth 1 -type d -name '20[0-9][0-9]-*' 2>/dev/null | sort | tail -1)"
  [ -n "$run" ] || stop "there are no runs yet in test-results/"
  echo "$run"
}

mode="plan"
go=""
mayChange=""
wanted=()
locales=()
for argument in "$@"; do
  case "$argument" in
    --go) go=1 ;;
    --settings) mayChange=1 ;;
    build|report|collect|clean|shots|settings-back) mode="$argument" ;;
    [a-z][a-z]|[a-z][a-z]-*)
      [ "$mode" = "shots" ] || stop "a language goes after «shots»"
      grep -q "func test_${argument//-/_}()" "$shots" || stop "there's no language $argument in $shots"
      locales+=("$argument") ;;
    all)
      [ "$mode" = "clean" ] || stop "«all» goes after «clean»"
      keepRuns=0 ;;
    again)
      run="$(last_run)"
      while IFS= read -r test; do wanted+=("$test"); done < <(python3 - "$run/results.json" <<'PY'
import json, sys
print("\n".join(dict.fromkeys(check["test"] for box in json.load(open(sys.argv[1])) for check in box["checks"] if check["status"] in ("fail", "lost"))))
PY
)
      [ -n "${wanted[*]:-}" ] || stop "nothing went wrong in $run" ;;
    [0-9]|[0-9][0-9])
      files=("$checks/S$(printf '%02d' "$((10#$argument))")_"*.swift)
      [ -e "${files[0]}" ] || stop "there are no checks for section $argument"
      for file in "${files[@]}"; do wanted+=("$(basename "$file" .swift)"); done ;;
    S[0-9]*)
      file="$checks/${argument%%/*}.swift"
      [ -f "$file" ] || stop "there's no $file"
      case "$argument" in */*) grep -q "func ${argument#*/}()" "$file" || stop "there's no ${argument#*/} in $file" ;; esac
      wanted+=("$argument") ;;
    *) stop "what is «${argument}»? The usage is at the top of the script" ;;
  esac
done
if [ -n "$go" ] && [ "$mode" = "plan" ]; then mode="go"; fi
if [ ${#wanted[@]} -eq 0 ] && [ "$mode" != "shots" ]; then
  for file in "$checks"/S*.swift; do
    [ -e "$file" ] || stop "there are no checks yet in $checks"
    if [ -z "$mayChange" ] && grep -q "try changesSettings()" "$file"; then
      echo "· $(basename "$file" .swift) stays out: it changes the iPhone's settings. With its owner's yes, --settings"
      continue
    fi
    wanted+=("$(basename "$file" .swift)")
  done
fi
if [ -z "$mayChange" ] && [ ${#wanted[@]} -gt 0 ]; then
  for check in "${wanted[@]}"; do
    if grep -q "try changesSettings()" "$checks/${check%%/*}.swift"; then stop "$check changes the iPhone's settings: only with its owner's yes, and then --settings"; fi
  done
fi

# What a file of checks says it does: the paragraph under its name.
about() {
  awk '/^\/\/ *$/ { if (line) exit; blanks++; next } !/^\/\// { exit }
       blanks > 1 { sub(/^\/\/ +/, ""); line = line (line ? " " : "") $0 } END { print line }' "$checks/$1.swift"
}

# ── The iPhone ───────────────────────────────────────────────────────────────

# Its ID, what it is, and what's missing to use it, one per line. Nothing if there's none.
find_iphone() {
  local list id
  list="$(mktemp)"
  xcrun devicectl list devices --json-output "$list" >/dev/null
  # The list can be old (it said there was no Developer Mode when there was):
  # asking the iPhone itself brings it up to date.
  id="$(read_iphone "$list" | head -1)"
  if [ -n "$id" ] && [ "$id" != "several" ] && xcrun devicectl device info details --device "$id" >/dev/null 2>&1; then
    xcrun devicectl list devices --json-output "$list" >/dev/null
  fi
  read_iphone "$list"
  rm -f "$list"
}

read_iphone() {
  python3 - "$1" "${IPHONE:-}" <<'PY'
import json, sys
wanted = sys.argv[2].lower()
found = []
for device in json.load(open(sys.argv[1]))["result"]["devices"]:
    hardware, about, link = (device.get(key, {}) for key in ("hardwareProperties", "deviceProperties", "connectionProperties"))
    # Only a real iPhone, never a simulator.
    if (hardware.get("platform"), hardware.get("deviceType"), hardware.get("reality")) != ("iOS", "iPhone", "physical"):
        continue
    model = hardware.get("marketingName") or "iPhone"
    if wanted and wanted not in model.lower():
        continue
    missing = ""
    if link.get("tunnelState") == "unavailable":
        missing = "not connected: plug it in and unlock it"
    elif about.get("developerModeStatus") != "enabled":
        missing = "without Developer Mode: Settings → Privacy & Security → Developer Mode"
    found.append((hardware["udid"], f"{model}, iOS {about.get('osVersionNumber')}", missing))
ready = [one for one in found if not one[2]] or found[:1]
if len(ready) > 1:
    print("several")
    print(" and ".join(one[1] for one in ready))
    print('one of several: say which with IPHONE="…"')
elif ready:
    print("\n".join(ready[0]))
PY
}

# Copies the log an app keeps while it's a test or a Debug build. It only reads.
copy_log() {
  if xcrun devicectl device copy from --device "$udid" --domain-type appDataContainer --domain-identifier "$1" \
      --source Library/Caches/device-test.log --destination "$2" >/dev/null 2>&1; then
    echo "   $(wc -l <"$2" | tr -d ' ') lines of log from $1"
  else
    echo "   no log to copy from $1"
  fi
}

udid=""
case "$mode" in plan|go|collect|shots|settings-back)
  { read -r udid; read -r model; read -r missing; } < <(find_iphone 2>/dev/null) || true
  if [ -z "$udid" ]; then echo "iPhone: none paired with this Mac."
  else echo "iPhone: $model${missing:+, $missing}."
  fi
  if [ "$mode" != "plan" ] && [ "$mode$go" != "shots" ]; then
    [ -n "$udid" ] || stop "there's no iPhone to use"
    [ -z "$missing" ] || stop "the iPhone is $missing"
  fi ;;
esac

# ── Building it, and checking that it's safe ─────────────────────────────────

# «signed» if it's for the iPhone: then its signature says which shared places it can get into.
build() {
  local signed="$1"; shift
  echo "== the texts, names and boxes the robot looks for"
  python3 -B "$here/check.py" robot || stop "the robot and the app or its list don't agree"
  echo "== building «${scheme}»"
  xcodebuild build-for-testing "$projectFlag" "$project" -scheme "$scheme" -configuration Sandbox \
    -derivedDataPath "$derived" -quiet "$@"
  echo "== can it reach anything real?"
  python3 -B "$here/check.py" safety "$products/$product.app" "$products/$target-Runner.app/PlugIns/$target.xctest" "$signed" \
    || stop "NOT installing it"
}

# ── The robot ────────────────────────────────────────────────────────────────

# One robot at a time on this Mac, from before building until the report. Two that
# start together don't see each other while they build, and then each one opens its
# app over the other's. A link, because it's made in one go: where it points says who has it.
turn="${DEVICE_TEST_TURN:-$HOME/Library/Caches/device-test.turn}"

take_turn() {
  local who mine="$$ «${scheme}», since $(date +%H:%M)"
  if ! ln -sn "$mine" "$turn" 2>/dev/null; then
    who="$(readlink "$turn" || true)"
    if ps -p "${who%% *}" -o command= 2>/dev/null | grep -q "device-test"; then stop "another robot is using an iPhone from this Mac, ${who#* }: wait for it"; fi
    # Whoever had it ended without giving it back.
    rm -f "$turn"
    ln -sn "$mine" "$turn" 2>/dev/null || stop "another robot has just started: wait for it"
  fi
  trap leave EXIT
}

# However it ends: first the iPhone's settings, and then the turn.
leave() {
  local code=$?
  put_back || code=1
  rm -f "$turn"
  exit "$code"
}

# ── The iPhone's own settings ────────────────────────────────────────────────

changed=""
change_settings() {
  echo "== the iPhone's settings, only for this run"
  changed=1
  IPHONE_ID="$udid" python3 -B "$here/device_settings.py" on || stop "the iPhone didn't take them"
}

put_back() {
  [ -n "$changed" ] || return 0
  if IPHONE_ID="$udid" python3 -B "$here/device_settings.py" back; then changed=""; return 0; fi
  echo "   ⚠️ the iPhone's settings are NOT back: connect it and run «device-test.sh settings-back»" >&2
  return 1
}

# One launched from Xcode, or by a script from before the turns.
nobody_else() {
  if pgrep -f "xcodebuild (test|test-without-building) " >/dev/null; then stop "another robot is using an iPhone from this Mac: wait for it"; fi
}

# What has to be so before a run.
ready() {
  # Its log has the iPhone's ID in it, and its pictures are nobody else's business.
  git check-ignore -q "$1/x" || stop "${1%%/*}/ has to be in .gitignore first"
  local free
  free="$(df -m . | awk 'NR == 2 { print $4 }')"
  if [ "$free" -lt 10240 ]; then stop "there are only $((free / 1024)) GB free, and the recordings of a pass take several: «clean» first"; fi
  nobody_else
  take_turn
}

# Leaves in a folder what the tests in `wanted` did.
run_robot() {
  local run="$1" only=() check
  for check in "${wanted[@]}"; do only+=("-only-testing:$target/$check"); done
  printf '%s\n' "${wanted[@]}" >"$run/wanted.txt"
  nobody_else
  echo "== on the iPhone: ${wanted[*]}"
  echo "   Leave it unlocked and don't touch it. The first time, iOS asks for its code."
  # It says no when a check fails, and that's for the report.
  TEST_RUNNER_MAY_CHANGE_SETTINGS="${mayChange:+yes}" xcodebuild test-without-building "$projectFlag" "$project" -scheme "$scheme" -configuration Sandbox \
    -destination "platform=iOS,id=$udid" -derivedDataPath "$derived" "${only[@]}" -resultBundlePath "$run/run.xcresult" \
    -test-timeouts-enabled YES -default-test-execution-time-allowance 900 -maximum-test-execution-time-allowance 900 \
    2>&1 | tee "$run/xcodebuild.log" | grep -E "error:|Test Case .*(passed|failed)|\*\* TEST" || true
  [ -d "$run/run.xcresult" ] || stop "Xcode left no results: $run/xcodebuild.log says why"
  if grep -q "Timed out while enabling automation mode" "$run/xcodebuild.log"; then
    stop "the robot didn't start: the iPhone was locked, or asked for its code and nobody typed it within a minute"
  fi
  xcrun xcresulttool get test-results tests --path "$run/run.xcresult" >"$run/tests.json"
  copy_log "$testBundle" "$run/sandbox.log"
}

# The photos of the screenshots, from this Mac to the test app's own folder.
copy_photos() {
  local there
  echo "== copying the photos to «${scheme}»"
  xcrun devicectl device install app --device "$udid" "$products/$product.app" >/dev/null
  xcrun devicectl device copy to --device "$udid" --domain-type appDataContainer --domain-identifier "$testBundle" \
    --source "$shotPhotos" --destination Documents/StorePhotos >/dev/null
  there="$(xcrun devicectl device info files --device "$udid" --domain-type appDataContainer --domain-identifier "$testBundle" \
    --subdirectory Documents/StorePhotos 2>/dev/null | grep -ciE '\.(jpe?g|png|heic)' || true)"
  [ "$there" -ge "$(find "$shotPhotos" -type f ! -name '.*' | wc -l)" ] || stop "only $there photos got to the iPhone"
  echo "   $there photos"
}

take_shots() {
  local run="build/shots" name locale
  [ -f "$shots" ] || stop "there's no $shots"
  wanted=()
  if [ ${#locales[@]} -eq 0 ]; then
    while IFS= read -r name; do locales+=("$name"); done < <(sed -nE 's/.*func test_([A-Za-z_]+)\(\).*/\1/p' "$shots" | tr _ -)
  fi
  [ ${#locales[@]} -gt 0 ] || stop "there are no languages in $shots"
  for locale in "${locales[@]}"; do wanted+=("$(basename "$shots" .swift)/test_${locale//-/_}"); done
  echo "· the App Store screenshots in ${locales[*]} → $shotsFolder/"
  if [ -n "$shotPhotos" ]; then
    [ -d "$shotPhotos" ] || stop "there are no photos in $shotPhotos"
    git check-ignore -q "$shotsFolder/x" || stop "$shotsFolder/ has to be in .gitignore first: there are real photos in them"
  fi
  if [ -z "$go" ]; then echo "This was just the plan: --go takes them."; return; fi
  ready "$run"
  rm -rf "$run"
  mkdir -p "$run"
  build signed -destination "platform=iOS,id=$udid" -allowProvisioningUpdates
  if [ -n "$shotPhotos" ]; then copy_photos; fi
  run_robot "$run"
  xcrun xcresulttool export attachments --path "$run/run.xcresult" --output-path "$run/attachments" >/dev/null
  echo "== the screenshots"
  python3 -B "$here/shots.py" "$run" "$shotsFolder" || stop "not all of them. What the robot did is in $run/run.xcresult"
  # The recordings are only for finding out what went wrong.
  rm -rf "$run"
  echo "   $((SECONDS / 60)) minutes in all"
}

write_report() {
  echo "== the report"
  # Taken out of Xcode's results only while the page is made: a second copy of
  # every recording would take as much again.
  if [ -d "$1/run.xcresult" ]; then
    rm -rf "$1/attachments"
    xcrun xcresulttool export attachments --path "$1/run.xcresult" --output-path "$1/attachments" >/dev/null
  fi
  python3 -B "$here/report.py" "$1"
  if [ -d "$1/run.xcresult" ]; then rm -rf "$1/attachments"; fi
  echo "   $1/REPORT.html"
  local size
  size="$(du -sm test-results | cut -f1)"
  echo "   test-results/ takes $((size / 1024)),$((size % 1024 * 10 / 1024)) GB"
  if [ "$size" -gt 5120 ]; then echo "   ⚠️ It's a lot: «clean» says what can go"; fi
  if [ -t 1 ]; then open "$1/REPORT.html"; fi
}

# The recordings are almost all of it. The report has the pieces that matter, so
# from older runs they can go. Pages, pictures and results stay.
clean() {
  local runs=() run old size total=0
  while IFS= read -r run; do runs+=("$run"); done < <(find test-results -mindepth 1 -maxdepth 1 -type d -name '20[0-9][0-9]-*' 2>/dev/null | sort)
  old=$((${#runs[@]} - keepRuns))
  if [ "$old" -le 0 ]; then echo "Nothing to delete: the last run stays whole. «clean all» takes that one too."; return; fi
  for run in "${runs[@]:0:$old}"; do
    [ -e "$run/run.xcresult" ] || [ -e "$run/attachments" ] || continue
    [ -f "$run/REPORT.html" ] || { echo "· $run has no report: it stays"; continue; }
    # One of the two is usually missing, and `du` complains about it.
    size="$({ du -scm "$run/run.xcresult" "$run/attachments" 2>/dev/null || true; } | tail -1 | cut -f1)"
    total=$((total + size))
    echo "· $run: $size MB of recordings"
    if [ -n "$go" ]; then rm -rf "$run/run.xcresult" "$run/attachments"; fi
  done
  if [ -n "$go" ]; then echo "$total MB deleted. The reports and their pictures are still there."
  else echo "$total MB in all. Nothing deleted yet: «clean --go» does it."
  fi
}

# ── Doing it ─────────────────────────────────────────────────────────────────

case "$mode" in
  plan)
    for check in "${wanted[@]}"; do echo "· $check: $(about "${check%%/*}")"; done
    echo "Only «${scheme}» ($testBundle) is installed and opened, with its invented data."
    echo "This was just the plan: --go does it."
    ;;

  build) build unsigned -destination "generic/platform=iOS" CODE_SIGNING_ALLOWED=NO ;;

  report) write_report "$(last_run)" ;;

  collect)
    run="$(last_run)"
    copy_log "$realBundle" "$run/real.log"
    write_report "$run"
    ;;

  clean) clean ;;

  settings-back) changed=1; put_back ;;

  shots) take_shots ;;

  go)
    ready test-results
    run="test-results/$(date +%Y-%m-%d-%H%M)"
    [ ! -e "$run" ] || run="$run-$(date +%S)"
    mkdir -p "$run"
    build signed -destination "platform=iOS,id=$udid" -allowProvisioningUpdates
    if [ -n "$mayChange" ]; then change_settings; fi
    run_robot "$run"
    put_back || true
    write_report "$run"
    echo "   $((SECONDS / 60)) minutes in all"
    ;;
esac
