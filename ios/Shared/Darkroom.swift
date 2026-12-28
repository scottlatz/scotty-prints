import UIKit
import CoreImage
import CoreImage.CIFilterBuiltins

enum DarkroomProcess: String, CaseIterable, Identifiable {
    case natural
    case silver
    case warmtone
    case portra
    case cinestill
    case sepia
    case cyanotype
    case eink

    var id: String { rawValue }

    var name: String {
        switch self {
        case .natural: return "Natural"
        case .silver: return "Tri-X B&W"
        case .warmtone: return "Warmtone"
        case .portra: return "Portra"
        case .cinestill: return "800T"
        case .sepia: return "Sepia"
        case .cyanotype: return "Cyanotype"
        case .eink: return "E-Ink 4C"
        }
    }

    var shortCode: String {
        switch self {
        case .natural: return "NAT"
        case .silver: return "TX4"
        case .warmtone: return "WTN"
        case .portra: return "P400"
        case .cinestill: return "800T"
        case .sepia: return "SEP"
        case .cyanotype: return "CYN"
        case .eink: return "EINK"
        }
    }

    var note: String {
        switch self {
        case .natural: return "True color"
        case .silver: return "Silver gelatin"
        case .warmtone: return "Fiber B&W"
        case .portra: return "Warm pastel"
        case .cinestill: return "Tungsten teal"
        case .sepia: return "Sulfide bath"
        case .cyanotype: return "Prussian sun"
        case .eink: return "4-color dither"
        }
    }
}

enum PrintFrame: String, CaseIterable, Identifiable {
    case instant
    case film
    case mat
    case borderless

    var id: String { rawValue }

    var name: String {
        switch self {
        case .instant: return "Instant"
        case .film: return "35mm Film"
        case .mat: return "Gallery Mat"
        case .borderless: return "Borderless"
        }
    }

    var detail: String {
        switch self {
        case .instant: return "1200×1380"
        case .film: return "Rebate edge"
        case .mat: return "Bevel plate"
        case .borderless: return "Full bleed"
        }
    }
}

struct DarkroomRecipe: Equatable {
    var process: DarkroomProcess = .natural
    var exposure: Double = 0.0      // -2.0 ... +2.0 EV
    var contrast: Double = 2.5      // 0 ... 5 Multigrade filter
    var highlights: Double = 0.0    // -100 ... +100
    var shadows: Double = 0.0       // -100 ... +100
    var warmth: Double = 0.0        // -100 ... +100
    var grain: Double = 12.0        // 0 ... 100
    var vignette: Double = 10.0     // 0 ... 100

    static let `default` = DarkroomRecipe()

    var exposureLabel: String {
        String(format: "%+.1f EV", exposure)
    }

    var contrastLabel: String {
        let formatted = contrast.truncatingRemainder(dividingBy: 1) == 0
            ? String(format: "%.0f", contrast)
            : String(format: "%.1f", contrast)
        return "G\(formatted)"
    }
}

enum DarkroomEngine {
    private static let context = CIContext(options: [.useSoftwareRenderer: false])

