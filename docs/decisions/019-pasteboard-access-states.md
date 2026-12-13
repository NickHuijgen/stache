# 019: Pasteboard access: four states, one user-initiated read

- **Status:** Accepted 2026-12-10 (M2). Refines SPEC §5.2.
- **Area:** Feature / privacy

## Context
SPEC §5.2 says: check `NSPasteboard.general.accessBehavior`; if it is not "always allow", show an onboarding card and stop polling. The macOS 27 SDK has **four** states, not three:

| `AccessBehavior` | Meaning (from `NSPasteboard.h`) |
|---|---|
| `.default` | The app has **never** triggered an access alert. It is **not listed** in System Settings, so the user can't pick "Always Allow" yet. |
| `.ask` | Every programmatic read shows an alert. |
| `.alwaysAllow` | Reads are silent. |
| `.alwaysDeny` | Reads are denied silently. |

The first programmatic read in `.default` triggers the system alert and moves the app to `.ask`, which also lists it in System Settings. So following the spec literally ("never read unless always allow") would leave a fresh install stuck in `.default`, with no way for the user to grant access.

## Decision
- Map to `ClipboardAccess`: `.allowed / .notDetermined / .ask / .denied`.
- Poll (0.5 s timer) **only** in `.allowed`. In every other state the timer is stopped and nothing is read.
- Card per state:
  - `.notDetermined`: "Enable Clipboard History" button. That click does **one** read, which shows macOS's alert once and gets Stache listed in Settings, then re-checks the state.
  - `.ask` / `.denied`: "Open System Settings" (deep link `x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension?Privacy_Pasteboard`, anchor found in `SecurityPrivacyExtension.appex`) and "Check Again".
- Re-check the state on launch, every time the drawer opens, and on "Check Again".
- Detection APIs (`detectPatterns…`) aren't used: the filter decides from **type identifiers** and the frontmost app first, and only reads contents for items it will actually keep.

## Why
This is the only path to "Always Allow" that doesn't spam alerts: exactly one alert, triggered by the user's own click.

## Consequences
- Until the user picks "Always Allow", nothing is captured, not even in `.ask`, where we could read but each read would show an alert.
- A change made in System Settings while the drawer is closed is picked up the next time the drawer opens (no background polling of the access state).
- The System Settings deep link and the wording of the alert still need to be checked by hand on macOS 27.
