import Foundation

struct FMSCConfig: Equatable, Sendable {
    let manufacturerCode: UInt8
    let manufacturerName: String
    let paletteRaw: String
    let width: Int
    let height: Int
    let horizontalScan: Bool
    let colorCount: Int
    let imageCapacity: UInt8
    let userDataKB: UInt8?
    let hasBattery: Bool?
    let compressionSupported: Bool
    let cosVersion: UInt8
    let hasExtendedColorTable: Bool
    let uidMatches: Bool
    let tagSchema: String
    let rawA0: Data
    let rawA1: Data

    var paletteLabel: String {
        if hasExtendedColorTable || paletteRaw == "spectra6" { return "Spectra 6" }
        switch paletteRaw {
        case "bwry": return "BWRY"
        case "bwr": return "BWR"
        default: return "B&W"
        }
    }
}

enum BoardCheck {
    // FMSC board-information request used by solar2ain/ink-nfc-fmsc-by-pn532 & DITHR.
    // The manufacturer byte is only a filter. It cannot establish compatibility.
    static let request = Data([0x00, 0xD1, 0x00, 0x00, 0x00])

    private static let manufacturerNames: [UInt8: String] = [
        0x00: "JIAXIAN",
        0x10: "YUANTAI",
        0x20: "AOYI",
        0x30: "WEIFENG",
        0x40: "PDI",
        0x60: "JDF",
        0x70: "DKE",
        0x80: "WEIXINNUO",
        0xF0: "OTHER"
    ]

    static func eligible(_ uid: Data) -> Bool {
        uid.count == 7 && uid.first == 0x1D
    }

    /// Parses an FMSC `00 D1` TLV payload into structured geometry and capability fields.
    /// Never exposes the unique tag identifier value.
    static func parseFMSC(_ data: Data, uid: Data?) -> FMSCConfig? {
        guard data.count <= 256 else { return nil }
        var remaining = data[...]
        var fields = [UInt8: Data]()
        var order = [(UInt8, Int)]()

        while !remaining.isEmpty {
            guard remaining.count >= 2 else { return nil }
            let key = remaining.removeFirst()
            let count = Int(remaining.removeFirst())
            guard fields[key] == nil, remaining.count >= count else { return nil }
            fields[key] = Data(remaining.prefix(count))
            order.append((key, count))
            remaining = remaining.dropFirst(count)
        }

        guard let a0 = fields[0xA0], a0.count == 7,
              let a1 = fields[0xA1], a1.count == 7,
              let d1 = fields[0xD1], d1.count == 7,
              let b1 = fields[0xB1], b1.count == 1,
              fields[0xC0]?.count == 4,
              let c1 = fields[0xC1] else {
            return nil
        }

        let mfgByte = a0[a0.startIndex]
        let mfgName = manufacturerNames[mfgByte] ?? String(format: "OTHER(%02X)", Int(mfgByte))
        let colorByte = a0[a0.startIndex + 2]
        let hasE0 = fields[0xE0] != nil
        let paletteRaw: String
        if hasE0 || (colorByte >> 4) == 0x06 {
            paletteRaw = "spectra6"
        } else if colorByte == 0x31 {
            paletteRaw = "bwry"
        } else if colorByte == 0x30 {
            paletteRaw = "bwr"
        } else {
            paletteRaw = "bw"
        }

        let height = (Int(a0[a0.startIndex + 3]) << 8) | Int(a0[a0.startIndex + 4])
        let width = (Int(a0[a0.startIndex + 5]) << 8) | Int(a0[a0.startIndex + 6])
        let scanHorizontal = a1[a1.startIndex] == 0x01
        let colorCount = Int(a1[a1.startIndex + 1] & 0x0F)
        let compression = d1[d1.startIndex] != 0
        let cosVersion = d1[d1.startIndex + 1]
        let schema = order.map { String(format: "%02X(%d)", Int($0.0), $0.1) }.joined(separator: " ")

        return FMSCConfig(
            manufacturerCode: mfgByte,
            manufacturerName: mfgName,
            paletteRaw: paletteRaw,
            width: width,
            height: height,
            horizontalScan: scanHorizontal,
            colorCount: colorCount,
            imageCapacity: b1[b1.startIndex],
            userDataKB: fields[0xB2]?.first,
            hasBattery: fields[0xB3].map { ($0.first ?? 0) != 0 },
            compressionSupported: compression,
            cosVersion: cosVersion,
            hasExtendedColorTable: hasE0,
            uidMatches: uid != nil ? (c1 == uid) : false,
            tagSchema: schema,
            rawA0: a0,
            rawA1: a1
        )
    }

    static func report(_ data: Data, uid: Data, sw1: UInt8, sw2: UInt8) -> String {
        let summary = String(format: "D1 status %02X%02X • %d bytes", Int(sw1), Int(sw2), data.count)
        let unknown = summary + "\nNo verified FMSC configuration."
        guard eligible(uid), sw1 == 0x90, sw2 == 0, data.count <= 256 else {
            return unknown
        }

        var remaining = data[...]
        var fields = [UInt8: Data]()
        var order = [(UInt8, Int)]()
        while !remaining.isEmpty {
            guard remaining.count >= 2 else { return unknown }
            let key = remaining.removeFirst()
            let count = Int(remaining.removeFirst())
            guard fields[key] == nil, remaining.count >= count else { return unknown }
            fields[key] = Data(remaining.prefix(count))
            order.append((key, count))
            remaining = remaining.dropFirst(count)
        }

        // Redacted structural summary: tag keys and byte lengths only, never values or UIDs.
        let schema = order.map { String(format: "%02X(%d)", Int($0.0), $0.1) }.joined(separator: " ")

        guard let config = parseFMSC(data, uid: uid), config.uidMatches else {
            if !schema.isEmpty {
                return summary + "\nTLV tags: " + schema + "\nNo verified FMSC configuration."
            }
            return unknown
        }

        func hex(_ bytes: Data) -> String {
            bytes.map { String(format: "%02X", Int($0)) }.joined()
        }

        var lines = [
            summary,
            "FMSC-style layout and tag ID match.",
            "Panel \(config.width)×\(config.height) • \(config.paletteLabel) • \(config.manufacturerName)",
            "Compression \(config.compressionSupported ? "yes" : "no") • COS \(String(format: "0x%02X", Int(config.cosVersion)))",
            "A0 " + hex(config.rawA0),
            "A1 " + hex(config.rawA1),
            "Image writing remains unverified."
        ]
        if let battery = config.hasBattery {
            lines.insert("Battery \(battery ? "yes" : "none") • Capacity \(config.imageCapacity)", at: 4)
        }
        return lines.joined(separator: "\n")
    }
}
