import UIKit
import ImageIO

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

    // Preserve the Photos crop. Clamped serpentine Floyd-Steinberg simulation only, not a device frame buffer.
    static func render(_ image: UIImage, mono: Bool) -> UIImage? {
        let maxSide = max(image.size.width, image.size.height)
        guard maxSide > 0 else { return nil }
        let scale = 240 / maxSide
        let w = max(1, Int((image.size.width * scale).rounded()))
        let h = max(1, Int((image.size.height * scale).rounded()))
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let size = CGSize(width: w, height: h)
        let small = UIGraphicsImageRenderer(size: size, format: format).image { _ in
            UIColor.white.setFill()
            UIRectFill(CGRect(origin: .zero, size: size))
            image.draw(in: CGRect(origin: .zero, size: size))
        }
        guard let cg = small.cgImage,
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
        let palette: [[Double]] = mono
            ? [[30, 32, 30], [248, 244, 226]]
            : [[30, 32, 30], [248, 244, 226], [199, 46, 31], [250, 198, 48]]

        var work = [Double](repeating: 0, count: w * h * 3)
        for i in 0..<(w * h) {
            work[i * 3] = Double(pixels[i * 4])
            work[i * 3 + 1] = Double(pixels[i * 4 + 1])
            work[i * 3 + 2] = Double(pixels[i * 4 + 2])
        }

        func clamp(_ v: Double) -> Double {
            min(255.0, max(0.0, v))
        }

        let damping = 0.85
        for y in 0..<h {
            let leftToRight = (y & 1) == 0
            let step = leftToRight ? 1 : -1
            let xRange = leftToRight ? Array(0..<w) : Array((0..<w).reversed())

            for x in xRange {
                let wi = (y * w + x) * 3
                let pi = (y * w + x) * 4
                let r = clamp(work[wi])
                let g = clamp(work[wi + 1])
                let b = clamp(work[wi + 2])

                var best = palette[0]
                var bestDistance = Double.greatestFiniteMagnitude
                for candidate in palette {
                    let dr = r - candidate[0]
                    let dg = g - candidate[1]
                    let db = b - candidate[2]
                    let distance = dr * dr * 0.3 + dg * dg * 0.55 + db * db * 0.15
                    if distance < bestDistance {
                        best = candidate
                        bestDistance = distance
                    }
                }

                pixels[pi] = UInt8(best[0])
                pixels[pi + 1] = UInt8(best[1])
                pixels[pi + 2] = UInt8(best[2])
                pixels[pi + 3] = 255

                let er = ((r - best[0]) * damping) / 16.0
                let eg = ((g - best[1]) * damping) / 16.0
                let eb = ((b - best[2]) * damping) / 16.0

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
            }
        }
        guard let result = ctx.makeImage() else { return nil }
        return UIImage(cgImage: result)
    }
}
