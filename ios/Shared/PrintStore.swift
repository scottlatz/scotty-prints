import UIKit
import ImageIO

enum PrintStore {
    static let group = "group.xyz.latz.LittlePrint"
    static func directory() throws -> URL {
        guard let root = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier:group) else {
            throw CocoaError(.fileNoSuchFile)
        }
        var folder = root.appendingPathComponent("Drafts", isDirectory:true)
        try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
        var settings = URLResourceValues()
        settings.isExcludedFromBackup = true
        try folder.setResourceValues(settings)
        return folder
    }
    static func save(_ image: UIImage) throws {
        let name = String(Int(Date().timeIntervalSince1970*1000)) + "-" + UUID().uuidString + ".png"
        guard let data = image.pngData() else { throw CocoaError(.fileWriteUnknown) }
        try data.write(to:try directory().appendingPathComponent(name),options:[.atomic,.completeFileProtection])
    }
    static func all() throws -> [URL] {
        try FileManager.default.contentsOfDirectory(at:directory(),includingPropertiesForKeys:nil)
            .filter { $0.pathExtension == "png" }.sorted { $0.lastPathComponent > $1.lastPathComponent }
    }
    static func decode(_ data: Data) -> UIImage? {
        let options:[CFString:Any] = [kCGImageSourceCreateThumbnailFromImageAlways:true,
                                      kCGImageSourceCreateThumbnailWithTransform:true,
                                      kCGImageSourceThumbnailMaxPixelSize:2048]
        guard let src = CGImageSourceCreateWithData(data as CFData,nil),
              let image = CGImageSourceCreateThumbnailAtIndex(src,0,options as CFDictionary) else {return nil}
        return UIImage(cgImage:image)
    }
    static func square(_ image:UIImage, fit:Bool, shift:CGSize) -> UIImage {
        let side: CGFloat = 1080
        let w = image.size.width, h = image.size.height
        let scale = side / (fit ? max(w,h) : min(w,h))
        let format = UIGraphicsImageRendererFormat()
        format.opaque = true
        format.scale = 1
        let bounds = CGRect(x:0,y:0,width:side,height:side)
        return UIGraphicsImageRenderer(size:bounds.size,format:format).image { _ in
            UIColor(white:0.96,alpha:1).setFill()
            UIRectFill(bounds)
            func position(_ length:CGFloat,_ offset:CGFloat)->CGFloat {
                let margin = (side-length*scale)/2
                let limit = max(0,-margin)
                return margin + min(limit,max(-limit,offset*side))
            }
            image.draw(in:CGRect(x:position(w,shift.width),y:position(h,shift.height),width:w*scale,height:h*scale))
        }
    }
}
