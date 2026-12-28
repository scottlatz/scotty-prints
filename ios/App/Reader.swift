import Foundation
import Combine
import CoreNFC
import UIKit

private struct CoreNFCISO7816Transport: ISO7816Transport, @unchecked Sendable {
    let tag: NFCISO7816Tag

    func sendAPDU(_ command: Data) async throws -> (data: Data, sw1: UInt8, sw2: UInt8) {
        guard let apdu = NFCISO7816APDU(data: command) else {
            throw TagTransportError.unsendable
        }
        do {
            return try await tag.sendCommand(apdu: apdu)
        } catch let error as NFCReaderError where error.code == .readerTransceiveErrorTagResponseError {
            throw TagTransportError.noResponse
        } catch {
            throw TagTransportError.linkLost(error.localizedDescription)
        }
    }
}

private struct CoreNFCMiFareTransport: MiFareTransport, @unchecked Sendable {
    let tag: NFCMiFareTag

    func sendMiFare(_ command: Data) async throws -> Data {
        do {
            return try await tag.sendMiFareCommand(commandPacket: command)
        } catch let error as NFCReaderError where error.code == .readerTransceiveErrorTagResponseError {
            throw TagTransportError.noResponse
        } catch {
            throw TagTransportError.linkLost(error.localizedDescription)
        }
    }
}

// Core NFC delegate callbacks use the main queue. No raw UID, serial, or session token is logged, saved, or shared.
final class Reader: NSObject, ObservableObject, NFCTagReaderSessionDelegate {
    private enum Operation {
        case detectOnly
        case checkFudanD1
        case identifyAny
        case sendPhoto(square: UIImage, preferredProfile: RFIDFrameProfile?)
    }

    @Published var message: String?
    @Published var busy = false
    @Published var progress: Double = 0
    @Published var stageText: String = ""
    @Published var lastTransferLog: String?
    @Published var lastTransferSucceeded: Bool?

    private var active: NFCTagReaderSession?
    private var operation: Operation = .detectOnly
    private var sessionLogs: [String] = []

    func scan(checkBoard: Bool = false) {
        start(
            operation: checkBoard ? .checkFudanD1 : .detectOnly,
            alert: checkBoard
                ? "Hold one Fudan magnet still for its board query."
                : "Hold the top of your iPhone against one frame. This only detects the tag."
        )
    }

    func identifyAnyFrame() {
        start(
            operation: .identifyAny,
            alert: "Hold the top back of your iPhone over the frame antenna to identify it."
        )
    }

    func sendPhoto(_ squareImage: UIImage, preferredProfile: RFIDFrameProfile?) {
        let label = preferredProfile?.displayTitle ?? "Auto-detect frame"
        start(
            operation: .sendPhoto(square: squareImage, preferredProfile: preferredProfile),
            alert: "Hold your iPhone still over \(label)."
        )
    }

    private func start(operation: Operation, alert: String) {
        guard !busy else { return }
        guard NFCTagReaderSession.readingAvailable,
              let session = NFCTagReaderSession(pollingOption: [.iso14443, .iso15693], delegate: self, queue: .main) else {
            message = "NFC unavailable on this device."
            lastTransferSucceeded = false
            return
        }
        self.operation = operation
        busy = true
        message = nil
        progress = 0
        stageText = "Waiting for frame…"
        lastTransferSucceeded = nil
        sessionLogs = []
        active = session
        session.alertMessage = alert
        session.begin()
    }

