#!/bin/bash
# Replaces the bundle identifier prefix of this project, com.vsharavin, with your own.
# Usage: scripts/set-bundle-prefix.sh com.yourname
# Apple ties an identifier to one developer account, so a copy of the project cannot be
# signed under the original one.
set -euo pipefail

OLD="com.vsharavin"
NEW="${1:-}"

if [[ ! "$NEW" =~ ^[a-z][a-z0-9-]*(\.[a-z][a-z0-9-]*)+$ ]]; then
    echo "Usage: $0 com.yourname  (lowercase letters, digits and dashes, dot separated)" >&2
    exit 1
fi
if [[ "$NEW" == "$OLD" ]]; then
    echo "That is already the prefix." >&2
    exit 1
fi

cd "$(dirname "$0")/.."

# Only source, config and plist files. Docs, scripts and downloaded models are left alone.
FILES=$(grep -rIl --include='*.swift' --include='*.yml' --include='*.plist' \
    --include='*.entitlements' --include='*.xcconfig' --include='*.json' \
    --exclude-dir=.git --exclude-dir=OfflineModels --exclude-dir='*.xcodeproj' \
    --exclude-dir=.build --exclude-dir=build "$OLD" . || true)

if [[ -z "$FILES" ]]; then
    echo "Nothing to change: no file contains $OLD." >&2
    exit 1
fi

for file in $FILES; do
    sed -i '' "s/$OLD/$NEW/g" "$file"
    echo "updated $file"
done

echo
echo "Done. Next: xcodegen generate (add --spec project-keyboard.yml for the keyboard)."
