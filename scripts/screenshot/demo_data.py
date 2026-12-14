"""Demo clips and notes for the README screenshot (decision 040).

Usage: python3 demo_data.py <Stache data folder>

Writes clips.json and Notes/ into an empty data folder. Edit this file when a UI change needs
demo content to show up in the screenshot. Keep it fictional: it is published in the README.
"""
import datetime as dt
import json
import os
import sys
import uuid

root = sys.argv[1]
now = dt.datetime.now(dt.timezone.utc)


def ago(minutes):
    return (now - dt.timedelta(minutes=minutes)).strftime('%Y-%m-%dT%H:%M:%SZ')


# (text, source app bundle ID, minutes ago, pinned). Use apps that ship with macOS or are
# common, so the row icons show up; a missing app just shows a generic icon.
CLIPS = [
    ("git switch -c feature/drawer-polish", "com.apple.Terminal", 0, False),
    ("https://developer.apple.com/documentation/appkit/nspanel", "com.apple.Safari", 3, False),
    ("func slideIn(duration: TimeInterval = 0.22) {\n    panel.animator().alphaValue = 1\n}",
     "com.apple.dt.Xcode", 9, False),
    ("Can we move the design review to Thursday at 14:00?", "com.apple.MobileSMS", 25, False),
    ("brew install xcodegen", "com.apple.Terminal", 70, False),
    ("Ship it when the tests are green 🚀", "com.apple.MobileSMS", 160, False),
    ("hello@example.com", "com.apple.Safari", 60 * 26, True),
    ("xcodebuild -scheme Stache test", "com.apple.Terminal", 60 * 50, True),
]

# The clip on the clipboard while the screenshot is taken (the script copies it).
CURRENT_CLIP = CLIPS[0][0]

# (title, markdown body, shows the "new" dot). The first note is the one shown in the editor.
# Notes listed in PINNED (by title) are pinned; pinned notes must come first.
NOTES = [
    ("Release checklist",
     "Stache 1.0 goes out on **Friday**.\n\n"
     "## Before shipping\n\n"
     "- [x] Clipboard search by app name\n"
     "- [x] Command-line tool for Claude Code\n"
     "- [ ] Screenshot for the README\n"
     "- [ ] Tag the release\n\n"
     "## Notes\n\n"
     "> Keep it small. Every feature has to earn its place.\n\n"
     "Run the tests with `make test`, then install with `make install`.\n\n"
     "Docs: [developer.apple.com](https://developer.apple.com)\n",
     False),
    ("Groceries", "- Coffee beans\n- Oat milk\n- Lemons\n", True),
    ("Ideas", "- Global shortcut to open the drawer\n- Search across notes\n", False),
    ("Meeting notes", "Design review moved to Thursday.\n", False),
]
PINNED = {"Release checklist"}


def main():
    os.makedirs(os.path.join(root, 'Notes'), exist_ok=True)
    clips = [{"id": str(uuid.uuid4()).upper(), "plain": text, "sourceAppBundleID": app,
              "createdAt": ago(minutes), "pinned": pinned}
             for text, app, minutes, pinned in CLIPS]
    with open(os.path.join(root, 'clips.json'), 'w') as f:
        json.dump(clips, f, indent=2)

    ids = [str(uuid.uuid4()).upper() for _ in NOTES]
    for note_id, (_, body, _) in zip(ids, NOTES):
        with open(os.path.join(root, 'Notes', f'{note_id}.md'), 'w') as f:
            f.write(body)
    index = {
        "order": ids,
        "selected": ids[0],
        "titles": {note_id: title for note_id, (title, _, _) in zip(ids, NOTES)},
        "unread": [note_id for note_id, (_, _, new) in zip(ids, NOTES) if new],
        "pinned": [note_id for note_id, (title, _, _) in zip(ids, NOTES) if title in PINNED],
    }
    with open(os.path.join(root, 'Notes', 'index.json'), 'w') as f:
        json.dump(index, f, indent=2)
    print(CURRENT_CLIP, end='')


if __name__ == '__main__':
    main()
