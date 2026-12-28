# Scotty Prints for iPhone

An unsigned iOS 17+ darkroom development project. Choose a photo or use **Photos → Share → Scotty Prints**. Pan, pinch-zoom, or rotate the negative, pick a film stock and enlarger settings, frame it as Instant, 35mm Film, Gallery Mat, or Borderless, add an optional caption, and choose **Develop print**.

The Share extension saves the developed print locally and displays a confirmation screen with a direct Share button and Done action. Open **Contact sheet** from the app menu to browse numbered thumbnails (loaded asynchronously), reopen, share, or delete saved prints. Full-resolution prints are rendered off the main thread (`1200×1380` for framed prints, `1080×1080` for borderless), while live panning/zooming runs on GPU-accelerated SwiftUI transforms.

**E-ink proof** simulates the inner square photo at `240×240` with clamped serpentine Floyd-Steinberg dithering (4-Color or Mono). The **Finish** Photos editing extension applies the darkroom film stocks and e-ink looks directly inside Photos while remaining backward-compatible with v1 adjustment data.

## Build on a Mac

Install Xcode and XcodeGen. Run `./check.sh` for parser fixtures (including redacted TLV redaction assertions), project generation, and an unsigned simulator build. Open `LittlePrint.xcodeproj` and select the `LittlePrint` scheme. Internal names and storage identifiers remain unchanged for continuity. The display name is **Scotty Prints**.

For device builds use a signing team, unique bundle IDs, and a registered App Group. Update `project.yml` and `Shared/PrintStore.swift` together. Regenerate with `xcodegen generate` after changes. Enable the same group for the `Share` and application targets and **NFC Tag Reading** for the app. Add an app icon before distribution.

## Verify

Check portrait and landscape photos, drag/pinch-zoom/rotate responsiveness, Fill/Fit, film stock switching, enlarger dials, safelight mode, Hold to Compare, `Edit in darkroom` after developing, long captions, Share extension confirmation on a large HEIC, Contact sheet thumbnail scrolling, cancellation, and deletion. Saved files are local, protected with `.completeFileProtection`, and excluded from backup. Export favorites before uninstalling.

Physical display writing is unavailable. See [FIRST-TEST.md](FIRST-TEST.md) for the optional experimental hardware check. The app does not send a photo to the magnet.
