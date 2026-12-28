# First magnet test

Build and sign as described in [README.md](README.md). The check script runs synthetic parser tests (including redacted TLV non-matching fixtures) before the simulator build. Use an iPhone for NFC. No test here establishes write compatibility.

1. Open **Scotty Prints**, open the ellipsis menu, and select **Magnet diagnostics**. Choose **Check Fudan display** and read the confirmation.
2. Hold only your own magnet near the top of your iPhone. Leave it still until the scan ends. (Canceling the system sheet leaves the report clean.)
3. Share the report. It omits the unique serial and raw response bytes. No photo is needed.

The optional command `00 D1 00 00 00` requests board configuration on the FMSC boards documented at https://github.com/solar2ain/ink-nfc-fmsc-by-pn532/blob/main/web/index.html. Its meaning on this magnet is unconfirmed. The app only tries it on a seven-byte ISO 7816 identifier beginning with `1D`, after a 1-second RF energy-harvesting settle delay. This filter is not a guarantee. No image packets, refresh commands, driver changes, authentication or automatic retries are implemented.

Note that `project.yml` currently lists standard NDEF AIDs (`D2760000850101`, `D2760000850100`). Because Core NFC runs `SELECT AID` automatically before surfacing `.iso7816`, a non-NDEF magnet may appear as `.miFare` or return a non-matching response.

A match requires status `9000`, a structured TLV response with expected lengths, and the tag identifier echoed in `C1`. On a non-matching `9000` TLV payload, the report lists only redacted tag keys and lengths (for example `TLV tags: C1(7) C0(4) A0(6)`). `A0` and `A1` are configuration bytes, not a guarantee of panel geometry. Do not attempt arbitrary writes.
