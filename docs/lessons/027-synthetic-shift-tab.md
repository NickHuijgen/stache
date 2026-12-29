# 027: A synthetic Shift-Tab key event arrives as `insertTab:`

**What happened:** testing Shift-Tab in the review copy, it indented list items instead of outdenting them, which looked like the bug the user reported. The delegate saw `insertTab:`, not `insertBacktab:`.

**Why:** the review automation built the key event with the characters `"\t"`. A real Shift-Tab types the backtab character U+0019 (in both `characters` and `charactersIgnoringModifiers`), and that's what the text system maps to `insertBacktab:`. With `"\t"` plus Shift it maps to `insertTab:`.

**What to do:** `review-app.sh key shift+tab` now sends U+0019. When a synthetic key press behaves differently from the user's report, first check the event looks like a real one; to see which command a key becomes, log the selector in `textView(_:doCommandBy:)` to a file (the unified log hides `%@` arguments as `<private>`).
