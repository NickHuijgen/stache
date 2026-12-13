# 018: Local `xcodebuild test` needs a generated Info.plist for the test target

## What happened
`xcodebuild -scheme Stache test`, the command in CLAUDE.md, failed locally with "Cannot code sign because the target does not have an Info.plist file". CI was green the whole time.

## Why
CI builds with `CODE_SIGNING_ALLOWED=NO` (lesson 003), so it never signs the test bundle and never needs its Info.plist. Locally, signing is on. XcodeGen does not set `GENERATE_INFOPLIST_FILE` for a `bundle.unit-test` target that has no plist file, so signing fails.

## What to do
`StacheTests` in `project.yml` sets `GENERATE_INFOPLIST_FILE: YES`. If you add another bundle target, give it a plist or the same setting. A green CI run doesn't prove that the local commands work, because CI skips signing.
