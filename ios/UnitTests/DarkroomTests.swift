import XCTest
import UIKit
@testable import LittlePrint

private actor MockISO7816Transport: ISO7816Transport {
    var sentCommands: [Data] = []
    private let handler: @Sendable (Data) throws -> (Data, UInt8, UInt8)

    init(handler: @escaping @Sendable (Data) throws -> (Data, UInt8, UInt8)) {
        self.handler = handler
    }

    func sendAPDU(_ command: Data) async throws -> (data: Data, sw1: UInt8, sw2: UInt8) {
        sentCommands.append(command)
        return try handler(command)
    }

    func commands() -> [Data] {
        sentCommands
    }
}

private actor MockMiFareTransport: MiFareTransport {
    var sentCommands: [Data] = []
    private let handler: @Sendable (Data) throws -> Data

    init(handler: @escaping @Sendable (Data) throws -> Data) {
        self.handler = handler
    }

    func sendMiFare(_ command: Data) async throws -> Data {
        sentCommands.append(command)
        return try handler(command)
    }

    func commands() -> [Data] {
        sentCommands
    }
}

final class DarkroomTests: XCTestCase {
    private func solidImage(width: Int, height: Int, color: UIColor) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let size = CGSize(width: width, height: height)
        return UIGraphicsImageRenderer(size: size, format: format).image { _ in
            color.setFill()
            UIRectFill(CGRect(origin: .zero, size: size))
        }
    }

    private func rgbaBytes(of image: UIImage) -> (width: Int, height: Int, bytes: [UInt8])? {
        guard let cg = image.cgImage else { return nil }
        let w = cg.width
        let h = cg.height
        var bytes = [UInt8](repeating: 0, count: w * h * 4)
        guard let ctx = CGContext(
            data: &bytes,
            width: w,
            height: h,
            bitsPerComponent: 8,
            bytesPerRow: w * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue
        ) else {
            return nil
        }
        ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
        return (w, h, bytes)
    }

    private func buildFMSCFrame(uid: Data, width: Int, height: Int, colorByte: UInt8, mfg: UInt8 = 0x10, compression: UInt8 = 0x01, includeB3: Bool = true) -> Data {
        var a0 = Data([mfg, 0x00, colorByte])
        a0.append(UInt8((height >> 8) & 0xFF))
        a0.append(UInt8(height & 0xFF))
        a0.append(UInt8((width >> 8) & 0xFF))
        a0.append(UInt8(width & 0xFF))

        var entries: [(UInt8, Data)] = [
            (0xC1, uid),
            (0xC0, Data([0x20, 0x1E, 0xA0, 0x01])),
            (0xA0, a0),
            (0xA1, Data([0x01, 0x04, 0x00, 0x01, 0x02, 0x03, 0x00])),
            (0xD1, Data([compression, 0x20, 0, 0, 0, 0, 0])),
            (0xB1, Data([0x0C]))
        ]
        if includeB3 {
            entries.append((0xB3, Data([0x00])))
        }
        var frame = Data()
        for (tag, bytes) in entries {
            frame.append(tag)
            frame.append(UInt8(bytes.count))
            frame.append(bytes)
        }
        return frame
    }

    func testBoardCheckReportsAndRedaction() {
        let uid = Data([0x1D, 0x02, 0x03, 0x04, 0x05, 0x06, 0x07])
        let uidHex = uid.map { String(format: "%02X", Int($0)) }.joined()
        let frame = buildFMSCFrame(uid: uid, width: 400, height: 300, colorByte: 0x31)
        let minimalFrame = buildFMSCFrame(uid: uid, width: 400, height: 300, colorByte: 0x31, includeB3: false)

        let report = BoardCheck.report(frame, uid: uid, sw1: 0x90, sw2: 0)
        XCTAssertTrue(report.contains("layout and tag ID match"))
        XCTAssertTrue(report.contains("400×300"))
        XCTAssertTrue(report.contains("BWRY"))
        XCTAssertFalse(report.contains(uidHex))

        let parsed = BoardCheck.parseFMSC(frame, uid: uid)
        XCTAssertEqual(parsed?.width, 400)
        XCTAssertEqual(parsed?.height, 300)
        XCTAssertEqual(parsed?.einkPalette, .bwry)
        XCTAssertEqual(parsed?.manufacturerName, "YUANTAI")
        XCTAssertEqual(parsed?.compressionSupported, true)
        XCTAssertEqual(parsed?.hasBattery, false)

        XCTAssertFalse(BoardCheck.report(minimalFrame, uid: Data([0x1D, 1, 1, 1, 1, 1, 1]), sw1: 0x90, sw2: 0).contains("layout and tag ID match"))
        XCTAssertFalse(BoardCheck.report(minimalFrame, uid: uid, sw1: 0x6A, sw2: 0).contains("layout and tag ID match"))
        XCTAssertFalse(BoardCheck.report(minimalFrame + minimalFrame, uid: uid, sw1: 0x90, sw2: 0).contains("layout and tag ID match"))
        for i in 0..<minimalFrame.count {
            XCTAssertFalse(BoardCheck.report(Data(minimalFrame.prefix(i)), uid: uid, sw1: 0x90, sw2: 0).contains("layout and tag ID match"))
        }

        var altFrame = Data()
        for (tag, bytes) in [(0xC1, uid), (0xC0, Data(count: 4)), (0xA0, Data(count: 6))] {
            altFrame.append(UInt8(tag))
            altFrame.append(UInt8(bytes.count))
            altFrame.append(bytes)
        }
        let altReport = BoardCheck.report(altFrame, uid: uid, sw1: 0x90, sw2: 0)
        XCTAssertTrue(altReport.contains("TLV tags: C1(7) C0(4) A0(6)"))
        XCTAssertTrue(altReport.contains("No verified FMSC configuration."))
        XCTAssertFalse(altReport.contains(uidHex))
    }

    func testInkClampedSerpentineDitheringAndMultiPalette() {
        let colors: [UIColor] = [
            UIColor(red: 0, green: 0.5, blue: 0.5, alpha: 1),
            .blue,
            .white,
            .black
        ]
        for palette in EinkPalette.allCases {
            let source = solidImage(width: 120, height: 90, color: colors[0])
            guard let res = Ink.dither(source, width: 100, height: 60, palette: palette),
                  let info = rgbaBytes(of: res.preview) else {
                XCTFail("Ink.dither returned nil for \(palette.rawValue)")
                continue
            }
            XCTAssertEqual(info.width, 100)
            XCTAssertEqual(info.height, 60)
            XCTAssertEqual(res.indices.count, 100 * 60)
            for idx in res.indices {
                XCTAssertLessThan(Int(idx), palette.previewRGB.count)
            }
        }

        for mono in [false, true] {
            for color in colors {
                let source = solidImage(width: 120, height: 90, color: color)
                guard let rendered = Ink.render(source, mono: mono),
                      let info = rgbaBytes(of: rendered) else {
                    XCTFail("Ink.render returned nil for mono=\(mono)")
                    continue
                }
                XCTAssertEqual(info.width, 240)
                XCTAssertEqual(info.height, 180)
            }
        }
    }

    func testPrintStoreSquareCropZoomRotate() {
        let sample = solidImage(width: 1254, height: 940, color: UIColor(red: 0.2, green: 0.5, blue: 0.6, alpha: 1))
        for fit in [false, true] {
            for turns in 0...3 {
                let squared = PrintStore.square(sample, fit: fit, shift: CGSize(width: 0.1, height: -0.1), zoom: 1.5, quarterTurns: turns)
                guard let cg = squared.cgImage else {
                    XCTFail("Missing cgImage for fit=\(fit), turns=\(turns)")
                    continue
                }
                XCTAssertEqual(cg.width, 1080)
                XCTAssertEqual(cg.height, 1080)
            }
        }
    }

    func testDarkroomEngineProcessesAllStocks() {
        let sample = solidImage(width: 160, height: 120, color: UIColor(red: 0.72, green: 0.45, blue: 0.30, alpha: 1))
        for proc in DarkroomProcess.allCases {
            let recipe = DarkroomRecipe(
                process: proc,
                exposure: 0.4,
                contrast: 3.25,
                highlights: -20,
                shadows: 25,
                warmth: 18,
                grain: 30,
                vignette: 25
            )
            let out = DarkroomEngine.process(sample, recipe: recipe)
            guard let cg = out.cgImage else {
                XCTFail("DarkroomEngine.process returned nil cgImage for \(proc.rawValue)")
                continue
            }
            XCTAssertGreaterThan(cg.width, 0)
            XCTAssertGreaterThan(cg.height, 0)
        }
    }

    func testDarkroomFramedOutputsAndInnerSquare() {
        let square = solidImage(width: 1080, height: 1080, color: UIColor(red: 0.8, green: 0.65, blue: 0.3, alpha: 1))
        for frame in PrintFrame.allCases {
            let framed = DarkroomEngine.renderFramed(
                square,
                frame: frame,
                caption: "Pacific Coast",
                processName: DarkroomProcess.portra.name,
                exposureLabel: "+0.0 EV"
            )
            guard let cg = framed.cgImage else {
                XCTFail("renderFramed returned nil cgImage for \(frame.rawValue)")
                continue
            }
            if frame == .borderless {
                XCTAssertEqual(cg.width, 1080)
                XCTAssertEqual(cg.height, 1080)
            } else {
                XCTAssertEqual(cg.width, 1200)
                XCTAssertEqual(cg.height, 1380)
            }

            guard let inner = DarkroomEngine.innerSquare(from: framed, frame: frame),
                  let innerCG = inner.cgImage else {
                XCTFail("innerSquare returned nil for \(frame.rawValue)")
                continue
            }
            XCTAssertEqual(innerCG.width, innerCG.height)
            XCTAssertEqual(innerCG.width, frame == .mat ? 960 : 1080)
        }
    }

    func testLZO1XRoundTripCompressionAndLiteralStream() {
        var cases: [Data] = [
            Data(),
            Data([0x01]),
            Data([0x01, 0x02, 0x03]),
            Data([0x01, 0x02, 0x03, 0x04]),
            Data(repeating: 0x55, count: 18),
            Data(repeating: 0x55, count: 19),
            Data(repeating: 0xAA, count: 238),
            Data(repeating: 0xAA, count: 274),
            Data(repeating: 0x01, count: 2000)
        ]

        // Alternating dither-like pattern
        var pattern = [UInt8]()
        for i in 0..<2000 {
            pattern.append(UInt8((i % 7 == 0) ? 0xE4 : 0x55))
        }
        cases.append(Data(pattern))

        // Pseudo-random incompressible buffer
        var rng: UInt32 = 0x12345678
        var noise = [UInt8]()
        for _ in 0..<2000 {
            rng = rng &* 1664525 &+ 1013904223
            noise.append(UInt8((rng >> 16) & 0xFF))
        }
        cases.append(Data(noise))

        for (index, input) in cases.enumerated() {
            let lit = LZO1X.literalStream(input)
            XCTAssertEqual(LZO1X.decompress(lit), input, "literalStream round-trip failed on case \(index) (len=\(input.count))")

            let comp = LZO1X.compress(input)
            XCTAssertEqual(LZO1X.decompress(comp), input, "compress round-trip failed on case \(index) (len=\(input.count))")
        }

        // Verify solid repeating payload compresses substantially
        let solid = Data(repeating: 0x55, count: 2000)
        XCTAssertLessThan(LZO1X.compress(solid).count, 100)
    }

    func testVidaBayProtocolPackingParsingAndMockWrite() async throws {
        // Parse status (normal vs 26 52 variant)
        let normalStatus = Data([0x50, 0x20, 0x90, 0x00, 0x12, 0x34, 0x00, 0x00])
        let st = VidaBayProtocol.parseStatus(normalStatus, sw1: 0x90, sw2: 0x00)
        XCTAssertEqual(st?.chipID, 0x1234)
        XCTAssertEqual(st?.is2652Variant, false)

        let v2652 = Data([0x50, 0x20, 0x90, 0x00, 0x26, 0x52, 0x00, 0x01])
        XCTAssertEqual(VidaBayProtocol.parseStatus(v2652, sw1: 0x90, sw2: 0x00)?.is2652Variant, true)

        // Parse 400x400 SN3H-G-31-V505 info payload (requires trailing packet)
        var infoBody = [UInt8](repeating: 0, count: 34)
        infoBody[0] = 0x50; infoBody[1] = 0x20
        infoBody[2] = 0x90; infoBody[3] = 0x00
        let fw = Array("SN3H-G-31-V505".utf8)
        for i in 0..<fw.count { infoBody[2 + 6 + i] = fw[i] }
        infoBody[2 + 21] = 0x01; infoBody[2 + 22] = 0x90 // width = 400
        infoBody[2 + 23] = 0x01; infoBody[2 + 24] = 0x90 // height = 400
        infoBody[30] = 0xAA; infoBody[31] = 0xBB; infoBody[32] = 0xCC; infoBody[33] = 0xDD
        guard let info = VidaBayProtocol.parseInfo(Data(infoBody), sw1: 0x90, sw2: 0x00) else {
            XCTFail("Failed to parse VidaBayInfo")
            return
        }
        XCTAssertEqual(info.width, 400)
        XCTAssertEqual(info.height, 400)
        XCTAssertEqual(info.firmwareVersion, 505)
        XCTAssertTrue(info.needsTrailingPacket)
        XCTAssertEqual(info.sessionToken, [0xAA, 0xBB, 0xCC, 0xDD])

        // 400x400 -> 40,000 bytes -> 223 chunks; 240x240 -> 14,400 bytes -> 80 chunks
        let packed400 = VidaBayProtocol.packImage(indices: [UInt8](repeating: 1, count: 400 * 400), width: 400, height: 400, mirrorHorizontal: false)
        XCTAssertEqual(packed400.count, 40_000)
        XCTAssertEqual(VidaBayProtocol.buildChunks(from: packed400).count, 223)

        let packed240 = VidaBayProtocol.packImage(indices: [UInt8](repeating: 2, count: 240 * 240), width: 240, height: 240, mirrorHorizontal: true)
        XCTAssertEqual(packed240.count, 14_400)
        XCTAssertEqual(VidaBayProtocol.buildChunks(from: packed240).count, 80)

        // Full mock write for 400x400 + trailing packet #224 + refresh completion
        let mock = MockISO7816Transport { cmd in
            let b = [UInt8](cmd)
            if b.count >= 9 && b[5] == 0x00 && b[6] == 0x4A && b[7] == 0x09 && b[8] == 0x01 {
                // Write start -> request packet 1
                var r = [UInt8](repeating: 0, count: 10)
                r[0] = 0x50; r[1] = 0x20; r[2] = 0x90; r[3] = 0x00
                r[8] = 0x00; r[9] = 0x01
                return (Data(r), 0x90, 0x00)
            }
            if b.count >= 11 && b[5] == 0x00 && b[6] == 0x4A && b[7] == 0x09 && b[8] == 0x02 {
                let pkt = (Int(b[9]) << 8) | Int(b[10])
                let next = pkt + 1
                var r = [UInt8](repeating: 0, count: 10)
                r[0] = 0x50; r[1] = 0x20; r[2] = 0x90; r[3] = 0x00
                r[8] = UInt8((next >> 8) & 0xFF)
                r[9] = UInt8(next & 0xFF)
                return (Data(r), 0x90, 0x00)
            }
            if b.count >= 9 && b[5] == 0x00 && b[6] == 0x4A && b[7] == 0x05 && b[8] == 0x00 {
                // Refresh complete (`09 03`, status `00`)
                var r = [UInt8](repeating: 0, count: 10)
                r[0] = 0x50; r[1] = 0x20; r[2] = 0x90; r[3] = 0x00
                r[4] = 0x09; r[5] = 0x03; r[7] = 0x00
                return (Data(r), 0x90, 0x00)
            }
            return (Data([0x50, 0x20, 0x90, 0x00]), 0x90, 0x00)
        }

        let outcome = try await VidaBayProtocol.executeWrite(
            transport: mock,
            info: info,
            indices: [UInt8](repeating: 1, count: 400 * 400),
            mirrorHorizontal: false,
            retryDelaysNanoseconds: [0],
            settleNanoseconds: 0,
            refreshPollIntervalNanoseconds: 0,
            maxPolls: 5,
            progress: { _, _ in },
            log: { _ in }
        )
        XCTAssertTrue(outcome.confirmed)
        XCTAssertEqual(outcome.packetsSent, 223)
        // LockID + Op + WriteStart + 223 packets + trailing #224 + refresh = 228 APDUs
        let sentCount = await mock.commands().count
        XCTAssertEqual(sentCount, 228)
    }

    func testFMSCProtocolEZSignMockWrite() async throws {
        let uid = Data([0x1D, 0x02, 0x03, 0x04, 0x05, 0x06, 0x07])
        let frame = buildFMSCFrame(uid: uid, width: 400, height: 300, colorByte: 0x31, compression: 0x01)
        guard let config = BoardCheck.parseFMSC(frame, uid: uid),
              let profile = RFIDFrameProfile.catalog.first(where: { $0.id == "ezsign-420-bwry" }) else {
            XCTFail("Missing FMSC config or EZ Sign 4.2 profile")
            return
        }

        let mock = MockISO7816Transport { _ in
            (Data(), 0x90, 0x00)
        }
        let outcome = try await FMSCProtocol.executeWrite(
            transport: mock,
            config: config,
            profile: profile,
            indices: [UInt8](repeating: 1, count: 400 * 300),
            progress: { _, _ in },
            log: { _ in }
        )
        XCTAssertTrue(outcome.confirmed)
        let cmds = await mock.commands()
        XCTAssertEqual(cmds.first, FMSCProtocol.selectNDEFAPDU)
        XCTAssertEqual(cmds.dropFirst().first, FMSCProtocol.pinAuthAPDU())
        XCTAssertEqual(cmds.last, FMSCProtocol.blockingRefreshAPDU(version: 2))
    }

    func testWaveshareDetectionPackingAndMockWrites() async throws {
        XCTAssertTrue(WaveshareProtocol.isClassicUID(Data("WSDZ10m".utf8)))
        XCTAssertFalse(WaveshareProtocol.isClassicUID(Data([0x1D, 0, 0, 0, 0, 0, 0])))
        XCTAssertTrue(WaveshareProtocol.isRev22HistoricalBytes(Data([0x59, 0x5A, 0x52, 0x43, 0x4F, 0x53, 0x03, 0x00])))

        let indices270 = [UInt8](repeating: 1, count: 176 * 264)
        XCTAssertEqual(WaveshareProtocol.packClassic1bpp(indices: indices270, width: 176, height: 264).count, 5808)
        XCTAssertEqual(WaveshareProtocol.packRev22_270(indices: indices270).count, 6512)

        guard let rev22 = RFIDFrameProfile.catalog.first(where: { $0.id == "waveshare-270-rev22" }),
              let classic = RFIDFrameProfile.catalog.first(where: { $0.id == "waveshare-270-classic" }) else {
            XCTFail("Missing Waveshare profiles")
            return
        }

        let isoMock = MockISO7816Transport { cmd in
            let b = [UInt8](cmd)
            if b.count >= 2 && b[0] == 0x74 && b[1] == 0x9B {
                return (Data([0x00]), 0x90, 0x00) // idle for Rev2.2 B/W
            }
            return (Data(), 0x90, 0x00)
        }
        let revOutcome = try await WaveshareProtocol.executeRev22Write(
            transport: isoMock,
            profile: rev22,
            indices: indices270,
            pauseNanoseconds: 0,
            refreshSettleNanoseconds: 0,
            pollIntervalNanoseconds: 0,
            maxPolls: 5,
            progress: { _, _ in },
            log: { _ in }
        )
        XCTAssertTrue(revOutcome.confirmed)
        XCTAssertEqual(revOutcome.packetsSent, 27)

        let miFareMock = MockMiFareTransport { cmd in
            let b = [UInt8](cmd)
            if b.count == 2 && b[0] == 0xCD && b[1] == 0x0A {
                return Data([0xFF, 0x00]) // idle
            }
            return Data([0x00, 0x00])
        }
        let classicOutcome = try await WaveshareProtocol.executeClassicWrite(
            transport: miFareMock,
            profile: classic,
            indices: indices270,
            pauseNanoseconds: 0,
            pollIntervalNanoseconds: 0,
            maxPolls: 5,
            progress: { _, _ in },
            log: { _ in }
        )
        XCTAssertTrue(classicOutcome.confirmed)
        XCTAssertEqual(classicOutcome.packetsSent, 48)
    }
}
