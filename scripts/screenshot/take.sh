#!/bin/bash
# Retakes docs/images/drawer.png, the README screenshot (decision 040). Run it with `make screenshot`.
#
# It shows the installed app with demo data, so nothing personal ends up in the README:
#   1. quits Stache and moves your data folder aside; exports Stache's settings; saves the clipboard text;
#   2. writes demo clips and notes (scripts/screenshot/demo_data.py) and fixed settings;
#   3. picks the sharpest screen, puts a neutral backdrop window on it (Backdrop.swift), opens the
#      drawer there and captures just the drawer;
#   4. always puts your data, settings and clipboard text back, even if a step fails.
#
# Needs: Stache installed in /Applications, and Screen Recording permission for your terminal.
# Only plain text on the clipboard is restored; anything else (an image, files) is lost.
set -euo pipefail

cd "$(dirname "$0")/../.."
# OUT and SIDEBAR_COLLAPSED can be overridden, e.g. to check the collapsed notes rail:
#   OUT=/tmp/rail.png SIDEBAR_COLLAPSED=true scripts/screenshot/take.sh
OUT=${OUT:-docs/images/drawer.png}
SIDEBAR_COLLAPSED=${SIDEBAR_COLLAPSED:-false}
APP=/Applications/Stache.app
DOMAIN=app.stache.Stache
SUPPORT="$HOME/Library/Application Support"
DATA="$SUPPORT/Stache"
BACKUP="$SUPPORT/Stache.backup-screenshot"
FRACTION=0.4

[ -d "$APP" ] || { echo "Stache isn't installed: run make install first." >&2; exit 1; }
if [ -e "$BACKUP" ]; then
    echo "$BACKUP exists: an earlier run didn't finish." >&2
    echo "Check it, move it back to $DATA, then run this again." >&2
    exit 1
fi

WORK=$(mktemp -d)
DEMO=0 # 1 once $DATA holds only demo data
BACKDROP_PID=

quit_stache() {
    # Right after a launch (make install) the app may not answer yet: that's not an error.
    osascript -e 'if application "Stache" is running then tell application "Stache" to quit' >/dev/null 2>&1 || true
    for _ in $(seq 30); do pgrep -x Stache >/dev/null || return 0; sleep 0.1; done
    pkill -x Stache || true
    sleep 0.5
}

# Launches Stache and waits until it runs. Right after `make install` replaced the app,
# macOS can refuse the first launch (error -600) while it registers the new copy: retry.
launch_stache() {
    for _ in $(seq 5); do
        if open -a "$APP" "$@" 2>/dev/null; then
            for _ in $(seq 20); do pgrep -x Stache >/dev/null && return 0; sleep 0.1; done
        fi
        # A failed `open` can still start the app, without our arguments (--open-drawer):
        # quit that copy, or the next try would just find it running.
        quit_stache
        sleep 1
    done
    echo "Couldn't launch Stache." >&2
    return 1
}

restore() {
    status=$?
    set +e # put back as much as possible, whatever fails
    [ -n "$BACKDROP_PID" ] && kill "$BACKDROP_PID" 2>/dev/null || true
    quit_stache
    # Only delete the data folder once it holds demo data: never the real one.
    if [ "$DEMO" = 1 ]; then
        rm -rf "$DATA"
        [ -e "$BACKUP" ] && mv "$BACKUP" "$DATA"
    fi
    # `defaults import` merges, so clear first: keys the script added must not stay behind.
    if [ -s "$WORK/settings.plist" ]; then
        defaults delete "$DOMAIN" 2>/dev/null
        defaults import "$DOMAIN" "$WORK/settings.plist"
    fi
    [ -f "$WORK/clipboard.txt" ] && pbcopy < "$WORK/clipboard.txt"
    rm -rf "$WORK"
    launch_stache
    if [ "$status" = 0 ]; then echo "Updated $OUT"; else echo "Screenshot failed; your data and settings are restored." >&2; fi
}
trap restore EXIT

echo "Building the backdrop helper…"
swiftc -O -swift-version 6 scripts/screenshot/Backdrop.swift -o "$WORK/backdrop"

pbpaste > "$WORK/clipboard.txt" || true
quit_stache
defaults export "$DOMAIN" "$WORK/settings.plist"
[ -e "$DATA" ] && mv "$DATA" "$BACKUP"
DEMO=1

current=$(python3 scripts/screenshot/demo_data.py "$DATA")
defaults write "$DOMAIN" drawerHeightFraction -float "$FRACTION"
defaults write "$DOMAIN" drawerOpacity -float 0.35 # the default (AppSettings.defaultDrawerOpacity)
defaults write "$DOMAIN" drawerScreenMode -string pointer # Backdrop moves the pointer to the chosen screen
defaults write "$DOMAIN" notesSidebarCollapsed -bool "$SIDEBAR_COLLAPSED"
defaults write "$DOMAIN" scratchpadFontSize -float 14
defaults write "$DOMAIN" capturePaused -bool false
defaults delete "$DOMAIN" currentClipID 2>/dev/null || true
printf '%s' "$current" | pbcopy

"$WORK/backdrop" "$FRACTION" > "$WORK/geometry" &
BACKDROP_PID=$!
for _ in $(seq 50); do [ -s "$WORK/geometry" ] && break; sleep 0.1; done
rect=$(cat "$WORK/geometry")
[ -n "$rect" ] || { echo "The backdrop helper didn't start." >&2; exit 1; }

launch_stache --args --open-drawer
sleep 3
screencapture -x -R"$rect" "$WORK/drawer.png"

mkdir -p "$(dirname "$OUT")"
sips -Z 2000 "$WORK/drawer.png" --out "$OUT" >/dev/null
