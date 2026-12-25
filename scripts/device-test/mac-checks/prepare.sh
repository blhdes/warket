#!/bin/bash
# In the copy only: a program without a bundle has no Info.plist to read the server's address from.
set -euo pipefail
file="$1/warket-ios/warket/Core/APIClient.swift"
sed -i '' 's|Bundle.main.object(forInfoDictionaryKey: "API_BASE_URL") as? String|Optional("https://sandbox.invalid")|' "$file"
grep -q 'sandbox.invalid' "$file"
