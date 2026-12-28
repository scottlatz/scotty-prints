# VidaBay Snap compatibility

The test magnet appeared as ISO 7816 from Shanghai Fudan Microelectronics in NFC Tools. Its seven-byte identifier began with `1D`. A generic writable flag does not establish image-transfer support. Keep the remaining identifier, raw traces and personal photos out of reports.

[Apple Core NFC](https://developer.apple.com/documentation/corenfc/nfctagreadersession) supplies the iPhone tag interface. Note that `project.yml` declares standard NDEF AIDs (`D2760000850101`, `D2760000850100`) in `com.apple.developer.nfc.readersession.iso7816.select-identifiers`. Core NFC automatically sends `SELECT AID` before delivering an `.iso7816` tag; if the magnet does not answer those AIDs or expects raw commands without an NDEF `SELECT`, iOS may surface it as `.miFare` or fail the `D1` query.

[DITHR](https://github.com/redphx/dithr) lists VidaBay as unsupported. An [open-source Fudan writer](https://github.com/solar2ain/ink-nfc-fmsc-by-pn532) uses a `D1` configuration query on FMSC boards. This magnet has no verified command set yet.

The opt-in iOS query checks the response structure and compares the identifier locally. If a `9000` response parses as valid TLV but does not match expected FMSC field lengths, the report prints only the tag keys and byte lengths (`TLV tags: ...`), never tag values or UIDs. A matching response narrows the candidate family. It does not authorize a driver change or prove the display size, color order or refresh sequence. The web e-ink proof uses a provisional `240 × 240` clamped serpentine dither. Never send a framed PNG directly to a display controller.

The goal is for a recipient to update a gifted magnet with a different iPhone and no vendor app or shared account. Confirm the actual display visually, including after removing power. A successful NFC scan alone is insufficient.
