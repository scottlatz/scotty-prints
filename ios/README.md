# Scotty Prints for iPhone

An iOS 17+ darkroom and multi-frame RFID/NFC e-ink sender (`LittlePrint` identifiers preserved for continuity). Choose a photo or use **Photos → Share → Scotty Prints**. Pan, pinch-zoom, or rotate the negative, pick a film stock and enlarger settings, choose Instant, 35mm Film, Gallery Mat, or Borderless, add an optional caption, and tap **Develop print**.

From any developed print, tap **Send to RFID frame** to preview the exact hardware-resolution, clamped serpentine dither of the inner photo (never the decorative border) and send it over Core NFC using **Auto-detect** or a chosen frame profile:

- **VidaBay Snap (`00 4A`)** • `400×400` and legacy `240×240` BWRY (handles firmware `>= 501` trailing packet & passive RF refresh polling).
- **FMSC / Good Display / Xteink / Reink / EZ Sign (`00 D1` / `F0 D2–D4`)** • Clean-room LZO1X-1 compression (`F0 D3`), raw fallback (`F0 D2`), EZ Sign `00 20` PIN auth, and blocking `F0 D4` refresh to keep the iOS NFC field alive past 20s.
- **Waveshare ISO-DEP (`CLA 0x74`)** • `1.54"` Keychain (G) BWRY and `2.7"` Rev2.2 (`176×264` inside 296-row RAM).
- **Waveshare Classic (`CD`)** • `2.7"` (`176×264`) and `4.2"` (`400×300`) over `NFCMiFareTag`.
- **Good Display 3.6" Spectra 6** • Identify & 6-color proof enabled; direct multi-plane write gated until verified on hardware.

Open **Contact sheet** from the menu for numbered thumbnails (loaded asynchronously), **E-ink proof** to inspect any frame palette (`B&W`, `BWR`, `BWRY`, `Spectra 6`), or **RFID Frames & Diagnostics** to run read-only identification and share redacted transfer logs (no UIDs, serials, or session tokens).

## Build on a Mac

Install Xcode and XcodeGen. Run `./check.sh` for host `BoardCheck` fixtures, project generation, and an unsigned Simulator build. Open `LittlePrint.xcodeproj` and select the `LittlePrint` scheme to run `LittlePrintTests` or sign for device.

For device builds use your signing team, unique bundle IDs, and registered App Group (updating `project.yml` and `Shared/PrintStore.swift` together), with **NFC Tag Reading** enabled on `LittlePrint` and the same App Group on `LittlePrint` + `Share`.

## TestFlight Upload

The project includes a `1024×1024` opaque RGB **App Icon** (`App/Assets.xcassets/AppIcon.appiconset/AppIcon.png`) and `ITSAppUsesNonExemptEncryption: false` in `App/Info.plist`.

### Option A: Local Xcode
1. Run `cd ios && xcodegen generate` and open `LittlePrint.xcodeproj`.
2. Select **Automatically manage signing** and your paid Apple Developer Team on `LittlePrint`, `Share`, and `Finish`.
3. Select **Any iOS Device (arm64)** → **Product → Archive** → **Distribute App → TestFlight & App Store → Upload**.

### Option B: GitHub Actions (`.github/workflows/testflight.yml`)
Trigger **Upload to TestFlight** manually (`workflow_dispatch`, standard free `macos-15` runner) after setting these six repository secrets under **Settings → Secrets and variables → Actions**:

| Secret | Description |
| --- | --- |
| `APPLE_TEAM_ID` | 10-character Apple Developer Team ID |
| `ASC_KEY_ID` | App Store Connect API Key ID |
| `ASC_ISSUER_ID` | App Store Connect API Issuer ID |
| `ASC_KEY_BASE64` | Base64-encoded `.p8` App Store Connect API private key |
| `DIST_CERT_BASE64` | Base64-encoded `.p12` Apple Distribution signing certificate |
| `DIST_CERT_PASSWORD` | Password for the `.p12` certificate |
