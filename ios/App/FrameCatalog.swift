import Foundation

enum FrameProtocolFamily: String, Sendable {
    case vidabayAPDU
    case fmsc
    case waveshareRev22
    case waveshareClassic
    case unknown

    var displayName: String {
        switch self {
        case .vidabayAPDU: return "VidaBay Snap (00 4A)"
        case .fmsc: return "FMSC / Good Display / EZ Sign (00 D1)"
        case .waveshareRev22: return "Waveshare ISO-DEP (CLA 74)"
        case .waveshareClassic: return "Waveshare Classic (MIFARE CD)"
        case .unknown: return "Unknown / Diagnostic only"
        }
    }
}

struct RFIDFrameProfile: Identifiable, Equatable, Hashable, Sendable {
    let id: String
    let brand: String
    let name: String
    let width: Int
    let height: Int
    let palette: EinkPalette
    let family: FrameProtocolFamily
    let requiresPIN: Bool
    let useCompression: Bool
    let refreshVersion: Int
    let wavesharePanelByte: UInt8?
    let rotate90: Bool
    let flipHorizontal: Bool
    let flipVertical: Bool
    let supportsDirectWrite: Bool

    var displayTitle: String {
        "\(brand) \(name)"
    }

    var resolutionLabel: String {
        "\(width)×\(height)"
    }

    var summaryLabel: String {
        "\(width)×\(height) • \(palette.shortName) • \(family.displayName)"
    }

