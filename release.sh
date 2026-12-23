#!/bin/bash
# Publishes a new GitHub release: bash release.sh "English notes" "繁體中文說明"
# 發佈新版到 GitHub Releases：bash release.sh "英文說明" "繁體中文說明"
# Build it on the Mac that holds the "Local Code Signing" certificate: Stackvane's own
# updater only installs a download signed exactly like the copy that is running.
# 請在有「Local Code Signing」憑證的 Mac 上執行：Stackvane 只會安裝簽章跟目前這份一模一樣的新版。
set -euo pipefail
cd "$(dirname "$0")"
source tools/preflight.sh
preflight_release
VERSION=$(sed -n 's/^VERSION="\(.*\)"/\1/p' build.sh)
EN="${1:-Stackvane $VERSION}"
ZH="${2:-}"
NOTES="$EN"
[ -n "$ZH" ] && NOTES="$EN"$'\n\n---\n\n'"$ZH"
bash build.sh --release
gh release create "v$VERSION" Stackvane.dmg Stackvane.zip --title "Stackvane $VERSION" --notes "$NOTES"
echo "Released v$VERSION"

# Homebrew tap：更新 cask 的版本和 sha256。不會自動推上去，確認後再自己 push
CASK=../homebrew-tap/Casks/stackvane.rb
if [ -f "$CASK" ]; then
    SHA=$(shasum -a 256 Stackvane.dmg | cut -d' ' -f1)
    sed -i '' -e "s/^  version \".*\"/  version \"$VERSION\"/" -e "s/^  sha256 \".*\"/  sha256 \"$SHA\"/" "$CASK"
    echo "Updated $CASK. Commit and push it to publish the new version on Homebrew."
fi
