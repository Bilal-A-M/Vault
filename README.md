# Vault

A shared savings tracker for two people, built in SwiftUI for iOS 26.
Design reference: [DESIGN.md](DESIGN.md) · Product context: [PRODUCT.md](PRODUCT.md) ·
Screen mockups: `mockups/` (open on the design canvas).

## Current state

The vault is saved on the phone (Core Data, `Vault/Data/CoreDataPersistence.swift`;
this phone's preferences in UserDefaults). A fresh install opens on setup.

iCloud sync and sharing are written but switched off in the normal build, because
a free (Personal Team) account can't sign iCloud. They live behind the
`CLOUDKIT_SYNC` flag, which only the **Vault iCloud** scheme (configs "Debug
iCloud" / "Release iCloud") turns on:

- The vault is one root `Vault` record with people, goals and entries under it.
  Whoever sets it up owns it (private CloudKit database); Settings → Sharing →
  "Invite …" opens Apple's sharing sheet. The partner taps the invite, the vault
  appears in their shared database, and the app asks "Whose phone is this?".
- Saves write only what changed since the phone last loaded, so a save from
  an older copy never deletes what the other phone just added.
- Home's subtitle shows real sync status (syncing, synced, offline, not signed in).

Bilal's team is now a paid Apple Developer team (same `DEVELOPMENT_TEAM`), and
the iCloud container `iCloud.com.bilalmemon.vault` is registered. Run the
**Vault iCloud** scheme on both phones, each signed in to its own Apple ID. In the CloudKit Console, deploy the schema to Production before a
TestFlight or App Store build. Not yet tested against real iCloud.

Tests: `xcodebuild test -project Vault.xcodeproj -scheme Vault -destination
'platform=iOS Simulator,name=iPhone 17 Pro'` (save/reload round trips, two
phones saving at once, moving an old vault to the new format).

## Run it on your iPhone

You need a Mac with **Xcode 26** and your normal Apple ID (a free account is
enough for now).

1. Install XcodeGen once: `brew install xcodegen`
2. In this folder: `xcodegen generate`, then `open Vault.xcodeproj`
3. Signing is set in `project.yml`: `DEVELOPMENT_TEAM` (Bilal's paid
   Apple Developer team) and the bundle IDs `com.bilalmemon.vault` /
   `com.bilalmemon.vault.widgets`. On another Apple ID, change both to your
   own team and a unique ID, then run `xcodegen generate` again. Command-line
   build: `xcodebuild -project Vault.xcodeproj -scheme Vault -destination
   'generic/platform=iOS' -allowProvisioningUpdates build`.
4. Plug in your iPhone, pick it as the run destination, press **Run** (⌘R).
   The first time, the iPhone asks you to trust the developer: Settings →
   General → VPN & Device Management.

With the paid team, installs last a year. (On a free Apple ID they stop
opening after 7 days; press Run again to refresh.) Optional: add the Sora font (see `Vault/Resources/Fonts/README.md`).

## Ship an update to TestFlight

Vault reaches both phones through TestFlight as **Vault Saving** (internal
group "Family", automatic distribution on). To ship a change:

```bash
tools/release.sh
```

It archives the **Vault iCloud** release build and uploads it; Xcode bumps the
build number. Apple processes it in 5–30 minutes, then TestFlight offers the
update on both phones. `tools/release.sh --archive-only` checks it builds
without uploading.

- **Changed the Core Data model?** First run the Vault iCloud debug build on a
  phone once, with the `vault.cloudKitSchemaInitialized` key in
  `CoreDataPersistence.swift` bumped, so it pushes the schema to iCloud's
  development environment. Then in the CloudKit Console, Deploy Schema Changes
  to Production, and only then release. Production schema is add-only: fields
  and record types can be added, never removed or renamed.
- Sharing needs the `cloudkit.share` record type in Production. It only
  appears in Development after the app has made a share there (tap Invite in
  the Vault iCloud debug build), so deploy after doing that. Without it,
  invites fail with "Couldn't add people". Already deployed (Dec 2026).
- TestFlight builds expire after 90 days: release at least once a quarter.

## Jump to any screen or state

Debug builds only: Settings (top-right on Home) → **Preview & debug**: switch
between your saved vault and sample data (populated, near a milestone, sparse,
empty, first launch; sample data is never saved), erase the saved vault,
simulate "can't sync" and loading, show each milestone celebration, open the notification
previews and permission prompt, open the design-system gallery, or replay
first-launch setup.

Tip: with **Near a milestone** selected, add $20 or more to Vacation to see the
75% celebration triggered for real.

## Code map

| Folder | Contents |
|---|---|
| `Vault/App` | App entry, root view, floating tab bar, router |
| `Vault/Models` | `Person`, `Goal`, `Entry`, `Milestone`, preferences |
| `Vault/Domain` | `VaultMath`: every total, progress, split and milestone |
| `Vault/Data` | `VaultStore` (what screens read) and `VaultPersistence` (swap point for real storage) |
| `Vault/MockData` | The only source of mock data, plus debug scenarios |
| `Vault/DesignSystem` | Tokens (colour, type, layout) and shared components |
| `Vault/Features` | One folder per screen |
| `VaultWidgets` | Home Screen widgets (still sample data: needs an App Group to read the saved vault) |