    static func process(_ image: UIImage, recipe: DarkroomRecipe) -> UIImage {
        guard let cgSource = image.cgImage else {
            return image
        }
        var current = CIImage(cgImage: cgSource)
        let extent = current.extent

        // 1. Exposure adjustment
        if abs(recipe.exposure) > 0.001 {
            let filter = CIFilter.exposureAdjust()
            filter.inputImage = current
            filter.ev = Float(recipe.exposure)
            if let out = filter.outputImage { current = out }
        }

        // 2. Highlights & shadows
        if abs(recipe.highlights) > 0.5 || abs(recipe.shadows) > 0.5 {
            let filter = CIFilter.highlightShadowAdjust()
            filter.inputImage = current
            // Core Image highlightAmount defaults to 1.0 (lower recovers highlights).
            // Allow gentle lift above 0 via mild contrast fallback while mapping negative values cleanly.
            let hl = max(0.0, min(1.0, 1.0 + recipe.highlights / 180.0))
            filter.highlightAmount = Float(hl)
            filter.shadowAmount = Float(recipe.shadows / 100.0)
            if let out = filter.outputImage { current = out }
        }

        // 3. White balance warmth
        if abs(recipe.warmth) > 0.5 {
            let filter = CIFilter.temperatureAndTint()
            filter.inputImage = current
            filter.neutral = CIVector(x: 6500, y: 0)
            filter.targetNeutral = CIVector(x: CGFloat(6500 - recipe.warmth * 22.0), y: 0)
            if let out = filter.outputImage { current = out }
        }

        // 4. Multigrade contrast curve around neutral G2.5
        let contrastFactor = Float(max(0.45, 1.0 + (recipe.contrast - 2.5) * 0.22))
        if abs(contrastFactor - 1.0) > 0.005 {
            let filter = CIFilter.colorControls()
            filter.inputImage = current
            filter.contrast = contrastFactor
            if let out = filter.outputImage { current = out }
        }

        // 5. Film stock / chemical bath mapping
        switch recipe.process {
        case .natural:
            break

        case .silver:
            let mono = CIFilter.colorMonochrome()
            mono.inputImage = current
            mono.color = CIColor(red: 0.99, green: 0.99, blue: 0.98)
            mono.intensity = 1.0
            if let out = mono.outputImage { current = out }

            let curve = CIFilter.toneCurve()
            curve.inputImage = current
            curve.point0 = CGPoint(x: 0.0, y: 0.025)
            curve.point1 = CGPoint(x: 0.25, y: 0.19)
            curve.point2 = CGPoint(x: 0.5, y: 0.5)
            curve.point3 = CGPoint(x: 0.75, y: 0.81)
            curve.point4 = CGPoint(x: 1.0, y: 0.975)
            if let out = curve.outputImage { current = out }

        case .warmtone:
            let mono = CIFilter.colorMonochrome()
            mono.inputImage = current
            mono.color = CIColor.white
            mono.intensity = 1.0
            if let out = mono.outputImage { current = out }

            let tone = CIFilter.falseColor()
            tone.inputImage = current
            tone.color0 = CIColor(red: 0.085, green: 0.072, blue: 0.062)
            tone.color1 = CIColor(red: 0.97, green: 0.935, blue: 0.87)
            if let out = tone.outputImage { current = out }

        case .portra:
            let controls = CIFilter.colorControls()
            controls.inputImage = current
            controls.saturation = 0.88
            controls.contrast = 0.96
            if let out = controls.outputImage { current = out }

            let matrix = CIFilter.colorMatrix()
            matrix.inputImage = current
            matrix.rVector = CIVector(x: 1.03, y: 0.01, z: 0, w: 0)
            matrix.gVector = CIVector(x: 0.01, y: 1.0, z: 0, w: 0)
            matrix.bVector = CIVector(x: 0, y: 0.01, z: 0.94, w: 0)
            matrix.biasVector = CIVector(x: 0.025, y: 0.018, z: 0.015, w: 0)
            if let out = matrix.outputImage { current = out }

        case .cinestill:
            let matrix = CIFilter.colorMatrix()
            matrix.inputImage = current
            matrix.rVector = CIVector(x: 0.98, y: 0.02, z: -0.02, w: 0)
            matrix.gVector = CIVector(x: 0, y: 0.99, z: 0.02, w: 0)
            matrix.bVector = CIVector(x: -0.03, y: 0.04, z: 1.02, w: 0)
            matrix.biasVector = CIVector(x: -0.015, y: 0.008, z: 0.03, w: 0)
            if let out = matrix.outputImage { current = out }

            let warmth = CIFilter.temperatureAndTint()
            warmth.inputImage = current
            warmth.neutral = CIVector(x: 6500, y: 0)
            warmth.targetNeutral = CIVector(x: 5900, y: 0)
            if let out = warmth.outputImage { current = out }

        case .sepia:
            let sepia = CIFilter.sepiaTone()
            sepia.inputImage = current
            sepia.intensity = 0.92
            if let out = sepia.outputImage { current = out }

            let tone = CIFilter.falseColor()
            tone.inputImage = current
            tone.color0 = CIColor(red: 0.11, green: 0.07, blue: 0.04)
            tone.color1 = CIColor(red: 0.95, green: 0.86, blue: 0.72)
            if let out = tone.outputImage { current = out }

        case .cyanotype:
            let mono = CIFilter.colorMonochrome()
            mono.inputImage = current
            mono.color = CIColor.white
            mono.intensity = 1.0
            if let out = mono.outputImage { current = out }

            let tone = CIFilter.falseColor()
            tone.inputImage = current
            tone.color0 = CIColor(red: 0.059, green: 0.173, blue: 0.298)
            tone.color1 = CIColor(red: 0.957, green: 0.941, blue: 0.894)
            if let out = tone.outputImage { current = out }

        case .eink:
            break
        }

        // 6. Enlarger lens vignette
        if recipe.vignette > 0.5 {
            let vig = CIFilter.vignette()
            vig.inputImage = current
            vig.intensity = Float(recipe.vignette / 65.0)
            vig.radius = 1.65
            if let out = vig.outputImage { current = out }
        }

        // 7. Film grain (skip for crisp e-ink dither)
        let grainAmount = recipe.process == .silver ? recipe.grain + 12 : recipe.grain
        if recipe.process != .eink && grainAmount > 0.5 {
            let noiseGen = CIFilter.randomGenerator()
            if let noise = noiseGen.outputImage?.cropped(to: extent) {
                let gray = CIFilter.colorMonochrome()
                gray.inputImage = noise
                gray.color = CIColor.gray
                gray.intensity = 1.0

                if let grayNoise = gray.outputImage {
                    let alpha = CGFloat(min(0.45, grainAmount / 240.0))
                    let alphaMatrix = CIFilter.colorMatrix()
                    alphaMatrix.inputImage = grayNoise
                    alphaMatrix.aVector = CIVector(x: 0, y: 0, z: 0, w: alpha)
                    if let scaledNoise = alphaMatrix.outputImage {
                        let blend = CIFilter.softLightBlendMode()
                        blend.inputImage = scaledNoise
                        blend.backgroundImage = current
                        if let out = blend.outputImage { current = out }
                    }
                }
            }
        }

        let cropped = current.cropped(to: extent)
        guard let outputCG = context.createCGImage(cropped, from: extent) else {
            return image
        }
        let processedUI = UIImage(cgImage: outputCG)

        if recipe.process == .eink {
            return Ink.render(processedUI, mono: false) ?? processedUI
        }
        return processedUI
    }

