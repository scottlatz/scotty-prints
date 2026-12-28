# Scotty Prints

A tactile photo-processing darkroom for Apple Photos and the browser. Load a digital negative, dial film chemistry and enlarger controls, frame it as an instant print, 35mm film strip, gallery mat, or full-bleed print, and archive it to a local contact sheet.

**Prototype status** • The browser supports the full darkroom workflow, local Contact Sheet storage, and clamped serpentine four-color / monochrome e-ink proofs. The iPhone code includes a Core Image darkroom engine and an experimental read-only NFC diagnostic. Physical photo transfer to an e-ink magnet is unimplemented. No iPhone build or device test has been verified.

## Darkroom features

- **Chemistry & film stocks** • Natural, Tri-X B&W, Warmtone, Portra, 800T, Sepia, Cyanotype, and E-Ink 4C.
- **Enlarger head** • Exposure (EV), Multigrade contrast filter (`G0`–`G5`), highlights, shadows, warmth, deterministic film grain, and lens vignette, plus Hold to Compare.
- **Easel & frames** • Pan, zoom (slider, wheel, or pinch), rotate 90°, Fill/Fit crop, and WYSIWYG Instant, 35mm Film, Gallery Mat, or Borderless exports.
- **Safelight & Contact sheet** • Optional crimson-amber safelight mode, animated developer-bath reveal, `Edit in darkroom` re-entry, and numbered local Contact Sheet archive.

## Run locally

- **Web** • Run `python3 -m http.server 8000 --bind 127.0.0.1 --directory web` and open [localhost](http://127.0.0.1:8000). Choose **Try sample photo**, tune Chemistry/Enlarger/Easel controls, develop a print, and reopen it from **Contact sheet**. Browser storage is per origin (`LittlePrintV2` IndexedDB, with read/delete support for legacy `localStorage` prints).
- **iOS** • On a Mac with Xcode and XcodeGen, run `cd ios && ./check.sh`. See [signing and setup](ios/README.md) before installing on an iPhone. The original `LittlePrint` identifiers preserve continuity.
- **Hardware** • Read the [research notes](docs/hardware.md) and [test procedure](ios/FIRST-TEST.md) before testing.

## Repository scope

GitHub pushes do not deploy to Sites. The bundled 4:3 coast sample photo (`1254×940`) ships independently with both web and iOS targets so panning and Fill/Fit work out of the box. No personal images, device screenshots, or signing secrets are required.

[Hardware milestones](docs/issues/) cover discovery, writing a photo and testing a gift on a second phone.