    private func appendLog(_ line: String) {
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.sessionLogs.append(line)
            self.lastTransferLog = self.sessionLogs.joined(separator: "\n")
        }
    }

    private func updateProgress(_ value: Double, _ text: String, session: NFCTagReaderSession) {
        DispatchQueue.main.async { [weak self] in
            guard let self, session === self.active else { return }
            self.progress = value
            self.stageText = text
            session.alertMessage = text
        }
    }

    func tagReaderSessionDidBecomeActive(_ session: NFCTagReaderSession) {}

    func tagReaderSession(_ session: NFCTagReaderSession, didInvalidateWithError error: Error) {
        guard session === active else { return }
        active = nil
        busy = false
        if let nfcError = error as? NFCReaderError,
           nfcError.code == .readerSessionInvalidationErrorUserCanceled {
            stageText = ""
            return
        }
        if message == nil {
            message = "No result. " + error.localizedDescription
            stageText = "Session ended."
        }
    }

    func tagReaderSession(_ session: NFCTagReaderSession, didDetect tags: [NFCTag]) {
        guard session === active else { return }
        guard tags.count == 1, let tag = tags.first else {
            session.alertMessage = "Move other frames away and try again."
            session.restartPolling()
            return
        }

        let op = operation
        switch op {
        case .detectOnly:
            handleDetectOnly(tag, session: session)
        case .checkFudanD1:
            handleFudanD1Only(tag, session: session)
        case .identifyAny:
            handleIdentifyAny(tag, session: session)
        case .sendPhoto(let square, let preferred):
            handleSendPhoto(tag, square: square, preferred: preferred, session: session)
        }
    }

    private func handleDetectOnly(_ tag: NFCTag, session: NFCTagReaderSession) {
        let detail: String
        switch tag {
        case .iso15693(let t):
            detail = String(format: "ISO 15693 • manufacturer 0x%02X", Int(t.icManufacturerCode))
        case .miFare(let t):
            let classic = WaveshareProtocol.isClassicUID(t.identifier) ? " • Waveshare Classic (WSDZ10m)" : ""
            detail = "MIFARE • family code \(t.mifareFamily.rawValue) • historical bytes \(t.historicalBytes?.count ?? 0)\(classic)"
        case .iso7816(let t):
            let rev22 = WaveshareProtocol.isRev22HistoricalBytes(t.historicalBytes) ? " • Waveshare Rev2.2 (YZRCOS)" : ""
            detail = "ISO 7816 • selected AID \(t.initialSelectedAID)\(rev22)"
        case .feliCa:
            detail = "FeliCa"
        @unknown default:
            detail = "Unknown family"
        }
        message = detail + " • Detection only."
        session.alertMessage = "Tag detected. No changes made."
        session.invalidate()
    }

    private func handleFudanD1Only(_ tag: NFCTag, session: NFCTagReaderSession) {
        guard case .iso7816(let card) = tag else {
            message = "Tag is not ISO 7816. Fudan D1 query skipped."
            session.alertMessage = "Not an ISO 7816 frame."
            session.invalidate()
            return
        }
        let heading = "ISO 7816 • selected application \(card.initialSelectedAID)"
        guard BoardCheck.eligible(card.identifier) else {
            message = heading + " • Identifier outside expected family. Query skipped."
            session.alertMessage = "Query skipped."
            session.invalidate()
            return
        }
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

    private func handleIdentifyAny(_ tag: NFCTag, session: NFCTagReaderSession) {
        if case .iso15693(let t) = tag {
            let report = String(format: "ISO 15693 • manufacturer 0x%02X\nNo direct image writer enabled for ISO 15693.", Int(t.icManufacturerCode))
            message = report
            appendLog(report)
            session.alertMessage = "ISO 15693 tag detected."
            session.invalidate()
            return
        }
        if case .miFare(let t) = tag {
            let isClassic = WaveshareProtocol.isClassicUID(t.identifier)
            let report = isClassic
                ? "Waveshare Classic (UID WSDZ10m)\nProtocol: MIFARE CD raw frames\nReady for direct B&W transfer."
                : "MIFARE tag • family \(t.mifareFamily.rawValue) • historical bytes \(t.historicalBytes?.count ?? 0)\nUnrecognized frame family."
            message = report
            appendLog(report)
            session.alertMessage = isClassic ? "Waveshare Classic identified." : "Tag detected."
            session.invalidate()
            return
        }
        guard case .iso7816(let card) = tag else {
            message = "Unsupported tag family for RFID photo frames."
            session.invalidate()
            return
        }

        let isRev22 = WaveshareProtocol.isRev22HistoricalBytes(card.historicalBytes)
        let aid = card.initialSelectedAID
        let uid = card.identifier

        session.connect(to: tag) { [weak self] error in
            guard let self else { return }
            guard error == nil else {
                DispatchQueue.main.async {
                    self.message = "Could not connect to ISO 7816 tag."
                    session.invalidate(errorMessage: "Connection failed.")
                }
                return
            }

            let transport = CoreNFCISO7816Transport(tag: card)
            Task {
                // Allow passive RF energy harvesting to stabilize.
                try? await Task.sleep(nanoseconds: 600_000_000)
                let lines = await self.probeISO7816(transport: transport, aid: aid, uid: uid, isRev22: isRev22)
                let report = lines.joined(separator: "\n")
                await MainActor.run {
                    guard session === self.active else { return }
                    self.message = report
                    self.lastTransferLog = report
                    self.stageText = "Identified."
                    session.alertMessage = "Frame identified. See report."
                    session.invalidate()
                }
            }
        }
    }

    private func probeISO7816(transport: ISO7816Transport, aid: String, uid: Data, isRev22: Bool) async -> [String] {
        var lines = ["ISO 7816 • AID \(aid)"]
        if isRev22 {
            lines.append("Detected: Waveshare Rev2.2 (YZRCOS historical bytes)")
            lines.append("Protocol: CLA 74 ISO-DEP")
            return lines
        }

        // 1. Try VidaBay Snap read-only status (`00 4A`)
        if let stRes = try? await transport.sendAPDU(VidaBayProtocol.statusQueryAPDU),
           let st = VidaBayProtocol.parseStatus(stRes.data, sw1: stRes.sw1, sw2: stRes.sw2) {
            lines.append("VidaBay status: chip \(st.chipHex) • cipher 0x\(String(format: "%02X", st.cipher))")
            if st.is2652Variant {
                lines.append("Variant: 26 52 bare-frame (not directly supported via Core NFC ISO 7816).")
            } else if let infoRes = try? await transport.sendAPDU(VidaBayProtocol.infoReadAPDU),
                      let info = VidaBayProtocol.parseInfo(infoRes.data, sw1: infoRes.sw1, sw2: infoRes.sw2) {
                lines.append("Detected: VidaBay Snap • \(info.modelName) • \(info.width)×\(info.height)")
                lines.append("Protocol: 00 4A APDU • trailing packet: \(info.needsTrailingPacket ? "yes" : "no")")
            } else {
                lines.append("VidaBay info read did not return expected descriptor.")
            }
            return lines
        }

        // 2. Try FMSC / Good Display / EZ Sign / Reink / Xteink read-only `00 D1`
        if let d1Res = try? await transport.sendAPDU(BoardCheck.request) {
            lines.append(BoardCheck.report(d1Res.data, uid: uid, sw1: d1Res.sw1, sw2: d1Res.sw2))
            if let cfg = BoardCheck.parseFMSC(d1Res.data, uid: uid) {
                if let match = RFIDFrameProfile.matching(width: cfg.width, height: cfg.height, palette: cfg.einkPalette, family: .fmsc) {
                    lines.append("Matched profile: \(match.displayTitle) (\(match.supportsDirectWrite ? "ready to write" : "proof only"))")
                }
            }
            return lines
        }

        lines.append("No recognized VidaBay (00 4A), FMSC (00 D1), or Waveshare (YZRCOS) response.")
        lines.append("No write commands were sent.")
        return lines
    }

    private func handleSendPhoto(_ tag: NFCTag, square: UIImage, preferred: RFIDFrameProfile?, session: NFCTagReaderSession) {
        let start = Date()
        let log: @Sendable (String) -> Void = { [weak self] line in
            let elapsed = String(format: "%.2fs", Date().timeIntervalSince(start))
            self?.appendLog("[\(elapsed)] \(line)")
        }
        let reportProgress: @Sendable (Double, String) -> Void = { [weak self] value, text in
            self?.updateProgress(value, text, session: session)
        }

        // Waveshare Classic (MIFARE raw CD frames)
        if case .miFare(let miFare) = tag {
            guard WaveshareProtocol.isClassicUID(miFare.identifier) else {
                message = "Tag is not a recognized Waveshare Classic (WSDZ10m) frame. Nothing was written."
                lastTransferSucceeded = false
                session.invalidate(errorMessage: "Unsupported frame.")
                return
            }
            guard let target = (preferred?.family == .waveshareClassic ? preferred : RFIDFrameProfile.catalog.first { $0.id == "waveshare-270-classic" }) else {
                message = "Select a Waveshare Classic profile first. Nothing was written."
                lastTransferSucceeded = false
                session.invalidate(errorMessage: "Select profile.")
                return
            }
            guard let dithered = Ink.dither(square, width: target.width, height: target.height, palette: target.palette) else {
                message = "Could not dither photo for \(target.displayTitle)."
                lastTransferSucceeded = false
                session.invalidate(errorMessage: "Image error.")
                return
            }
            session.connect(to: tag) { [weak self] error in
                guard let self else { return }
                guard error == nil else {
                    DispatchQueue.main.async {
                        self.message = "Could not connect to Waveshare Classic frame."
                        self.lastTransferSucceeded = false
                        session.invalidate(errorMessage: "Connection failed.")
                    }
                    return
                }
                let transport = CoreNFCMiFareTransport(tag: miFare)
                Task {
                    do {
                        let outcome = try await WaveshareProtocol.executeClassicWrite(
                            transport: transport,
                            profile: target,
                            indices: dithered.indices,
                            progress: reportProgress,
                            log: log
                        )
                        await MainActor.run {
                            guard session === self.active else { return }
                            self.message = outcome.message
                            self.lastTransferSucceeded = true
                            session.alertMessage = outcome.confirmed ? "Display updated!" : "Refresh sent."
                            session.invalidate()
                        }
                    } catch {
                        await MainActor.run {
                            guard session === self.active else { return }
                            self.message = "Transfer stopped: \(error.localizedDescription)"
                            self.lastTransferSucceeded = false
                            session.invalidate(errorMessage: "Transfer stopped.")
                        }
                    }
                }
            }
            return
        }

        // ISO 7816 / ISO-DEP families: VidaBay, FMSC, Waveshare Rev2.2
        guard case .iso7816(let card) = tag else {
            message = "Unsupported tag family. Nothing was written."
            lastTransferSucceeded = false
            session.invalidate(errorMessage: "Unsupported frame.")
            return
        }

        let isRev22 = WaveshareProtocol.isRev22HistoricalBytes(card.historicalBytes)
        let uid = card.identifier

        session.connect(to: tag) { [weak self] error in
            guard let self else { return }
            guard error == nil else {
                DispatchQueue.main.async {
                    self.message = "Could not connect to frame. Keep your phone steady and try again."
                    self.lastTransferSucceeded = false
                    session.invalidate(errorMessage: "Connection failed.")
                }
                return
            }

            let transport = CoreNFCISO7816Transport(tag: card)
            Task {
                do {
                    reportProgress(0.02, "Powering frame & identifying…")
                    try? await Task.sleep(nanoseconds: 600_000_000)

                    let outcome: TransferOutcome
                    if isRev22 || preferred?.family == .waveshareRev22 {
                        guard let profile = (preferred?.family == .waveshareRev22 ? preferred : RFIDFrameProfile.catalog.first { $0.id == "waveshare-270-rev22" }) else {
                            throw TagTransportError.protocolError("Select a Waveshare Rev2.2/BWRY profile first.")
                        }
                        guard let dithered = Ink.dither(square, width: profile.width, height: profile.height, palette: profile.palette) else {
                            throw TagTransportError.protocolError("Could not dither image.")
                        }
                        outcome = try await WaveshareProtocol.executeRev22Write(
                            transport: transport,
                            profile: profile,
                            indices: dithered.indices,
                            progress: reportProgress,
                            log: log
                        )
                    } else if preferred == nil || preferred?.family == .vidabayAPDU {
                        // Try VidaBay `00 4A` first; if Auto-detect, fall through to FMSC `00 D1`.
                        if let stRes = try? await transport.sendAPDU(VidaBayProtocol.statusQueryAPDU),
                           let st = VidaBayProtocol.parseStatus(stRes.data, sw1: stRes.sw1, sw2: stRes.sw2) {
                            if st.is2652Variant {
                                throw TagTransportError.protocolError("VidaBay 26 52 bare-frame variant is not supported by Core NFC ISO 7816. Nothing was written.")
                            }
                            guard let infoRes = try? await transport.sendAPDU(VidaBayProtocol.infoReadAPDU),
                                  let info = VidaBayProtocol.parseInfo(infoRes.data, sw1: infoRes.sw1, sw2: infoRes.sw2) else {
                                throw TagTransportError.protocolError("Could not read VidaBay screen info. Nothing was written.")
                            }
                            if let pref = preferred, (pref.width != info.width || pref.height != info.height) {
                                throw TagTransportError.protocolError("Frame reported \(info.width)×\(info.height), but \(pref.displayTitle) is \(pref.resolutionLabel).")
                            }
                            let mirror = preferred?.flipHorizontal ?? (info.width == 240 && info.height == 240)
                            guard let dithered = Ink.dither(square, width: info.width, height: info.height, palette: .bwry) else {
                                throw TagTransportError.protocolError("Could not dither image.")
                            }
                            outcome = try await VidaBayProtocol.executeWrite(
                                transport: transport,
                                info: info,
                                indices: dithered.indices,
                                mirrorHorizontal: mirror,
                                progress: reportProgress,
                                log: log
                            )
                        } else if preferred?.family == .vidabayAPDU {
                            throw TagTransportError.protocolError("Frame did not answer VidaBay 00 4A status query. Nothing was written.")
                        } else {
                            outcome = try await self.identifyAndWriteFMSC(
                                transport: transport,
                                uid: uid,
                                square: square,
                                preferred: nil,
                                progress: reportProgress,
                                log: log
                            )
                        }
                    } else if preferred?.family == .fmsc {
                        outcome = try await self.identifyAndWriteFMSC(
                            transport: transport,
                            uid: uid,
                            square: square,
                            preferred: preferred,
                            progress: reportProgress,
                            log: log
                        )
                    } else {
                        throw TagTransportError.protocolError("Selected profile does not support direct NFC writing.")
                    }

                    await MainActor.run {
                        guard session === self.active else { return }
                        self.message = outcome.message
                        self.lastTransferSucceeded = outcome.confirmed
                        session.alertMessage = outcome.confirmed ? "Display updated!" : "Refresh sent — check frame."
                        session.invalidate()
                    }
                } catch {
                    log("Error: \(error.localizedDescription)")
                    await MainActor.run {
                        guard session === self.active else { return }
                        self.message = "Transfer stopped: \(error.localizedDescription)"
                        self.lastTransferSucceeded = false
                        session.invalidate(errorMessage: "Transfer stopped.")
                    }
                }
            }
        }
    }

    private func identifyAndWriteFMSC(
        transport: ISO7816Transport,
        uid: Data,
        square: UIImage,
        preferred: RFIDFrameProfile?,
        progress: @Sendable (Double, String) -> Void,
        log: @Sendable (String) -> Void
    ) async throws -> TransferOutcome {
        let d1 = try await transport.sendAPDU(BoardCheck.request)
        guard let config = BoardCheck.parseFMSC(d1.data, uid: uid) else {
            throw TagTransportError.protocolError("Frame did not return a recognized FMSC 00 D1 layout. Nothing was written.")
        }
        let target: RFIDFrameProfile
        if let preferred {
            target = preferred
        } else if let matched = RFIDFrameProfile.matching(width: config.width, height: config.height, palette: config.einkPalette, family: .fmsc) {
            target = matched
        } else {
            throw TagTransportError.protocolError("Identified FMSC \(config.width)×\(config.height) \(config.paletteLabel), but no matching write profile is configured.")
        }
        guard target.supportsDirectWrite, !config.hasExtendedColorTable else {
            throw TagTransportError.protocolError("\(target.displayTitle) is currently proof-only until extended color plane writes are verified.")
        }
        guard let dithered = Ink.dither(square, width: target.width, height: target.height, palette: target.palette) else {
            throw TagTransportError.protocolError("Could not dither image.")
        }
        return try await FMSCProtocol.executeWrite(
            transport: transport,
            config: config,
            profile: target,
            indices: dithered.indices,
            progress: progress,
            log: log
        )
    }
}
