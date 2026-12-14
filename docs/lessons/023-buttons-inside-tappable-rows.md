# 023: A button inside a row with tap gestures fires late and fires the row too

**What happened.** The notes sidebar got a pin button on hover, inside the row. The row already had two tap gestures: `TapGesture(count: 2)` to rename, and a `simultaneousGesture(TapGesture())` to open the note immediately. The user found pinning "really slow and inaccurate":
- every click on the pin also opened that note and moved focus into the editor;
- the button reacted only after the double-click interval;
- the row then jumped to the other section without animation.

**Why.**
- **A `simultaneousGesture` on a parent recognises alongside its children,** including a `Button`. So the row's "open" tap ran on every pin click.
- **A double-tap gesture on an ancestor makes single clicks inside it wait,** until the system knows no second click follows.

**What to do.**
- **Keep controls out of the gesture subtree.** Add them with `.overlay` *after* the gesture modifiers, and put `.onHover` after the overlay so moving onto the button doesn't count as leaving the row.
- **Give small icon buttons a real hit area** (`.frame(width: 22, height: 22).contentShape(Rectangle())`).
- **Animate rows that change position** after a click, so the user can see where they went.
- These bugs don't show up in unit tests, so try clicking new row controls in the installed app.
