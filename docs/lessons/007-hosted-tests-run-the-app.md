# 007: Hosted unit tests launch the real app

**What happened.** The test target is hosted in `Stache.app`, so every test run launches the app and runs `applicationDidFinishLaunching`. From M2 on, that means polling the **real** pasteboard and saving to the **real** `~/Library/Application Support/Stache/clips.json` while tests run (and adding a second menu bar icon).

**Why.** Hosted tests (`TEST_HOST`) inject the test bundle into the running app; the app delegate runs as normal.

**What to do.** `AppDelegate` returns early when `XCTestConfigurationFilePath` is set in the environment (`isRunningTests`), and skips the quit-time save too. Tests build their own `ClipStore(file: nil or temp URL)` and `ClipboardMonitor` with a `FakePasteboard`. Any new app-level side effect (file watchers, timers, status items) must sit behind the same guard.
