# 002: Code signing with a free Personal Team

**What happened.** The spec asks for Apple Development signing (not ad-hoc) so privacy permissions survive rebuilds. After adding an Apple ID in Xcode and creating an Apple Development certificate, `security find-identity -v -p codesigning` still printed **"0 valid identities found"**, yet `xcodebuild` signed the app fine.

**Why.** `find-identity -v` filters on trust evaluation, which can disagree with what Xcode's automatic signing accepts. Use `codesign -dvv` on the built app as the real check.

**What to do.**
1. Xcode → Settings → Accounts → **+** → Apple ID. A free account gives a "Personal Team".
2. Select the team → Manage Certificates… → **+** → Apple Development.
3. Find the Team ID (the `OU=` field):
   ```
   security find-certificate -c "Apple Development" -p | openssl x509 -noout -subject
   ```
4. Put it in `Configs/Local.xcconfig` (git-ignored; template in `Configs/Local.xcconfig.example`):
   ```
   DEVELOPMENT_TEAM = <TEAM_ID>
   ```
5. Build with `-allowProvisioningUpdates` the first time, then check the signature:
   ```
   codesign -dvv build/Build/Products/Release/Stache.app
   ```
   You should see `Authority=Apple Development: …` and your `TeamIdentifier`.

The Team ID stays out of git; every new clone needs step 4.
