import UIKit
import ImageIO

enum PrintStore {
    static let group = "group.xyz.latz.LittlePrint"

    static func directory() throws -> URL {
        guard let root = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group) else {
            throw CocoaError(.fileNoSuchFile)
        }
        var folder = root.appendingPathComponent("Drafts", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        var settings = URLResourceValues()
        settings.isExcludedFromBackup = true
        try folder.setResourceValues(settings)
        return folder
    }

    @discardableResult
    static func save(_ image: UIImage) throws -> URL {
        let name = String(Int(Date().timeIntervalSince1970 * 1000)) + "-" + UUID().uuidString + ".png"
        guard let data = image.pngData() else { throw CocoaError(.fileWriteUnknown) }
        let destination = try directory().appendingPathComponent(name)
        try data.write(to: destination, options: [.atomic, .completeFileProtection])
        return destination
    }

    static func all() throws -> [URL] {
        try FileManager.default.contentsOfDirectory(at: directory(), includingPropertiesForKeys: nil)
            .filter { $0.pathExtension == "png" }
            .sorted { $0.lastPathComponent > $1.lastPathComponent }
    }

    static func thumbnail(at url: URL, limit: Int = 480) -> UIImage? {
        Ink.read(url, limit: limit)
    }

    static func decode(_ data: Data) -> UIImage? {
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 2048
        ]
        guard let src = CGImageSourceCreateWithData(data as CFData, nil),
              let image = CGImageSourceCreateThumbnailAtIndex(src, 0, options as CFDictionary) else {
            return nil
        }
        return UIImage(cgImage: image)
    }

    static func square(_ image: UIImage, fit: Bool, shift: CGSize) -> UIImage {
        square(image, fit: fit, shift: shift, zoom: 1.0, quarterTurns: 0)
    }

    static func square(_ image: UIImage, fit: Bool, shift: CGSize, zoom: CGFloat, quarterTurns: Int) -> UIImage {
        let side: CGFloat = 1080
        let normalizedTurns = ((quarterTurns % 4) + 4) % 4
        let swapped = normalizedTurns == 1 || normalizedTurns == 3
        let w = image.size.width
        let h = image.size.height
        let effW = swapped ? h : w
        let effH = swapped ? w : h
        let baseScale = side / max(1, fit ? max(effW, effH) : min(effW, effH))
        let scale = baseScale * max(1.0, min(3.0, zoom))

        let drawW = effW * scale
        let drawH = effH * scale
        let limitX = max(0, (drawW - side) / (2 * side))
        let limitY = max(0, (drawH - side) / (2 * side))
        let clampedX = min(limitX, max(-limitX, shift.width))
        let clampedY = min(limitY, max(-limitY, shift.height))

        let format = UIGraphicsImageRendererFormat()
        format.opaque = true
        format.scale = 1
        let bounds = CGRect(x: 0, y: 0, width: side, height: side)
        return UIGraphicsImageRenderer(size: bounds.size, format: format).image { context in
            UIColor(red: 0.055, green: 0.052, blue: 0.048, alpha: 1).setFill()
            UIRectFill(bounds)
            let cg = context.cgContext
            cg.saveGState()
            cg.translateBy(x: side / 2 + clampedX * side, y: side / 2 + clampedY * side)
            cg.rotate(by: CGFloat(normalizedTurns) * .pi / 2)
            image.draw(in: CGRect(x: -w * scale / 2, y: -h * scale / 2, width: w * scale, height: h * scale))
            cg.restoreGState()
        }
    }
}
