#!/bin/bash
# Sends warket to the App Store, one step at a time, from what's in store/.
#
#   store/publish.sh check            # what Apple still misses. Only reads
#   store/publish.sh texts            # name, description, keywords…
#   store/publish.sh review           # contact and notes for App Review, and manual release
#   store/publish.sh shots            # store/screenshots/final/, in every language, or only in one: shots es-ES --go
#   store/publish.sh build            # archives and checks it on this Mac
#   store/publish.sh submit           # sends the version for review
#
# Without --go nothing leaves this Mac: it says what it would send. ⛔ Each --go needs the
# owner's yes, one by one. App Privacy isn't here: its owner publishes it on Apple's page.

set -euo pipefail
cd "$(dirname "$0")/.."

app=6834424963
version=1.0.0
versionID=06462626-b774-4560-a00e-e8a13f49e4fe
archive=store/build/warket.xcarchive

stop() { echo "publish.sh: $1" >&2; exit 1; }
step="${1:-}"; go=""; only=""
for word in "${@:2}"; do
  case "$word" in
    --go) go=1 ;;
    [a-z][a-z]-[A-Z][A-Z]) [ "$step" = shots ] || stop "only shots takes a language"; only="$word" ;;
    *) stop "I don't know «$word»" ;;
  esac
done
buildNumber="$(sed -n 's/^ *CURRENT_PROJECT_VERSION: *"*\([0-9]*\)"*.*/\1/p' warket-ios/project.yml | head -1)"

case "$step" in
  check) asc validate --app "$app" --version "$version" --check-urls --output table ;;

  texts)
    asc metadata validate --dir store/metadata >/dev/null
    if [ -n "$go" ]; then asc metadata apply --app "$app" --version "$version" --dir store/metadata
    else asc metadata apply --app "$app" --version "$version" --dir store/metadata --dry-run --output table; fi ;;

  review)
    # Neither the contact nor the demo key are in git, and neither is shown here.
    source store/contact.env; source store/demo-vault.env
    notes="$(python3 -c 'import sys; print(open("store/review-notes.txt").read().replace("{{DEMO_SHARE_KEY}}", sys.argv[1]))' "$DEMO_SHARE_KEY")"
    case "$notes" in *"{{"*) stop "the notes still have a gap to fill in" ;; esac
    [ ${#notes} -le 4000 ] || stop "the notes are ${#notes} characters, and Apple takes 4,000"
    lists="$(curl -sf -m 20 -H "Authorization: Share $DEMO_SHARE_KEY" https://warket-api.alee-b44.workers.dev/v1/lists | python3 -c 'import json, sys; print(len(json.load(sys.stdin)))')" \
      || stop "the demo vault doesn't answer: Apple would see an empty app"
    echo "The demo vault answers, with $lists lists. The notes are ${#notes} characters. Contact: complete."
    [ -n "$CONTACT_EMAIL" ] && [ -n "$CONTACT_PHONE" ] || stop "store/contact.env isn't complete"
    [ -n "$go" ] || { echo "It would send them, and set the release to manual."; exit 0; }
    asc review details-create --version-id "$versionID" --contact-first-name "Alejandro" --contact-last-name "Gómez Urrea" \
      --contact-email "$CONTACT_EMAIL" --contact-phone "$CONTACT_PHONE" --demo-account-required=false --notes "$notes" --if-exists update >/dev/null
    asc versions update --version-id "$versionID" --release-type MANUAL >/dev/null
    echo "Sent." ;;

  shots)
    if [ -n "$go" ]; then how=(--replace --confirm); else how=(--replace --dry-run); fi
    folders=(store/screenshots/final/${only:-*}/iphone)
    for folder in "${folders[@]}"; do
      [ -d "$folder" ] || stop "there are no pictures yet in $folder"
      for picture in "$folder"/*.png; do
        seen="$(magick identify -format '%wx%h %[opaque]' "$picture")"
        [ "$seen" = "1206x2622 True" ] || stop "$picture is $seen: it has to be 1206x2622, without transparency (True)"
      done
    done
    # A language needs its texts sent first: that's what creates it in the listing.
    for folder in "${folders[@]}"; do
      locale="$(basename "$(dirname "$folder")")"
      asc screenshots upload --app "$app" --version "$version" --locale "$locale" --path "$folder" --device-type IPHONE_61 "${how[@]}"
    done ;;

  build)
    [ -z "$(git status --porcelain)" ] || stop "there are changes that aren't committed"
    echo "warket $version ($buildNumber), from $(git log -1 --format='%h %s')"
    git merge-base --is-ancestor HEAD origin/main || echo "⚠️ this commit isn't in main yet"
    if [ -z "$go" ]; then
      rm -rf "$archive"; mkdir -p store/build
      xcodebuild -project warket-ios/warket.xcodeproj -scheme warket -configuration Release -destination 'generic/platform=iOS' \
        -derivedDataPath store/build/derived -archivePath "$archive" -allowProvisioningUpdates -quiet archive
      built="$archive/Products/Applications/warket.app"
      python3 -B scripts/device-test/check.py same "$built" "$built"
      git rev-parse HEAD >store/build/commit
      echo "Archived in $archive. It would upload it: --go does it."; exit 0
    fi
    [ -d "$archive" ] || stop "there's no archive: run it first without --go"
    [ "$(cat store/build/commit)" = "$(git rev-parse HEAD)" ] || stop "the archive is from another commit: run it again without --go"
    # Homebrew's rsync isn't the one Xcode expects (seen with VILLE).
    PATH="/usr/bin:/bin:/usr/sbin:/sbin:$PATH" xcodebuild -exportArchive -archivePath "$archive" \
      -exportOptionsPlist store/ExportOptions.plist -exportPath store/build -allowProvisioningUpdates
    echo "Uploaded. Apple takes some minutes: asc builds list --app $app" ;;

  submit)
    if [ -n "$go" ]; then asc review submit --app "$app" --version "$version" --build-number "$buildNumber" --wait --confirm
    else asc review submit --app "$app" --version "$version" --build-number "$buildNumber" --dry-run; fi ;;

  *) sed -n '2,13s/^# \{0,1\}//p' "$0"; exit 1 ;;
esac
