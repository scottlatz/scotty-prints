# Scotty Prints for iPhone

An unsigned iOS 17+ development project. Choose a photo or use Photos → Share → Scotty Prints. Slide the photo into place, add an optional caption, then choose Make print. The Share extension saves the print locally and returns to Photos. Open My prints from the app menu to share a saved image. The app stores a 1200 × 1380 PNG with a 1080-pixel square image. E-ink preview simulates just the square. The separate Photos editing extension still offers stylized ink edits.

## Build on a Mac

Install Xcode and XcodeGen. Run ./check.sh for parser fixtures, project generation and an unsigned simulator build. Open LittlePrint.xcodeproj and select the LittlePrint scheme. Internal names and storage identifiers remain unchanged for continuity. The display name is Scotty Prints.

For device builds use a signing team, unique bundle IDs and a registered App Group. Update project.yml and Shared/PrintStore.swift together. Regenerate with xcodegen generate after changes. Enable the same group for the Share and application targets and NFC Tag Reading for the app. Add an app icon before distribution.

## Verify

Check portrait and landscape photos, dragging, fit, long captions, sharing, cancellation, reopening saved prints and deletion. Check that Photos originals are unchanged. Test the share extension on a real phone with a large HEIC. Saved files are local and excluded from backup. Export favorites before uninstalling.

Physical display writing is unavailable. See FIRST-TEST.md for the optional experimental hardware check. The app does not send a photo to the magnet.