    static let catalog: [RFIDFrameProfile] = [
        RFIDFrameProfile(
            id: "vidabay-400",
            brand: "VidaBay",
            name: "Snap 400",
            width: 400,
            height: 400,
            palette: .bwry,
            family: .vidabayAPDU,
            requiresPIN: false,
            useCompression: false,
            refreshVersion: 2,
            wavesharePanelByte: nil,
            rotate90: false,
            flipHorizontal: false,
            flipVertical: false,
            supportsDirectWrite: true
        ),
        RFIDFrameProfile(
            id: "vidabay-240",
            brand: "VidaBay",
            name: "Legacy 240",
            width: 240,
            height: 240,
            palette: .bwry,
            family: .vidabayAPDU,
            requiresPIN: false,
            useCompression: false,
            refreshVersion: 2,
            wavesharePanelByte: nil,
            rotate90: false,
            flipHorizontal: true,
            flipVertical: false,
            supportsDirectWrite: true
        ),
        RFIDFrameProfile(
            id: "gooddisplay-154-bwry",
            brand: "Good Display",
            name: "1.54\" / Hipoink",
            width: 200,
            height: 200,
            palette: .bwry,
            family: .fmsc,
            requiresPIN: false,
            useCompression: true,
            refreshVersion: 2,
            wavesharePanelByte: nil,
            rotate90: true,
            flipHorizontal: false,
            flipVertical: false,
            supportsDirectWrite: true
        ),
        RFIDFrameProfile(
            id: "xteink-253-bwry",
            brand: "Xteink",
            name: "Tong Card 2.53\"",
            width: 428,
            height: 428,
            palette: .bwry,
            family: .fmsc,
            requiresPIN: false,
            useCompression: true,
            refreshVersion: 2,
            wavesharePanelByte: nil,
            rotate90: true,
            flipHorizontal: true,
            flipVertical: false,
            supportsDirectWrite: true
        ),
        RFIDFrameProfile(
            id: "reink-370-bwry",
            brand: "Reink",
            name: "Case C1 3.7\"",
            width: 240,
            height: 416,
            palette: .bwry,
            family: .fmsc,
            requiresPIN: false,
            useCompression: true,
            refreshVersion: 2,
            wavesharePanelByte: nil,
            rotate90: true,
            flipHorizontal: true,
            flipVertical: true,
            supportsDirectWrite: true
        ),
        RFIDFrameProfile(
            id: "ezsign-213-bwry",
            brand: "EZ Sign",
            name: "2.13\" Display",
            width: 250,
            height: 122,
            palette: .bwry,
            family: .fmsc,
            requiresPIN: true,
            useCompression: true,
            refreshVersion: 2,
            wavesharePanelByte: nil,
            rotate90: false,
            flipHorizontal: true,
            flipVertical: false,
            supportsDirectWrite: true
        ),
        RFIDFrameProfile(
            id: "ezsign-290-bwry",
            brand: "EZ Sign",
            name: "2.9\" Display",
            width: 296,
            height: 128,
            palette: .bwry,
            family: .fmsc,
            requiresPIN: true,
            useCompression: true,
            refreshVersion: 2,
            wavesharePanelByte: nil,
            rotate90: false,
            flipHorizontal: true,
            flipVertical: false,
            supportsDirectWrite: true
        ),
        RFIDFrameProfile(
            id: "ezsign-420-bwry",
            brand: "EZ Sign",
            name: "4.2\" Display",
            width: 400,
            height: 300,
            palette: .bwry,
            family: .fmsc,
            requiresPIN: true,
            useCompression: true,
            refreshVersion: 2,
            wavesharePanelByte: nil,
            rotate90: true,
            flipHorizontal: true,
            flipVertical: false,
            supportsDirectWrite: true
        ),
        RFIDFrameProfile(
            id: "gooddisplay-360-s6",
            brand: "Good Display",
            name: "3.6\" Spectra 6",
            width: 400,
            height: 600,
            palette: .spectra6,
            family: .fmsc,
            requiresPIN: false,
            useCompression: true,
            refreshVersion: 2,
            wavesharePanelByte: nil,
            rotate90: false,
            flipHorizontal: false,
            flipVertical: false,
            // Write gated until E0 extended multi-plane color table transfer is verified on hardware.
            supportsDirectWrite: false
        ),
        RFIDFrameProfile(
            id: "waveshare-154-bwry",
            brand: "Waveshare",
            name: "1.54\" Keychain (G)",
            width: 200,
            height: 200,
            palette: .bwry,
            family: .waveshareRev22,
            requiresPIN: false,
            useCompression: false,
            refreshVersion: 2,
            wavesharePanelByte: nil,
            rotate90: true,
            flipHorizontal: true,
            flipVertical: false,
            supportsDirectWrite: true
        ),
        RFIDFrameProfile(
            id: "waveshare-270-rev22",
            brand: "Waveshare",
            name: "2.7\" Rev2.2",
            width: 176,
            height: 264,
            palette: .bw,
            family: .waveshareRev22,
            requiresPIN: false,
            useCompression: false,
            refreshVersion: 1,
            wavesharePanelByte: nil,
            rotate90: false,
            flipHorizontal: false,
            flipVertical: false,
            supportsDirectWrite: true
        ),
        RFIDFrameProfile(
            id: "waveshare-270-classic",
            brand: "Waveshare",
            name: "2.7\" Classic",
            width: 176,
            height: 264,
            palette: .bw,
            family: .waveshareClassic,
            requiresPIN: false,
            useCompression: false,
            refreshVersion: 1,
            wavesharePanelByte: 0x10,
            rotate90: false,
            flipHorizontal: false,
            flipVertical: false,
            supportsDirectWrite: true
        ),
        RFIDFrameProfile(
            id: "waveshare-420-classic",
            brand: "Waveshare",
            name: "4.2\" Classic",
            width: 400,
            height: 300,
            palette: .bw,
            family: .waveshareClassic,
            requiresPIN: false,
            useCompression: false,
            refreshVersion: 1,
            wavesharePanelByte: 0x04,
            rotate90: false,
            flipHorizontal: false,
            flipVertical: false,
            supportsDirectWrite: true
        )
    ]

    static func custom(width: Int, height: Int, palette: EinkPalette) -> RFIDFrameProfile {
        RFIDFrameProfile(
            id: "custom-\(width)x\(height)-\(palette.rawValue)",
            brand: "Custom",
            name: "Proof \(width)×\(height)",
            width: max(32, min(1200, width)),
            height: max(32, min(1200, height)),
            palette: palette,
            family: .unknown,
            requiresPIN: false,
            useCompression: false,
            refreshVersion: 1,
            wavesharePanelByte: nil,
            rotate90: false,
            flipHorizontal: false,
            flipVertical: false,
            supportsDirectWrite: false
        )
    }

    static func matching(width: Int, height: Int, palette: EinkPalette, family: FrameProtocolFamily) -> RFIDFrameProfile? {
        catalog.first { profile in
            guard profile.family == family, profile.palette == palette else { return false }
            let direct = profile.width == width && profile.height == height
            let swapped = profile.width == height && profile.height == width
            return direct || swapped
        }
    }
}
