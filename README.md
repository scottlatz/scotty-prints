# Scotty Prints

A tactile photo-processing darkroom and multi-frame RFID/NFC e-ink photo sender for Apple Photos and the browser. Load a digital negative, dial film chemistry and enlarger controls, frame it as an instant print, 35mm film strip, gallery mat, or full-bleed print, archive it to a local contact sheet, or beam the inner photo directly to a compatible passive e-ink photo frame.

**Status** • The browser supports the full darkroom workflow, local Contact Sheet storage, and multi-frame clamped serpentine e-ink proofs (`BW`, `BWR`, `BWRY`, `Spectra 6`). The iOS app builds and passes unit tests on **Xcode 16.4 (`macos-15`)**, includes a `1024×1024` App Icon and TestFlight workflow, and implements **Identify-then-Drive** NFC transfer for VidaBay Snap (`00 4A`), FMSC / Good Display / EZ Sign / Reink / Xteink (`00 D1` / `F0 D2–D4` + LZO1X), Waveshare Rev2.2 / BWRY (`CLA 0x74`), and Waveshare Classic (`CD`). Physical on-device RF transfer testing on each frame model still requires an iPhone.

## Darkroom & RFID Frame Features

- **Chemistry & film stocks** • Natural, Tri-X B&W, Warmtone, Portra, 800T, Sepia, Cyanotype, and E-Ink 4C.
- **Enlarger head** • Exposure (EV), Multigrade contrast filter (`G0`–`G5`), highlights, shadows, warmth, deterministic film grain, and lens vignette, plus Hold to Compare.
- **Easel & frames** • Pan, zoom (slider, wheel, or pinch), rotate 90°, Fill/Fit crop, and WYSIWYG Instant, 35mm Film, Gallery Mat, or Borderless exports.
- **Multi-frame RFID proofing & NFC transfer** • VidaBay Snap (`400×400` / `240×240`), Good Display / Hipoink (`1.54"`), Xteink / Hipoink Tong Card (`2.53"`), Reink Case C1 (`3.7"`), EZ Sign (`2.13"`, `2.9"`, `4.2"`), Good Display Spectra 6 (`3.6"`, proof-only until extended color plane write is verified), Waveshare `1.54"` Keychain (G), Waveshare `2.7"` Rev2.2 & Classic, and Waveshare `4.2"` Classic.
- **Safelight & Contact sheet** • Optional crimson-amber safelight mode, animated developer-bath reveal, `Edit in darkroom` re-entry, and numbered local Contact Sheet archive.

## Run locally

- **Web** • Run `python3 -m http.server 8000 --bind 127.0.0.1 --directory web` and open [localhost](http://127.0.0.1:8000).
- **iOS** • On a Mac with Xcode and XcodeGen, run `cd ios && ./check.sh`. See [signing, TestFlight, and setup](ios/README.md).
- **Hardware** • Read the [protocol & compatibility notes](docs/hardware.md) and [first hardware test guide](ios/FIRST-TEST.md) before tapping physical frames.

## Repository scope

GitHub pushes do not deploy to Sites. The bundled 4:3 coast sample photo (`1254×940`) ships independently with both web and iOS targets. No personal images, device screenshots, UIDs, or signing secrets are stored in git.
