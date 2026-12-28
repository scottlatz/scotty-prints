import UIKit
import ImageIO

enum EinkPalette: String, CaseIterable, Identifiable, Sendable {
    case bw
    case bwr
    case bwry
    case spectra6

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .bw: return "Mono (B&W)"
        case .bwr: return "3-Color (BWR)"
        case .bwry: return "4-Color (BWRY)"
        case .spectra6: return "6-Color (Spectra 6)"
        }
    }

    var shortName: String {
        switch self {
        case .bw: return "B&W"
        case .bwr: return "BWR"
        case .bwry: return "BWRY"
        case .spectra6: return "Spectra 6"
        }
    }

    /// RGB triplets ordered to match standard e-ink hardware index conventions:
    /// BWRY = [0: Black, 1: White, 2: Yellow, 3: Red] (VidaBay 00/01/10/11 & FMSC/Waveshare).
    var previewRGB: [[Double]] {
        switch self {
        case .bw:
            return [
                [30, 32, 30],     // 0: Black
                [248, 244, 226]   // 1: Warm white
            ]
        case .bwr:
            return [
                [30, 32, 30],     // 0: Black
                [248, 244, 226],  // 1: Warm white
                [199, 46, 31]     // 2: Oxide red
            ]
        case .bwry:
            return [
                [30, 32, 30],     // 0: Black
                [248, 244, 226],  // 1: Warm white
                [250, 198, 48],   // 2: Mustard yellow
                [199, 46, 31]     // 3: Oxide red
            ]
        case .spectra6:
            return [
                [25, 25, 25],     // 0: Black
                [244, 242, 236],  // 1: White
                [242, 202, 42],   // 2: Yellow
                [196, 42, 30],    // 3: Red
                [36, 78, 168],    // 4: Blue
                [46, 128, 68]     // 5: Green
            ]
        }
    }
}

enum Ink {
    static func read(_ url: URL, limit: Int) -> UIImage? {
        let settings: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: limit
        ]
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let cg = CGImageSourceCreateThumbnailAtIndex(source, 0, settings as CFDictionary) else {
            return nil
        }
        return UIImage(cgImage: cg)
    }

    /// Clamped serpentine Floyd-Steinberg dithering to exact panel dimensions and palette.
    /// Returns both the RGB preview image and row-major palette index buffer (`0..<palette.previewRGB.count`).
    static func dither(
        _ image: UIImage,
        width: Int,
        height: Int,
        palette: EinkPalette,
        fit: Bool = false
    ) -> (preview: UIImage, indices: [UInt8])? {
        let w = max(1, width)
        let h = max(1, height)
        let srcW = max(1, image.size.width)
        let srcH = max(1, image.size.height)

        let scale = fit
            ? min(CGFloat(w) / srcW, CGFloat(h) / srcH)
            : max(CGFloat(w) / srcW, CGFloat(h) / srcH)
        let drawW = srcW * scale
        let drawH = srcH * scale
        let drawRect = CGRect(
            x: (CGFloat(w) - drawW) / 2.0,
            y: (CGFloat(h) - drawH) / 2.0,
            width: drawW,
            height: drawH
        )

        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let size = CGSize(width: w, height: h)
        let prepared = UIGraphicsImageRenderer(size: size, format: format).image { _ in
            UIColor(red: 248.0 / 255.0, green: 244.0 / 255.0, blue: 226.0 / 255.0, alpha: 1).setFill()
            UIRectFill(CGRect(origin: .zero, size: size))
            image.draw(in: drawRect)
        }

        guard let cg = prepared.cgImage,
              let ctx = CGContext(
                  data: nil,
                  width: w,
                  height: h,
                  bitsPerComponent: 8,
                  bytesPerRow: w * 4,
                  space: CGColorSpaceCreateDeviceRGB(),
                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue
              ),
              let data = ctx.data else {
            return nil
        }

        ctx.draw(cg, in: CGRect(origin: .zero, size: size))
        let pixels = data.assumingMemoryBound(to: UInt8.self)
        let colors = palette.previewRGB

        var work = [Double](repeating: 0, count: w * h * 3)
        var indices = [UInt8](repeating: 0, count: w * h)

        for i in 0..<(w * h) {
            work[i * 3] = Double(pixels[i * 4])
            work[i * 3 + 1] = Double(pixels[i * 4 + 1])
            work[i * 3 + 2] = Double(pixels[i * 4 + 2])
        }

        @inline(__always)
        func clamp(_ v: Double) -> Double {
            min(255.0, max(0.0, v))
        }

        let damping = 0.85
        for y in 0..<h {
            let leftToRight = (y & 1) == 0
            let step = leftToRight ? 1 : -1
            let xStart = leftToRight ? 0 : w - 1
            let xEnd = leftToRight ? w : -1

            var x = xStart
            while x != xEnd {
                let linear = y * w + x
                let wi = linear * 3
                let pi = linear * 4
                let r = clamp(work[wi])
                let g = clamp(work[wi + 1])
                let b = clamp(work[wi + 2])

                var bestIndex = 0
                var best = colors[0]
                var bestDistance = Double.greatestFiniteMagnitude
                for pIndex in 0..<colors.count {
                    let candidate = colors[pIndex]
                    let dr = r - candidate[0]
                    let dg = g - candidate[1]
                    let db = b - candidate[2]
                    let distance = dr * dr * 0.299 + dg * dg * 0.587 + db * db * 0.114
                    if distance < bestDistance {
                        bestIndex = pIndex
                        best = candidate
                        bestDistance = distance
                    }
                }

                indices[linear] = UInt8(bestIndex)
                pixels[pi] = UInt8(best[0])
                pixels[pi + 1] = UInt8(best[1])
                pixels[pi + 2] = UInt8(best[2])
                pixels[pi + 3] = 255

                let er = ((r - best[0]) * damping) / 16.0
                let eg = ((g - best[1]) * damping) / 16.0
                let eb = ((b - best[2]) * damping) / 16.0

                @inline(__always)
                func distribute(_ nx: Int, _ ny: Int, _ weight: Double) {
                    guard nx >= 0, nx < w, ny < h else { return }
                    let ni = (ny * w + nx) * 3
                    work[ni] = clamp(work[ni] + er * weight)
                    work[ni + 1] = clamp(work[ni + 1] + eg * weight)
                    work[ni + 2] = clamp(work[ni + 2] + eb * weight)
                }

                distribute(x + step, y, 7.0)
                distribute(x - step, y + 1, 3.0)
                distribute(x, y + 1, 5.0)
                distribute(x + step, y + 1, 1.0)
                x += step
            }
        }

        guard let result = ctx.makeImage() else { return nil }
        return (UIImage(cgImage: result), indices)
    }

    // Preserve the Photos crop. Clamped serpentine Floyd-Steinberg simulation only, not a device frame buffer.
    static func render(_ image: UIImage, mono: Bool) -> UIImage? {
        let maxSide = max(image.size.width, image.size.height)
        guard maxSide > 0 else { return nil }
        let scale = 240 / maxSide
        let w = max(1, Int((image.size.width * scale).rounded()))
        let h = max(1, Int((image.size.height * scale).rounded()))
        return dither(image, width: w, height: h, palette: mono ? .bw : .bwry, fit: true)?.preview
    }
}
