import UIKit
import ImageIO

enum Ink {
    static func read(_ url: URL, limit: Int) -> UIImage? {
        let settings: [CFString:Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways:true,
            kCGImageSourceCreateThumbnailWithTransform:true,
            kCGImageSourceThumbnailMaxPixelSize:limit
        ]
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let cg = CGImageSourceCreateThumbnailAtIndex(source, 0, settings as CFDictionary) else { return nil }
        return UIImage(cgImage:cg)
    }

    // Preserve the Photos crop. Artistic simulation only, not a device frame buffer.
    static func render(_ image: UIImage, mono: Bool) -> UIImage? {
        let scale = 240 / max(image.size.width,image.size.height)
        let w = max(1, Int((image.size.width * scale).rounded()))
        let h = max(1, Int((image.size.height * scale).rounded()))
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let size = CGSize(width:w,height:h)
        let small = UIGraphicsImageRenderer(size:size, format:format).image { _ in
            UIColor.white.setFill()
            UIRectFill(CGRect(origin:.zero,size:size))
            image.draw(in:CGRect(origin:.zero,size:size))
        }
        guard let cg = small.cgImage, let ctx = CGContext(data:nil,width:w,height:h,bitsPerComponent:8,bytesPerRow:w*4,space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue), let data = ctx.data else {return nil}
        ctx.draw(cg,in:CGRect(origin:.zero,size:size))
        let pixels = data.assumingMemoryBound(to:UInt8.self)
        let colors = [[30,32,30],[248,244,226],[199,46,31],[250,198,48]].prefix(mono ? 2 : 4)
        var error = [Int](repeating:0,count:w*h*4)
        for y in 0..<h {
            for x in 0..<w {
                let i = (y*w+x)*4
                let rgb = (0..<3).map { Int(pixels[i+$0]) + error[i+$0]/16 }
                var best = [0,0,0], distance = Int.max
                for candidate in colors {
                    var sum = 0
                    for k in 0..<3 {
                        let delta = rgb[k]-candidate[k]
                        sum += delta*delta*[30,55,15][k]
                    }
                    if sum < distance { best = candidate; distance = sum }
                }
                for k in 0..<3 {
                    let j = i+k, e = rgb[k]-best[k]
                    pixels[j] = UInt8(best[k])
                    if x+1<w { error[j+4] += 7*e }
                    if y+1<h {
                        let below = j+w*4
                        if x>0 {error[below-4] += 3*e}
                        error[below] += 5*e
                        if x+1<w {error[below+4] += e}
                    }
                }
            }
        }
        guard let result = ctx.makeImage() else {return nil}
        return UIImage(cgImage:result)
    }
}
