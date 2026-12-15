# Quitting and launching a copy of Stache from scripts. Source it; it defines functions only.
# Two copies can run at once: the user's (/Applications/Stache.app) and the review copy (decision 047).
# Both executables are called "Stache", so everything here goes by bundle ID and path, never by name.
# Used by scripts/screenshot/take.sh and scripts/review/review-app.sh.

APP=${APP:-/Applications/Stache.app}
APP_ID=${APP_ID:-app.stache.Stache}

# Is the copy at $1 (an .app path) running?
app_running() { pgrep -f "$1/Contents/MacOS/Stache" >/dev/null; }

# quit_app <.app path> <bundle id>
quit_app() {
    # Quit gracefully so Stache saves (lesson 020). Right after a launch the app may not answer yet:
    # that's not an error.
    # A copy that doesn't answer would otherwise block for the 2-minute Apple event timeout.
    osascript -e "with timeout of 3 seconds" \
        -e "if application id \"$2\" is running then tell application id \"$2\" to quit" \
        -e "end timeout" >/dev/null 2>&1 || true
    for _ in $(seq 30); do app_running "$1" || return 0; sleep 0.1; done
    pkill -f "$1/Contents/MacOS/Stache" || true
    sleep 0.5
}

# launch_app <.app path> <bundle id> [--args …]: launches and waits until it runs. Right after an install
# macOS can refuse the first launch (error -600) while it registers the new copy: retry (lesson 022).
launch_app() {
    local path=$1 id=$2
    shift 2
    for _ in $(seq 5); do
        if open "$path" "$@" 2>/dev/null; then
            for _ in $(seq 20); do app_running "$path" && return 0; sleep 0.1; done
        fi
        # A failed `open` can still start the app without our arguments: quit that copy, or the
        # next try would just find it running.
        quit_app "$path" "$id"
        sleep 1
    done
    echo "Couldn't launch $path." >&2
    return 1
}

quit_stache() { quit_app "$APP" "$APP_ID"; }
launch_stache() { launch_app "$APP" "$APP_ID" "$@"; }
