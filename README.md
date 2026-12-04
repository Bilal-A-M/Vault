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

To turn it on: join the Apple Developer Program, set `DEVELOPMENT_TEAM` to the
paid team, create the iCloud container `iCloud.com.bilalmemon.vault` (Xcode does
this the first time you build the iCloud scheme with automatic signing), then
run the **Vault iCloud** scheme on both phones, each signed in to its own
Apple ID. In the CloudKit Console, deploy the schema to Production before a
TestFlight or App Store build. Not yet tested against real iCloud.

Tests: `xcodebuild test -project Vault.xcodeproj -scheme Vault -destination
'platform=iOS Simulator,name=iPhone 17 Pro'` (save/reload round trips, two
phones saving at once, moving an old vault to the new format).

## Run it on your iPhone

You need a Mac with **Xcode 26** and your normal Apple ID (a free account is
enough for now).

1. Install XcodeGen once: `brew install xcodegen`
2. In this folder: `xcodegen generate`, then `open Vault.xcodeproj`
3. Signing is set in `project.yml`: `DEVELOPMENT_TEAM` (Bilal's Personal
   Team) and the bundle IDs `com.bilalmemon.vault` /
   `com.bilalmemon.vault.widgets`. On another Apple ID, change both to your
   own team and a unique ID, then run `xcodegen generate` again. Command-line
   build: `xcodebuild -project Vault.xcodeproj -scheme Vault -destination
   'generic/platform=iOS' -allowProvisioningUpdates build`.
4. Plug in your iPhone, pick it as the run destination, press **Run** (⌘R).
   The first time, the iPhone asks you to trust the developer: Settings →
   General → VPN & Device Management.

With a free Apple ID, apps stop opening after 7 days; press Run again to
refresh. Optional: add the Sora font (see `Vault/Resources/Fonts/README.md`).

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
