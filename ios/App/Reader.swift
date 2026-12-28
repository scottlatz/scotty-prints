import Foundation
import Combine
import CoreNFC

// Core NFC delegate callbacks use the main queue. No raw UID is logged, saved or included in a report.
final class Reader: NSObject, ObservableObject, NFCTagReaderSessionDelegate {
    @Published var message: String?
    @Published var busy = false
    private var active: NFCTagReaderSession?
    private var check = false

    func scan(checkBoard: Bool = false) {
        guard !busy else { return }
        guard NFCTagReaderSession.readingAvailable,
              let session = NFCTagReaderSession(pollingOption: [.iso14443, .iso15693], delegate: self, queue: .main) else {
            message = "NFC unavailable on this device."
            return
        }
        check = checkBoard
        busy = true
        message = nil
        active = session
        session.alertMessage = check
            ? "Hold one Fudan magnet still for its board query."
            : "Hold the top of your iPhone against one magnet. This only detects the tag."
        session.begin()
    }

    func tagReaderSessionDidBecomeActive(_ session: NFCTagReaderSession) {}

    func tagReaderSession(_ session: NFCTagReaderSession, didInvalidateWithError error: Error) {
        guard session === active else { return }
        active = nil
        busy = false
        if let nfcError = error as? NFCReaderError,
           nfcError.code == .readerSessionInvalidationErrorUserCanceled {
            return
        }
        if message == nil {
            message = "No result. " + error.localizedDescription
        }
    }

    func tagReaderSession(_ session: NFCTagReaderSession, didDetect tags: [NFCTag]) {
        guard session === active else { return }
        guard tags.count == 1, let tag = tags.first else {
            session.alertMessage = "Move other tags away and try again."
            session.restartPolling()
            return
        }
        let detail: String
        switch tag {
        case .iso15693(let t):
            detail = String(format: "ISO 15693 • manufacturer 0x%02X", Int(t.icManufacturerCode))
        case .miFare(let t):
            detail = "MIFARE • family code " + String(t.mifareFamily.rawValue) + " • historical bytes " + String(t.historicalBytes?.count ?? 0)
        case .iso7816(let t):
            let heading = "ISO 7816 • selected application " + t.initialSelectedAID
            if check && BoardCheck.eligible(t.identifier) {
                check = false
                probe(session, tag, t, heading)
                return
            }
            detail = heading + (check ? " • Identifier outside expected family. Query skipped." : "")
        case .feliCa:
            detail = "FeliCa"
        @unknown default:
            detail = "Unknown family"
        }
        message = detail + " • Detection only. Write compatibility unknown."
        session.alertMessage = "Tag detected. No changes made."
        session.invalidate()
    }

    private func probe(_ session: NFCTagReaderSession, _ tag: NFCTag, _ card: NFCISO7816Tag, _ heading: String) {
        session.connect(to: tag) { [weak self] error in
            DispatchQueue.main.async { [weak self] in
                guard let self, session === self.active else { return }
                guard error == nil, let query = NFCISO7816APDU(data: BoardCheck.request) else {
                    self.message = heading + "\nCould not connect. Query skipped."
                    session.invalidate(errorMessage: "Connection failed.")
                    return
                }
                session.alertMessage = "Keep the magnet in place."
                // Allow passive RF energy harvesting to stabilize before sending the D1 APDU.
                DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in
                    guard let self, session === self.active else { return }
                    card.sendCommand(apdu: query) { [weak self] data, sw1, sw2, error in
                        DispatchQueue.main.async { [weak self] in
                            guard let self, session === self.active else { return }
                            guard error == nil else {
                                self.message = heading + "\nNo complete D1 response."
                                session.invalidate(errorMessage: "No complete response.")
                                return
                            }
                            self.message = heading + "\n" + BoardCheck.report(data, uid: card.identifier, sw1: sw1, sw2: sw2)
                            session.alertMessage = "Response received. See the diagnostic report."
                            session.invalidate()
                        }
                    }
                }
            }
        }
    }
}
