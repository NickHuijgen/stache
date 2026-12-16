#!/bin/bash
# The review copy of Stache: what reviewer agents use to see and test a PR (decision 047).
#
# It is the current checkout built with another bundle ID (app.stache.Stache.review, shown as
# "Stache Review"). It runs next to the user's Stache without touching it: its own data folder
# (~/Library/Application Support/Stache Review) and settings, a private clipboard, no menu bar icon,
# no top-edge gesture. Its drawer never takes the keyboard and sits behind the user's windows.
#
# A reviewer sees and drives it with the commands below, which Stache carries out on its own drawer.
# No computer use, so no permission prompt. Coordinates are points from the drawer's top-left
# corner; screenshots use one pixel per point, so the numbers match.
#
#   review-app.sh build               build the review copy from the current checkout
#   review-app.sh start [SCREEN]      reset it to demo data and launch it with the drawer open,
#                                     on the screen whose name contains SCREEN (see `screens`)
#   review-app.sh stop                quit it
#   review-app.sh screens             list the connected screens
#   review-app.sh screen SCREEN       reopen the drawer on another screen (it takes that screen's width)
#   review-app.sh open | close        open or close the drawer
#   review-app.sh shot [FILE]         save a screenshot of the drawer (default: build-review/shots/…png)
#   review-app.sh settings [TAB] [FILE]  save an image of a Settings tab (General, Clipboard, Notes)
#   review-app.sh elements            list the drawer's controls, numbered, with their positions
#   review-app.sh press N             press control N (a button)
#   review-app.sh type N TEXT         type TEXT into control N (a search field, the note editor)
#   review-app.sh click X Y [COUNT]   click (COUNT 2 = double-click)
#   review-app.sh key COMBO           press a key: return, escape, down, cmd+shift+], ctrl+tab, …
#   review-app.sh scroll X Y DY       scroll by DY points (positive scrolls down)
#   review-app.sh stache ARGS…        run the `stache` command against the review copy
#   review-app.sh clipboard           print the review copy's private clipboard
set -euo pipefail

cd "$(dirname "$0")/../.."
source scripts/lib/stache-app.sh

REVIEW_ID=app.stache.Stache.review
DERIVED=build-review
REVIEW_APP="$PWD/$DERIVED/Build/Products/Release/Stache.app"
REVIEW_DATA="$HOME/Library/Application Support/Stache Review"

need_app() {
    [ -d "$REVIEW_APP" ] || { echo "The review copy isn't built: run '$0 build' first." >&2; exit 1; }
}

AUTOMATION="$REVIEW_DATA/Automation"

# action NAME [key=value…]: hands one command to the running review copy and prints its answer.
action() {
    need_app
    app_running "$REVIEW_APP" || { echo "The review copy isn't running: run '$0 start' first." >&2; exit 1; }
    mkdir -p "$AUTOMATION"
    local name
    name=$(python3 -c 'import time; print(f"{time.time_ns()}")')
    python3 - "$AUTOMATION" "$name" "$@" <<'PY2'
import json, os, sys
folder, name, action, *pairs = sys.argv[1:]
request = {"action": action}
for pair in pairs:
    key, _, value = pair.partition("=")
    request[key] = int(value) if key in ("index", "count") else float(value) if key in ("x", "y", "dy") else value
tmp = os.path.join(folder, f".{name}.json.tmp")
with open(tmp, "w") as f: json.dump(request, f)
os.rename(tmp, os.path.join(folder, f"{name}.json"))
PY2
    local result="$AUTOMATION/$name.result"
    for _ in $(seq 100); do [ -s "$result" ] && break; sleep 0.05; done
    if [ ! -s "$result" ]; then
        # Take the request back, so a copy that recovers later doesn't replay a stale command.
        rm -f "$AUTOMATION/$name.json"
        echo "The review copy didn't answer. If it hangs, run '$0 stop' and '$0 start'." >&2
        exit 1
    fi
    local status=0
    python3 - "$result" <<'PY2' || status=$?
import json, sys
r = json.load(open(sys.argv[1]))
print(r["output"])
sys.exit(0 if r["ok"] else 1)
PY2
    rm -f "$result"
    return $status
}

