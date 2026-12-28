import Foundation

enum BoardCheck {
    // FMSC board-information request used by solar2ain/ink-nfc-fmsc-by-pn532.
    // The manufacturer byte is only a filter. It cannot establish compatibility.
    static let request = Data([0x00, 0xD1, 0x00, 0x00, 0x00])

    static func eligible(_ uid: Data) -> Bool {
        uid.count == 7 && uid.first == 0x1D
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

        guard fields[0xC1] == uid,
              fields[0xC0]?.count == 4,
              let geometry = fields[0xA0], geometry.count == 7,
              let scan = fields[0xA1], scan.count == 7,
              fields[0xD1]?.count == 7,
              fields[0xB1]?.count == 1 else {
            if !schema.isEmpty {
                return summary + "\nTLV tags: " + schema + "\nNo verified FMSC configuration."
            }
            return unknown
        }

        func hex(_ bytes: Data) -> String {
            bytes.map { String(format: "%02X", Int($0)) }.joined()
        }
        return summary + "\nFMSC-style layout and tag ID match.\nA0 " + hex(geometry) + "\nA1 " + hex(scan) + "\nImage writing remains unverified."
    }
}
