# RFID / NFC E-Ink Photo Frame Compatibility

Scotty Prints uses an **Identify-then-Drive** design: every NFC tap first performs read-only discovery before sending any image bytes, refuses to write to unknown or mismatched panels, and never writes chip settings, keys, or firmware registers (`DB`/`DA` or VidaBay config/key ops).

## Supported Protocol Families

| Family | Detection | Framing & Transfer | Status |
| --- | --- | --- | --- |
| **VidaBay Snap** (`SN3H-G`, `SN3G`, legacy 240) | ISO 7816 (`D2760000850101`), `00 4A` status + info read | `00 4A 09` packets (180B + mod-256 sum), `40,000B` (`400×400`) or `14,400B` (`240×240`), trailing packet for firmware `>= 501`, active 150ms RF refresh polling | Implemented; `26 52` bare-frame variant rejected safely on Core NFC |
| **FMSC / Good Display / Xteink / Reink / EZ Sign** | ISO 7816, `00 D1` TLV decoded (`A0` size/color/mfg, `A1` scan, `B1–B3`, `D1` compression/COS, `E0` extended table) | Clean-room LZO1X-1 (`F0 D3`) or raw (`F0 D2`), optional `00 20` PIN (`20 09 12 10` on EZ Sign), blocking `F0 D4` refresh (`85` v2 / `05` v1) to keep iOS Core NFC alive past 20s | Implemented for B&W / BWRY; `E0` Spectra 6 proof-only until verified |
| **Waveshare Rev2.2 / BWRY** | ISO 7816, historical bytes start `YZRCOS` (or explicit BWRY profile) | `CLA 0x74` unlock/register commands, 250B `74 9A` data blocks, `74 9B` busy poll; 2.7" Rev2.2 writes `176×296` RAM (`6,512B`) | Implemented |
| **Waveshare Classic** | `NFCMiFareTag` UID equals ASCII `WSDZ10m` | Raw `CD` commands (`CD 0D`, `CD 00 <panel>`, `CD 18`/`CD 19` 121B or `CD 08`, `CD 09`, `CD 0A` poll, `CD 04`) | Implemented |

## Core NFC Notes on iPhone

- `project.yml` declares `com.apple.developer.nfc.readersession.formats: [TAG]` (no deprecated `NDEF` entry) and `iso7816.select-identifiers: [D2760000850101, D2760000850100]`.
- Core NFC stops responding with code `102` (`readerTransceiveErrorTagResponseError`) when a passive frame takes longer than iOS's fixed reply window; the transport maps code `102` to `TagTransportError.noResponse` so VidaBay retries cleanly and refresh polling keeps feeding RF power.
- Never log or export raw UIDs, serial numbers, or VidaBay session tokens. Diagnostic and transfer logs in `Reader.swift` emit only protocol names, decoded panel dimensions/palettes, TLV tag keys/lengths on non-matches, packet counts, and timing.

## References

- [Zamua/inkframe](https://github.com/Zamua/inkframe) — VidaBay Snap `00 4A` protocol notes for Core NFC.
- [redphx/dithr](https://github.com/redphx/dithr) — FMSC, EZ Sign, Good Display, Reink, Xteink, and Waveshare device profiles.
- [cacack/keginker](https://github.com/cacack/keginker) — Waveshare Classic/Rev2.2 and iOS Core NFC blocking refresh timing budget.
- [niw/EPaperNFCSwift](https://github.com/niw/EPaperNFCSwift) — Core NFC blocking `F0 D4` refresh behavior.
- [solar2ain/ink-nfc-fmsc-by-pn532](https://github.com/solar2ain/ink-nfc-fmsc-by-pn532) — FMSC `00 D1` / `F0 D3` references.