review_stache() { STACHE_INSTANCE=review "$REVIEW_APP/Contents/Helpers/stache" "$@"; }

case "${1:-}" in
    build)
        xcodegen generate >/dev/null
        # Signed ad hoc: the review copy never needs the user's signing identity.
        xcodebuild -scheme Stache -configuration Release -derivedDataPath "$DERIVED" \
            PRODUCT_BUNDLE_IDENTIFIER="$REVIEW_ID" STACHE_DISPLAY_NAME="Stache Review" \
            DEVELOPMENT_TEAM= CODE_SIGN_IDENTITY=- build -quiet
        echo "Built the review copy: $REVIEW_APP"
        ;;
    start)
        need_app
        quit_app "$REVIEW_APP" "$REVIEW_ID"
        # Only ever the review copy's own folder and settings: never the user's.
        rm -rf "$REVIEW_DATA"
        defaults delete "$REVIEW_ID" >/dev/null 2>&1 || true
        current=$(python3 scripts/screenshot/demo_data.py "$REVIEW_DATA")
        defaults write "$REVIEW_ID" capturePaused -bool false
        if [ -n "${2:-}" ]; then defaults write "$REVIEW_ID" reviewScreen -string "$2"; fi
        printf '%s' "$current" | review_stache copy
        rm -rf "$PWD/$DERIVED/shots"
        launch_app "$REVIEW_APP" "$REVIEW_ID" --args --open-drawer
        sleep 1
        echo "The review copy is running on demo data, with the drawer open. In computer use it is \"Stache Review\" ($REVIEW_ID)."
        ;;
    screens)
        swift -e 'import AppKit; for s in NSScreen.screens { print("\(s.localizedName): \(Int(s.frame.width))x\(Int(s.frame.height)) points") }'
        ;;
    screen)
        [ -n "${2:-}" ] || { echo "usage: $0 screen SCREEN (part of a name from '$0 screens')" >&2; exit 2; }
        defaults write "$REVIEW_ID" reviewScreen -string "$2"
        action reopen
        sleep 0.6
        ;;
    open) action open ;;
    close) action close ;;
    shot)
        out=${2:-$PWD/$DERIVED/shots/$(date +%H%M%S).png}
        mkdir -p "$(dirname "$out")"
        action screenshot "path=$(cd "$(dirname "$out")" && pwd)/$(basename "$out")"
        ;;
    settings)
        out=${3:-$PWD/$DERIVED/shots/settings-$(date +%H%M%S).png}
        mkdir -p "$(dirname "$out")"
        action settings "text=${2:-General}" "path=$(cd "$(dirname "$out")" && pwd)/$(basename "$out")"
        ;;
    elements) action elements ;;
    press) action press "index=${2:?usage: press N}" ;;
    type) action type "index=${2:?usage: type N TEXT}" "text=${3?usage: type N TEXT}" ;;
    click) action click "x=${2:?usage: click X Y [COUNT]}" "y=${3:?usage: click X Y [COUNT]}" "count=${4:-1}" ;;
    key) action key "key=${2:?usage: key COMBO}" ;;
    scroll) action scroll "x=${2:?usage: scroll X Y DY}" "y=${3:?}" "dy=${4:?}" ;;
    stache)
        need_app
        shift
        review_stache "$@"
        ;;
    clipboard)
        swift -e 'import AppKit; print(NSPasteboard(name: .init("app.stache.review.clipboard")).string(forType: .string) ?? "")'
        ;;
    stop)
        quit_app "$REVIEW_APP" "$REVIEW_ID"
        echo "The review copy has quit."
        ;;
    *)
        sed -n '2,32p' "$0" | sed 's/^# \{0,1\}//'
        exit 2
        ;;
esac
