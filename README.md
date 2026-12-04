# Vault

A shared savings tracker for two people, built in SwiftUI for iOS 26.
Design reference: [DESIGN.md](DESIGN.md) · Product context: [PRODUCT.md](PRODUCT.md) ·
Screen mockups: `mockups/` (open on the design canvas).

## Current state

The vault is saved on the phone (Core Data, `Vault/Data/CoreDataPersistence.swift`;
this phone's preferences in UserDefaults). A fresh install opens on setup.
There is no sync yet: each phone has its own vault. Next step: iCloud sharing
between two Apple IDs. The model is already CloudKit-ready (optional or
defaulted attributes, no unique constraints, UUID references).

Tests: `xcodebuild test -project Vault.xcodeproj -scheme Vault -destination
'platform=iOS Simulator,name=iPhone 17 Pro'` (save/reload round trips).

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
