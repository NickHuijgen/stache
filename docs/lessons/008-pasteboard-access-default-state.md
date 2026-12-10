# 008: `NSPasteboard.accessBehavior` has a hidden first state

**What happened.** The spec assumed three access states (allow / ask / deny). The macOS 27 SDK header (`NSPasteboard.h`) has a fourth, `.default`: an app that has never triggered an access alert reports `.default` and is **not listed** in System Settings at all.

**Why.** The app is added to the Settings pane only after its first programmatic read shows an alert; the state then becomes `.ask`.

**What to do.**
- Read the SDK header (`$(xcrun --show-sdk-path)/System/Library/Frameworks/AppKit.framework/Headers/NSPasteboard.h`) before relying on new privacy APIs; the doc comments there are more precise than the announcements.
- For `.default`, offer one explicit, user-initiated read (the "Enable Clipboard History" button) instead of reading automatically. See decision 019.
- Deep links into System Settings: anchors can be found with `grep -ao 'Privacy_[A-Za-z]*' /System/Library/ExtensionKit/Extensions/SecurityPrivacyExtension.appex/Contents/MacOS/SecurityPrivacyExtension`.