    static func renderFramed(
        _ square: UIImage,
        frame: PrintFrame,
        caption: String,
        processName: String,
        exposureLabel: String
    ) -> UIImage {
        let trimmed = caption.trimmingCharacters(in: .whitespacesAndNewlines)
        let format = UIGraphicsImageRendererFormat()
        format.opaque = true
        format.scale = 1

        switch frame {
        case .borderless:
            let size = CGSize(width: 1080, height: 1080)
            return UIGraphicsImageRenderer(size: size, format: format).image { context in
                if processName == DarkroomProcess.eink.name {
                    context.cgContext.interpolationQuality = .none
                }
                square.draw(in: CGRect(origin: .zero, size: size))
            }

        case .film:
            let size = CGSize(width: 1200, height: 1380)
            return UIGraphicsImageRenderer(size: size, format: format).image { context in
                let cg = context.cgContext
                UIColor(red: 0.085, green: 0.078, blue: 0.072, alpha: 1).setFill()
                UIRectFill(CGRect(origin: .zero, size: size))

                let amber = UIColor(red: 0.81, green: 0.61, blue: 0.30, alpha: 1)
                let holeColor = UIColor(red: 0.96, green: 0.93, blue: 0.88, alpha: 0.85)
                let edgeFont = UIFont.monospacedSystemFont(ofSize: 22, weight: .semibold)
                let leftAttrs: [NSAttributedString.Key: Any] = [.font: edgeFont, .foregroundColor: amber]

                func drawStrip(y: CGFloat, left: String, right: String) {
                    (left as NSString).draw(at: CGPoint(x: 60, y: y + 9), withAttributes: leftAttrs)
                    let rightNS = right as NSString
                    let rightSize = rightNS.size(withAttributes: leftAttrs)
                    rightNS.draw(at: CGPoint(x: 1140 - rightSize.width, y: y + 9), withAttributes: leftAttrs)
                    holeColor.setFill()
                    var sx: CGFloat = 248
                    while sx < 960 {
                        UIBezierPath(roundedRect: CGRect(x: sx, y: y + 2, width: 52, height: 40), cornerRadius: 8).fill()
                        sx += 92
                    }
                }
                drawStrip(y: 34, left: "SCOTTY 400", right: "24A")
                drawStrip(y: 1300, left: "SAFETY FILM", right: "▶ 25")

                UIColor(red: 0.94, green: 0.76, blue: 0.46, alpha: 0.34).setStroke()
                cg.setLineWidth(2)
                cg.stroke(CGRect(x: 59, y: 109, width: 1082, height: 1082))

                if processName == DarkroomProcess.eink.name {
                    cg.interpolationQuality = .none
                }
                square.draw(in: CGRect(x: 60, y: 110, width: 1080, height: 1080))

                if !trimmed.isEmpty {
                    let upper = trimmed.uppercased() as NSString
                    var fontSize: CGFloat = 46
                    var attrs: [NSAttributedString.Key: Any] = [:]
                    repeat {
                        attrs = [
                            .font: UIFont.monospacedSystemFont(ofSize: fontSize, weight: .semibold),
                            .foregroundColor: UIColor(red: 0.90, green: 0.78, blue: 0.54, alpha: 1)
                        ]
                        fontSize -= 1
                    } while upper.size(withAttributes: attrs).width > 1060 && fontSize > 18
                    let box = upper.size(withAttributes: attrs)
                    upper.draw(at: CGPoint(x: 600 - box.width / 2, y: 1246 - box.height / 2), withAttributes: attrs)
                }
            }

        case .mat:
            let size = CGSize(width: 1200, height: 1380)
            return UIGraphicsImageRenderer(size: size, format: format).image { context in
                let cg = context.cgContext
                UIColor(red: 0.955, green: 0.935, blue: 0.895, alpha: 1).setFill()
                UIRectFill(CGRect(origin: .zero, size: size))

                UIColor(red: 0.978, green: 0.968, blue: 0.945, alpha: 1).setFill()
                UIRectFill(CGRect(x: 108, y: 88, width: 984, height: 984))
                UIColor(red: 0.23, green: 0.18, blue: 0.13, alpha: 0.22).setStroke()
                cg.setLineWidth(2)
                cg.stroke(CGRect(x: 108, y: 88, width: 984, height: 984))
                cg.stroke(CGRect(x: 119, y: 99, width: 962, height: 962))

                if processName == DarkroomProcess.eink.name {
                    cg.interpolationQuality = .none
                }
                square.draw(in: CGRect(x: 120, y: 100, width: 960, height: 960))

                let metaText = "\(processName.uppercased()) · \(exposureLabel)" as NSString
                let metaAttrs: [NSAttributedString.Key: Any] = [
                    .font: UIFont.monospacedSystemFont(ofSize: trimmed.isEmpty ? 24 : 22, weight: .medium),
                    .foregroundColor: UIColor(red: 0.48, green: 0.45, blue: 0.42, alpha: 1)
                ]
                let metaBox = metaText.size(withAttributes: metaAttrs)

                if !trimmed.isEmpty {
                    let line = trimmed as NSString
                    var fontSize: CGFloat = 60
                    var attrs: [NSAttributedString.Key: Any] = [:]
                    repeat {
                        let baseFont = UIFont(name: "Georgia-Italic", size: fontSize) ?? UIFont.italicSystemFont(ofSize: fontSize)
                        attrs = [.font: baseFont, .foregroundColor: UIColor(red: 0.18, green: 0.16, blue: 0.14, alpha: 1)]
                        fontSize -= 1
                    } while line.size(withAttributes: attrs).width > 940 && fontSize > 20
                    let box = line.size(withAttributes: attrs)
                    line.draw(at: CGPoint(x: 600 - box.width / 2, y: 1194 - box.height / 2), withAttributes: attrs)
                    metaText.draw(at: CGPoint(x: 600 - metaBox.width / 2, y: 1266 - metaBox.height / 2), withAttributes: metaAttrs)
                } else {
                    metaText.draw(at: CGPoint(x: 600 - metaBox.width / 2, y: 1228 - metaBox.height / 2), withAttributes: metaAttrs)
                }
            }

        case .instant:
            let size = CGSize(width: 1200, height: 1380)
            return UIGraphicsImageRenderer(size: size, format: format).image { context in
                let cg = context.cgContext
                UIColor(red: 0.99, green: 0.985, blue: 0.972, alpha: 1).setFill()
                UIRectFill(CGRect(origin: .zero, size: size))
                if processName == DarkroomProcess.eink.name {
                    cg.interpolationQuality = .none
                }
                square.draw(in: CGRect(x: 60, y: 60, width: 1080, height: 1080))
                if !trimmed.isEmpty {
                    let line = trimmed as NSString
                    var fontSize: CGFloat = 84
                    var attrs: [NSAttributedString.Key: Any] = [:]
                    repeat {
                        let font = UIFont(name: "BradleyHandITCTT-Bold", size: fontSize) ?? UIFont.italicSystemFont(ofSize: fontSize)
                        attrs = [.font: font, .foregroundColor: UIColor(white: 0.16, alpha: 1)]
                        fontSize -= 1
                    } while line.size(withAttributes: attrs).width > 1060 && fontSize > 18
                    let box = line.size(withAttributes: attrs)
                    line.draw(at: CGPoint(x: 600 - box.width / 2, y: 1260 - box.height / 2), withAttributes: attrs)
                }
            }
        }
    }

    static func innerSquare(from framedImage: UIImage, frame: PrintFrame) -> UIImage? {
        guard let cg = framedImage.cgImage else { return nil }
        let w = cg.width
        let h = cg.height
        let rect: CGRect
        switch frame {
        case .mat where w >= 1200 && h >= 1380:
            rect = CGRect(x: 120, y: 100, width: 960, height: 960)
        case .film where w >= 1200 && h >= 1380:
            rect = CGRect(x: 60, y: 110, width: 1080, height: 1080)
        case .borderless:
            rect = CGRect(x: 0, y: 0, width: w, height: h)
        default:
            if w >= 1200 && h >= 1380 {
                rect = CGRect(x: 60, y: 60, width: 1080, height: 1080)
            } else {
                let side = min(w, h)
                rect = CGRect(x: (w - side) / 2, y: (h - side) / 2, width: side, height: side)
            }
        }
        return cg.cropping(to: rect).map { UIImage(cgImage: $0) }
    }
}
