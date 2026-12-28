import XCTest
import UIKit
@testable import LittlePrint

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

    func testBoardCheckReportsAndRedaction() {
        let uid = Data([0x1D, 0x02, 0x03, 0x04, 0x05, 0x06, 0x07])
        let uidHex = uid.map { String(format: "%02X", Int($0)) }.joined()

        var frame = Data()
        for (tag, bytes) in [
            (0xC1, uid),
            (0xC0, Data(count: 4)),
            (0xA0, Data(count: 7)),
            (0xA1, Data(count: 7)),
            (0xD1, Data(count: 7)),
            (0xB1, Data([1]))
        ] {
            frame.append(UInt8(tag))
            frame.append(UInt8(bytes.count))
            frame.append(bytes)
        }

        XCTAssertTrue(BoardCheck.report(frame, uid: uid, sw1: 0x90, sw2: 0).contains("layout and tag ID match"))
        XCTAssertFalse(BoardCheck.report(frame, uid: Data([0x1D, 1, 1, 1, 1, 1, 1]), sw1: 0x90, sw2: 0).contains("layout and tag ID match"))
        XCTAssertFalse(BoardCheck.report(frame, uid: uid, sw1: 0x6A, sw2: 0).contains("layout and tag ID match"))
        XCTAssertFalse(BoardCheck.report(frame + frame, uid: uid, sw1: 0x90, sw2: 0).contains("layout and tag ID match"))
        for i in 0..<frame.count {
            XCTAssertFalse(BoardCheck.report(Data(frame.prefix(i)), uid: uid, sw1: 0x90, sw2: 0).contains("layout and tag ID match"))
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

    func testInkClampedSerpentineDithering() {
        let palette4: Set<String> = ["30,32,30", "248,244,226", "199,46,31", "250,198,48"]
        let palette2: Set<String> = ["30,32,30", "248,244,226"]
        let colors: [UIColor] = [
            UIColor(red: 0, green: 0.5, blue: 0.5, alpha: 1), // teal
            .blue,
            .white,
            .black
        ]

        for mono in [false, true] {
            let allowed = mono ? palette2 : palette4
            for color in colors {
                let source = solidImage(width: 120, height: 90, color: color)
                guard let rendered = Ink.render(source, mono: mono),
                      let info = rgbaBytes(of: rendered) else {
                    XCTFail("Ink.render returned nil for mono=\(mono)")
                    continue
                }
                XCTAssertLessThanOrEqual(info.width, 240)
                XCTAssertLessThanOrEqual(info.height, 240)
                XCTAssertEqual(info.width, 240)
                XCTAssertEqual(info.height, 180)
                for i in stride(from: 0, to: info.bytes.count, by: 4) {
                    let key = "\(info.bytes[i]),\(info.bytes[i + 1]),\(info.bytes[i + 2])"
                    XCTAssertTrue(allowed.contains(key), "Unexpected pixel \(key) for mono=\(mono)")
                    XCTAssertEqual(info.bytes[i + 3], 255)
                }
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
            if frame == .mat {
                XCTAssertEqual(innerCG.width, 960)
            } else {
                XCTAssertEqual(innerCG.width, 1080)
            }
        }
    }
}
