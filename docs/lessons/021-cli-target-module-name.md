# 021: A command-line target named like the app breaks `@testable import`

**What happened.** We added a `tool` target with `PRODUCT_NAME: stache` next to the `Stache` app. The build succeeded, but `xcodebuild test` failed with *"cannot load module 'stache' as 'Stache'"*.

**Why.** The module name defaults to the product name. APFS is case-insensitive, so `stache.swiftmodule` and `Stache.swiftmodule` are the same file in the shared build products folder. Whichever target builds last wins.

**What to do.**
- Give the tool its own module name (`PRODUCT_MODULE_NAME: StacheCLI`) and keep the lowercase product name for the binary.
- For the same reason, don't copy it into `Contents/MacOS` next to `Stache`: embed it in `Contents/Helpers`.
