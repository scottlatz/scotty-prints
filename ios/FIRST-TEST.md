# First Hardware Test Guide

Build and sign via Xcode (or TestFlight via `.github/workflows/testflight.yml`) as described in [README.md](README.md). Automated CI compiles all targets and verifies every protocol encoder, LZO1X compressor, and mocked write sequence on iOS Simulator (`DarkroomTests`). Use a physical iPhone to verify RF coupling and panel refresh on each frame model.

## Step 1: Identify your frame (read-only)

1. Open **Scotty Prints** → ellipsis menu → **RFID Frames & Diagnostics**.
2. Tap **Identify any RFID frame** and hold the top back of your iPhone over the frame's antenna.
3. Share the redacted report (it omits UIDs, serial numbers, and session tokens). Confirm whether it identifies as:
   - **VidaBay Snap** (`00 4A`, model name + `400×400` / `240×240`)
   - **FMSC / Good Display / EZ Sign / Reink / Xteink** (`00 D1` decoded dimensions, palette, manufacturer, compression flag)
   - **Waveshare Rev2.2** (`YZRCOS` historical bytes)
   - **Waveshare Classic** (`WSDZ10m` UID)

*(The standalone **Check Fudan D1 only** button remains available for single-query diagnostics on `1D`-prefixed tags.)*

## Step 2: Send a test photo

1. Choose **Try sample photo** (or your own photo), dial chemistry if desired, and tap **Develop print**.
2. Tap **Send to RFID frame**.
3. Leave **Auto-detect frame on tap** enabled (or pick your exact model from the list) and verify the dither preview looks crisp.
4. Tap **Tap frame to send** and hold the iPhone steady until the refresh completes (passive 4-color panels typically take 15–30 seconds).
   - If a 4.2" FMSC/EZ Sign panel loses power mid-refresh, rotate the phone 90° over the antenna for better inductive coupling and retry.
5. Remove the phone and visually verify the image persists without power.

## Step 3: Verify gift handoff

- On a second iPhone with a separate Apple account (and no vendor app), send a fresh photo to the same frame and confirm it refreshes independently without sharing saved images or account state.
