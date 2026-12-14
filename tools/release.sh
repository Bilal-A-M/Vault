#!/bin/bash
# Archive the Vault iCloud release build and upload it to TestFlight.
#
#   tools/release.sh                 archive and upload
#   tools/release.sh --archive-only  archive only, to check it builds
#
# The archive lands in Xcode's Organizer (Window → Organizer) like one made
# from the Product menu. After the upload, Apple processes the build for
# 5–30 minutes, then TestFlight offers it to everyone in the Family group.
#
# Changed the Core Data model? Deploy the iCloud schema to Production in the
# CloudKit Console first, or the new data won't sync (see README).

set -euo pipefail
cd "$(dirname "$0")/.."

ARCHIVE_ONLY=false
case "${1:-}" in
  "") ;;
  --archive-only) ARCHIVE_ONLY=true ;;
  *) echo "usage: tools/release.sh [--archive-only]" >&2; exit 2 ;;
esac

if ! git diff --quiet HEAD -- Vault VaultWidgets project.yml; then
  echo "Note: uncommitted changes in the app will go into this build."
fi

command -v xcodegen >/dev/null || { echo "Install XcodeGen first: brew install xcodegen" >&2; exit 1; }
xcodegen generate --quiet

ARCHIVES="$HOME/Library/Developer/Xcode/Archives/$(date +%Y-%m-%d)"
ARCHIVE="$ARCHIVES/Vault $(date +%H-%M-%S).xcarchive"
LOG="$(mktemp -t vault-release).log"
mkdir -p "$ARCHIVES"

echo "Archiving (a few minutes)…"
if ! xcodebuild archive \
    -project Vault.xcodeproj \
    -scheme "Vault iCloud" \
    -configuration "Release iCloud" \
    -destination 'generic/platform=iOS' \
    -archivePath "$ARCHIVE" \
    -allowProvisioningUpdates >"$LOG" 2>&1; then
  grep -E "error:" "$LOG" | sort -u >&2 || true
  echo "Archive failed. Full log: $LOG" >&2
  exit 1
fi
echo "Archived: $ARCHIVE"

if $ARCHIVE_ONLY; then
  echo "Skipped the upload (--archive-only)."
  exit 0
fi

echo "Uploading to App Store Connect…"
EXPORT_DIR="$(mktemp -d -t vault-export)"
if ! xcodebuild -exportArchive \
    -archivePath "$ARCHIVE" \
    -exportOptionsPlist tools/ExportOptions.plist \
    -exportPath "$EXPORT_DIR" \
    -allowProvisioningUpdates >>"$LOG" 2>&1; then
  grep -E "error" "$LOG" | sort -u >&2 || true
  echo "Upload failed. Full log: $LOG" >&2
  exit 1
fi

echo "Uploaded. TestFlight will offer it to you and Hiba once Apple finishes processing (5–30 min)."
