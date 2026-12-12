#!/bin/bash
# Mac side of the fork: pull `local` from the fork and, when it moved (or with --force), rebuild "OpenDisplay Dev"
# (the Debug configuration, optimised), sign it ad hoc with a stable designated requirement so Screen Recording
# stays granted, install it to /Applications and relaunch it if it was running. Runs from
# org.opendisplay.dev-rebuild.plist (launchd), after the desktop's sync-fork.sh has pushed.
#   repo: $OD_REPO (default ~/Developer/opendisplay), remote `origin` = the fork
set -euo pipefail
export PATH=/opt/homebrew/bin:/usr/bin:/bin:/usr/sbin:/sbin
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
repo=${OD_REPO:-$HOME/Developer/opendisplay}
app="/Applications/OpenDisplay Dev.app"
built="build/Build/Products/Debug/OpenDisplay Dev.app"
req='designated => identifier "com.peetzweg.opensidecar.mac.debug"'
note() { echo "$*"; osascript -e "display notification \"$*\" with title \"OpenDisplay Dev\"" >/dev/null 2>&1 || true; }

cd "$repo"
git fetch -q origin
git fetch -q upstream --tags 2>/dev/null || true   # tag names for the notification
old=$(git rev-parse HEAD); new=$(git rev-parse origin/local)
if [ "$old" = "$new" ] && [ "${1:-}" != --force ] && [ -d "$app" ]; then echo "up to date"; exit 0; fi
git switch -q local 2>/dev/null || git switch -q -c local origin/local
git reset -q --hard origin/local

xcodegen generate >/dev/null
rm -rf "$built"
if ! xcodebuild -project OpenSidecar.xcodeproj -scheme OpenSidecarMac -configuration Debug -derivedDataPath build \
     CODE_SIGN_IDENTITY=- CODE_SIGN_STYLE=Manual DEVELOPMENT_TEAM= PROVISIONING_PROFILE_SPECIFIER= \
     SWIFT_OPTIMIZATION_LEVEL=-O GCC_OPTIMIZATION_LEVEL=s build > /tmp/opendisplay-dev-build.log 2>&1; then
  note "build failed, kept the installed app (log: /tmp/opendisplay-dev-build.log)"; exit 1
fi
# Sign only the outer app: --deep would re-sign Sparkle's helpers with the app's entitlements and break them.
codesign --force --sign - --requirements "=$req" --entitlements Mac/OpenSidecarMac.entitlements "$built"
codesign --verify --deep --strict "$built"

running=0; pgrep -xq "OpenDisplay Dev" && running=1
[ $running = 1 ] && osascript -e 'quit app "OpenDisplay Dev"' >/dev/null 2>&1 && sleep 3
rm -rf "$app"; ditto "$built" "$app"
[ $running = 1 ] && open -g "$app"
note "rebuilt from $(git describe --tags)"
