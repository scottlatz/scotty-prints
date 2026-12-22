# Scotty Prints

Make an instant-style photo with a handwritten caption from Apple Photos or a browser. Save a copy locally or share the framed image.

**Prototype status** • The browser supports digital prints and a simulated e-ink preview. The iPhone code includes an experimental NFC diagnostic. Physical photo transfer is unimplemented. No iPhone build or device test has been verified.

## Run locally

- **Web** • Run `python3 -m http.server 8000 --bind 127.0.0.1 --directory web` and open [localhost](http://127.0.0.1:8000). Choose Try this photo, change the caption, make a print and reopen it from My prints. Browser storage is per origin.
- **iOS** • On a Mac with Xcode and XcodeGen, run `cd ios && ./check.sh`. See [signing and setup](ios/README.md) before installing on an iPhone. The original LittlePrint identifiers preserve continuity.
- **Hardware** • Read the [research notes](docs/hardware.md) and [test procedure](ios/FIRST-TEST.md) before testing.

## Repository scope

GitHub pushes do not deploy to Sites. The generated coast photo is bundled with each independent target. No personal images, device screenshots, or signing secrets are required.

[Hardware milestones](docs/issues/) cover discovery, writing a photo and testing a gift on a second phone.
