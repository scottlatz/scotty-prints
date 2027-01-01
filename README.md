# Scotty Prints

Choose a photo, drag or pinch to frame it, then tap **Send to frame**. Edit color and exposure in Apple Photos first. The iPhone app detects the target automatically and sends the square crop. The blank white border is a visual guide only.

**From Photos** • Share to Scotty Prints to save a square crop, then open Saved photos in the app to send it.

**Browser** • Try the sample or choose an image. Preview e-ink simulates a 400 × 400 four-color screen. Save preview downloads the square proof and stores a copy locally when browser storage is available. NFC requires the iPhone app.

**Status** • This simplified interface has not been verified in Xcode or on a physical frame. The existing NFC drivers are experimental. The advanced editor remains on the darkroom branch.

## Run locally

- **Web** • Run `python3 -m http.server 8000 --bind 127.0.0.1 --directory web` and open [localhost](http://127.0.0.1:8000).
- **iOS** • On a Mac with Xcode and XcodeGen, run `cd ios && ./check.sh`. See [signing, TestFlight, and setup](ios/README.md).
- **Hardware** • Read the [protocol & compatibility notes](docs/hardware.md) before testing on a physical frame.

## Repository scope

GitHub pushes do not deploy to Sites. The bundled 4:3 coast sample photo (`1254×940`) ships independently with both web and iOS targets. No personal images, device screenshots, UIDs, or signing secrets are stored in git.
