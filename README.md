# Stache

A small, native macOS menu-bar app: a drawer that slides down from the top of the screen, with your **clipboard history** on the left and **markdown notes** on the right.

![The Stache drawer: clipboard history on the left, the notes list and a markdown note on the right](docs/images/drawer.png)

Swipe down at the top edge of the screen (or click the menu bar icon) to open it. Copy something back with a click, jot something down, swipe up, and it's gone.

- **Native and light.** Swift, SwiftUI and AppKit, no third-party dependencies, no network access. Everything stays on your Mac.
- **Clipboard history.**
  - The last 50 clips, plus up to 20 pinned ones. Text keeps its formatting, and images are kept too.
  - Search by text, or by the app you copied from.
  - Password managers are skipped by default, and you can pause capturing at any time.
- **Notes.**
  - Several markdown notes in a collapsible sidebar, styled as you type: headings, lists, checkboxes, code and links.
  - Each note is a plain `.md` file.
- **Command line and Claude Code.** A `stache` command puts text on the clipboard and adds to notes, with a ready-made skill for [Claude Code](https://claude.com/claude-code).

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
| Open | Move the pointer to the very top of the screen and scroll or swipe down, or click the menu bar icon |
| Close | Esc, click outside, swipe up inside the drawer, or click the menu bar icon again |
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
| ⌃Tab / ⌃⇧Tab, or ⇧⌘] / ⇧⌘[ | Next / previous note |
| ⌥⌘S | Show or hide the notes list |
| ⌘F | Find |
| ⌘-click | Open a link |

Drag notes in the sidebar to reorder them; double-click a title to rename. Deleting a note moves it to the Trash as `<Title>.md`, so you can get it back with Finder's **Put Back**.

### Settings

Drawer height, gesture sensitivity, which screens the drawer opens on, apps to exclude from the history, clearing the history (pinned clips are kept), and the notes font size.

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

`make install` also installs a **Claude Code skill**, so you can say "copy that" or "add this to my groceries note" in Claude Code. To let Claude copy and add notes without asking, but still ask before it reads your notes, merge the rules from [`Integrations/claude-code/settings.example.json`](Integrations/claude-code/settings.example.json) into your Claude Code `settings.json`. See [`Integrations/claude-code/`](Integrations/claude-code/) for details.

## Your data

Everything lives in `~/Library/Application Support/Stache/`:

| Path | What |
|---|---|
| `clips.json` | Clipboard history |
| `images/` | Images in the history (PNG) |
| `Notes/` | One `.md` file per note, plus `index.json` (titles, order) |
| `Inbox/` | Requests from the `stache` command waiting to be applied |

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
```

- **Don't edit the `.xcodeproj` by hand.** It's generated from [`project.yml`](project.yml) by `xcodegen generate`, which the `make` targets run for you.
- **Layout:**
  - `Stache/`: the app (`App`, `Drawer`, `Clipboard`, `Scratchpad`, `Notes`, `Settings`).
  - `StacheCLI/`: the `stache` command.
  - `Shared/`: code compiled into both.
  - `StacheTests/`: unit tests.
- **Docs:**
  - [`docs/SPEC.md`](docs/SPEC.md): the original spec.
  - [`docs/decisions/`](docs/decisions/): why things work the way they do.
  - [`docs/lessons/`](docs/lessons/): pitfalls we hit (Xcode, signing, Swift 6 concurrency, macOS APIs).
- [`CLAUDE.md`](CLAUDE.md) holds the project rules for working on Stache with Claude Code.

## License

[MIT](LICENSE)
