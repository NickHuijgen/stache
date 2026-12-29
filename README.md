<img src="docs/images/icon.png" alt="" width="96">

# Stache

A small, native macOS menu-bar app: a drawer that slides down from the top of the screen, with your **clipboard history** on the left and **markdown notes** on the right.

![The Stache drawer: clipboard history on the left, the notes list and a markdown note on the right](docs/images/drawer.png)

Swipe down at the top edge of the screen (or click the mustache in the menu bar) to open it. Copy something back with a click, jot something down, swipe up, and it's gone.

- **Native and light.** Swift, SwiftUI and AppKit, no third-party dependencies, no network access. Everything stays on your Mac.
- **Clipboard history.**
  - The last 50 clips, plus up to 20 pinned ones. Text keeps its formatting, and images are kept too.
  - Search by text, or by the app you copied from.
  - Password managers are skipped by default, and you can pause capturing at any time.
- **Notes.**
  - Several markdown notes in a collapsible sidebar, styled as you type: headings, lists with bullets, clickable checkboxes, code and links. The notes stay plain markdown files. The **?** next to the title (or ⌘/) shows a cheat sheet of the markdown it understands.
  - Pin the ones you use most, and search them by title.
  - Each note is a plain `.md` file.
- **Command line and Claude Code.** A `stache` command puts text on the clipboard and adds to notes, with a ready-made skill for [Claude Code](https://claude.com/claude-code).

## Lightweight and private

**Stache never connects to the internet.**
- It has no networking code at all: no analytics, no update checks, no accounts, no sync.
- Your clipboard history and notes stay on your Mac, as plain files in your user folder.
- You can check this yourself: `grep -rE "URLSession|import Network|NWConnection" Stache StacheCLI Shared` finds nothing. A firewall like [LuLu](https://objective-see.org/products/lulu.html) or Little Snitch will never see Stache make a connection.
- ⌘-clicking a link in a note opens it in your browser; the browser makes that connection, not Stache.

**It reads as little as possible.**
- **Only with your permission:** the clipboard is read only after you grant access in macOS's privacy settings.
- **Only what changed:** twice a second Stache checks whether the clipboard *changed*, a single counter. It reads the contents only when there is something new to keep.
- **Password managers are skipped:** copies made in 1Password, Bitwarden, Keychain Access or Passwords are never read. You can add more apps to the list.
- **Copies marked as confidential are skipped,** if the app that made them marks them that way.
- **You can pause capturing,** or clear the history, at any time.

**It stays out of the way.** Measured on an Apple Silicon MacBook Pro:

- **App size:** about 3 MB
- **Memory while idle:** about 30 MB
- **CPU while idle:** about 0.1 s per minute (the clipboard check)

There are no third-party dependencies, and there's no background work besides the clipboard check. The `stache` command only runs when you (or Claude Code) call it.

**Good to know:**
- **Your data isn't encrypted by Stache.** The history and notes are ordinary files in your user folder, protected the way the rest of your files are (FileVault, your account password). Anything you copy that isn't from an excluded app ends up in the history, so clear it or pause capturing for sensitive work.
- **Stache isn't sandboxed.** It needs to see scroll events anywhere on screen for the top-edge gesture. It does use the hardened runtime.
- **Claude Code is an online service.** If you use the Claude Code integration, what you ask Claude to copy, add or read goes through Claude like the rest of your conversation. Stache itself still sends nothing.

## Requirements

- **macOS 27** on **Apple Silicon**. Older macOS versions and Intel Macs aren't supported.
- **Xcode 27**, selected as the active developer directory: `sudo xcode-select -s /Applications/Xcode.app`.
- **[XcodeGen](https://github.com/yonaskolb/XcodeGen)**, which generates the Xcode project: `brew install xcodegen`.

## Install

```sh
git clone https://github.com/NickHuijgen/stache.git
cd stache
make install
```

`make install` does the following:
- builds a Release version and copies it to `/Applications/Stache.app`, then starts it;
- links the `stache` command into `~/.local/bin` (make sure that's on your `PATH`);
- copies the Claude Code skill into your Claude Code config folder, if you have one.

### Signing (recommended)

Without any setup, the app is signed *ad hoc*. That works, but macOS may ask you again for clipboard access after every rebuild. To sign with your own Apple ID instead (a free account is enough), do this once:

1. Xcode → Settings → Accounts → **+** → Apple ID. A free account gets a "Personal Team".
2. Select the team → **Manage Certificates…** → **+** → **Apple Development**.
3. Find your Team ID (the `OU=` value):
   ```sh
   security find-certificate -c "Apple Development" -p | openssl x509 -noout -subject
   ```
4. Put it in a local, git-ignored config file:
   ```sh
   cp Configs/Local.xcconfig.example Configs/Local.xcconfig
   # then set DEVELOPMENT_TEAM = <your Team ID>
   ```
5. Run `make install` again.

### First run

1. Stache lives in the menu bar (no Dock icon). Open the drawer and click **Enable Clipboard History**.
2. macOS asks whether Stache may read the clipboard. Stache only keeps a history once access is **Always Allow**: in System Settings → Privacy & Security, find Stache under clipboard (pasteboard) access and choose **Always Allow**. The card in the drawer has a button that opens the right page.
3. Optional: right-click the menu bar icon → **Launch at Login**.

## Using it

### Opening and closing

| Action | How |
|---|---|
| Open | Press **⌃⌥Space** from any app, move the pointer to the very top of the screen and scroll or swipe down, or click the menu bar icon |
| Close | Esc, ⌃⌥Space again, click outside, swipe up inside the drawer, or click the menu bar icon again |
| Settings, pause, quit | Right-click the menu bar icon |

### Clipboard

Clicking a clip copies it and closes the drawer. Then press ⌘V where you want it; Stache doesn't paste for you. The clip that's on the clipboard right now is shown on top, and you can click it to edit it.

Keyboard shortcuts work while the search field has focus:

| Key | Action |
|---|---|
| ↑ / ↓ | Move the selection |
| Return | Copy the selected clip (or the first match) |
| ⌥ Return | Copy as plain text |
| ⌘1 – ⌘9 | Copy the nth clip |
| ⌘P | Pin or unpin the selected clip |
| ⌘⌫ | Delete the selected clip |

### Notes

| Key | Action |
|---|---|
| ⌘N | New note |
| Tab / ⇧Tab | Indent a list item / outdent any line (removes one leading tab) |
| ⌃Tab / ⌃⇧Tab, or ⇧⌘] / ⇧⌘[ | Next / previous note |
| ⌥⌘S | Show or hide the notes list (hidden, it shrinks to a slim rail of note initials you can click) |
| ⌘/ | Show or hide the markdown cheat sheet (Esc closes it too) |
| ⌘F | Find |
| ⌘-click | Open a link |

Drag notes in the sidebar to reorder them; double-click a title to rename.

**Pinning:** hover over a note and click the pin, or right-click → **Pin**.
- Pinned notes stay in a **Pinned** section at the top, at most 20 of them.
- They reorder among themselves.
- New notes go below the pins.

**Searching:** the **Search notes** field filters the list by title. Pasting a note's exact ID, as printed by `stache note list`, finds that note.
- ↑ / ↓ open the previous or next match.
- Return moves the cursor into the open note. Deleting a note moves it to the Trash as `<Title>.md`, so you can get it back with Finder's **Put Back**.

### Settings

The keyboard shortcut that opens the drawer (record another one, or turn it off), drawer height and opacity (how much of what's behind the drawer shows through its frosted background), gesture sensitivity, which screens the drawer opens on, apps to exclude from the history, clearing the history (pinned clips are kept), and the notes font size.

## The `stache` command and Claude Code

```sh
echo "some text" | stache copy                       # put text on the clipboard
stache note add --title "Deploy steps" < steps.md    # new note; prints its ID
stache note append <ID> <<< "- one more line"        # add to the end of a note
stache note list                                     # ID<tab>Title, one per line
stache note read <ID>                                # print a note
```

- **Notes are addressed by ID**, so renaming a note or giving two notes the same title can't send text to the wrong place.
- **New and changed notes get a dot** in the sidebar until you open them.
- **Stache applies the changes itself.** If it isn't running, they're applied when it next starts.
- **Copying also goes through Stache**, which puts the text on the clipboard. If Stache isn't running, the command writes the clipboard itself.

`make install` also installs a **Claude Code skill**, so you can say "copy that" or "add this to my groceries note" in Claude Code. To let Claude copy and add notes without asking, but still ask before it reads your notes, merge the rules from [`Integrations/claude-code/settings.example.json`](Integrations/claude-code/settings.example.json) into your Claude Code `settings.json`. The example also lets Claude Code's sandbox write to Stache's `Inbox/` folder, so `stache` works with the sandbox on. See [`Integrations/claude-code/`](Integrations/claude-code/) for details.

## Your data

Everything lives in `~/Library/Application Support/Stache/`:

| Path | What |
|---|---|
| `clips.json` | Clipboard history |
| `images/` | Images in the history (PNG) |
| `Notes/` | One `.md` file per note, plus `index.json` (titles, order) |
| `Inbox/` | Requests from the `stache` command waiting to be applied (`Inbox/Clipboard/` holds text to copy) |

Settings are stored in the app's user defaults.

## Uninstall

1. Quit Stache.
2. Delete `/Applications/Stache.app`, `~/.local/bin/stache` and `~/Library/Application Support/Stache/`.
3. If you installed the Claude Code skill, also delete `~/.claude/skills/stache/`.

## Development

```sh
make build     # Debug build
make test      # unit tests (Swift Testing)
make install   # Release build to /Applications
make screenshot  # retake docs/images/drawer.png with demo data
make review-app  # build the review copy that reviewer agents test
make icon      # redraw the app icon from Stache/App/MustacheShape.swift
```

`make build` and `make test` print only errors, warnings and the result; the full Xcode log is in `build/xcodebuild.log`.

- **Don't edit the `.xcodeproj` by hand.** It's generated from [`project.yml`](project.yml) by `xcodegen generate`, which the `make` targets run for you.
- **Layout:**
  - `Stache/`: the app (`App`, `Drawer`, `Clipboard`, `Scratchpad`, `Notes`, `Settings`).
  - `StacheCLI/`: the `stache` command.
  - `Shared/`: code compiled into both.
  - `StacheTests/`: unit tests.
- **Docs:**
  - [`docs/decisions/`](docs/decisions/): why things work the way they do.
  - [`docs/lessons/`](docs/lessons/): pitfalls we hit (Xcode, signing, Swift 6 concurrency, macOS APIs).
- [`CLAUDE.md`](CLAUDE.md) holds the project rules for working on Stache with Claude Code.
- **Reviews:** before a PR is merged, a separate Claude Code agent reviews it and tests it in a **review copy** of Stache. The copy runs next to yours with its own demo data, settings and clipboard, and never takes your keyboard. See [`scripts/review/review-app.sh`](scripts/review/review-app.sh), [`.claude/`](.claude/) and decision 047.

## License

[MIT](LICENSE)
