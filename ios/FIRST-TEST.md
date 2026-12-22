# First magnet test

Build and sign as described in README.md. The check script runs synthetic parser tests before the simulator build. Use an iPhone for NFC. No test here establishes write compatibility.

1. Open Scotty Prints and open the ellipsis menu and select Magnet diagnostics. Choose Check Fudan display and read the confirmation.
2. Hold only your own magnet near the top of your iPhone. Leave it still until the scan ends.
3. Share the report. It omits the unique serial and raw response. No photo is needed.

The optional command 00 D1 00 00 00 requests board configuration on the FMSC boards documented at https://github.com/solar2ain/ink-nfc-fmsc-by-pn532/blob/main/web/index.html. Its meaning on this magnet is unconfirmed. The app only tries it on a seven-byte ISO 7816 identifier beginning with 1D. This filter is not a guarantee. No image packets, refresh commands, driver changes, authentication or automatic retries are implemented.

A match requires success status, a structured response with expected lengths and the tag identifier echoed in C1. A0 and A1 are configuration bytes, not a guarantee of panel geometry. A rejection or missing response can mean a different command set, application selection, coupling or parsing mismatch. Do not attempt arbitrary writes.
