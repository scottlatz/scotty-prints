import Foundation

extension FMSCConfig {
    var einkPalette: EinkPalette {
        EinkPalette(rawValue: paletteRaw) ?? .bw
    }
}

enum TagTransportError: Error, LocalizedError, Equatable {
    case noResponse
    case unsendable
    case linkLost(String)
    case protocolError(String)

    var errorDescription: String? {
        switch self {
        case .noResponse:
            return "Frame did not respond in time."
        case .unsendable:
            return "Core NFC rejected the command format."
        case .linkLost(let reason):
            return reason
        case .protocolError(let reason):
            return reason
        }
    }
}

protocol ISO7816Transport: Sendable {
    func sendAPDU(_ command: Data) async throws -> (data: Data, sw1: UInt8, sw2: UInt8)
}

protocol MiFareTransport: Sendable {
    func sendMiFare(_ command: Data) async throws -> Data
}

struct TransferOutcome: Equatable, Sendable {
    let confirmed: Bool
    let packetsSent: Int
    let retries: Int
    let message: String
}

// MARK: - Clean-room LZO1X-1 Compressor & Safe Decompressor (Linux Documentation/staging/lzo.rst)

enum LZO1X {
    private static func appendExtendedLength(_ value: Int, base: Int, to out: inout [UInt8]) {
        var extra = value - base
        while extra > 255 {
            out.append(0)
            extra -= 255
        }
        out.append(UInt8(extra))
    }

    /// Encodes `input` as an unambiguous LZO1X literal-only stream terminated by EOF (`11 00 00`).
    static func literalStream(_ input: Data) -> Data {
        let bytes = [UInt8](input)
        var out = [UInt8]()
        out.reserveCapacity(bytes.count + (bytes.count / 255) + 8)

        if bytes.isEmpty {
            return Data([0x11, 0x00, 0x00])
        }
        if bytes.count <= 238 {
            out.append(UInt8(17 + bytes.count))
        } else {
            out.append(0x00)
            appendExtendedLength(bytes.count, base: 18, to: &out)
        }
        out.append(contentsOf: bytes)
        out.append(contentsOf: [0x11, 0x00, 0x00])
        return Data(out)
    }

    /// Clean-room LZO1X-1 compressor using M2 (dist <= 2048, len 3...8) and M3 (dist <= 16384, len >= 3).
    static func compress(_ input: Data) -> Data {
        let src = [UInt8](input)
        let n = src.count
        guard n >= 16 else { return literalStream(input) }

        var out = [UInt8]()
        out.reserveCapacity(n + 16)

        let dictSize = 4096
        var dict = [Int](repeating: -1, count: dictSize)

        @inline(__always)
        func hash4(_ pos: Int) -> Int {
            let v = (UInt32(src[pos]) << 24)
                | (UInt32(src[pos + 1]) << 16)
                | (UInt32(src[pos + 2]) << 8)
                | UInt32(src[pos + 3])
            return Int(((v &* 0x1824429D) >> 20) & UInt32(dictSize - 1))
        }

        var anchor = 0
        var ip = 1
        var stateByteIndex: Int? = nil
        var emittedFirstLiteral = false

        func emitLiterals(_ start: Int, _ end: Int) {
            let len = end - start
            guard len > 0 else { return }

            if !emittedFirstLiteral {
                emittedFirstLiteral = true
                if len <= 238 {
                    out.append(UInt8(17 + len))
                } else {
                    out.append(0x00)
                    appendExtendedLength(len, base: 18, to: &out)
                }
                out.append(contentsOf: src[start..<end])
                stateByteIndex = nil
            } else if len <= 3, let sIdx = stateByteIndex {
                out[sIdx] = (out[sIdx] & 0xFC) | UInt8(len)
                out.append(contentsOf: src[start..<end])
                stateByteIndex = nil
            } else {
                // Full literal run (len >= 4)
                if len <= 18 {
                    out.append(UInt8(len - 3))
                } else {
                    out.append(0x00)
                    appendExtendedLength(len, base: 18, to: &out)
                }
                out.append(contentsOf: src[start..<end])
                stateByteIndex = nil
            }
        }

        let limit = n - 5
        while ip < limit {
            let h = hash4(ip)
            let candidate = dict[h]
            dict[h] = ip

            let dist = ip - candidate
            if candidate >= 0,
               dist >= 1,
               dist <= 16384,
               src[candidate] == src[ip],
               src[candidate + 1] == src[ip + 1],
               src[candidate + 2] == src[ip + 2],
               src[candidate + 3] == src[ip + 3] {

                var matchLen = 4
                let maxLen = n - ip
                while matchLen < maxLen && src[candidate + matchLen] == src[ip + matchLen] {
                    matchLen += 1
                }

                // Flush pending literals before emitting match
                emitLiterals(anchor, ip)

                let d = dist - 1
                if dist <= 2048 && matchLen <= 8 {
                    // M2: 2 bytes
                    let b0 = UInt8(((matchLen - 1) << 5) | ((d & 0x07) << 2))
                    let b1 = UInt8(d >> 3)
                    stateByteIndex = out.count
                    out.append(b0)
                    out.append(b1)
                } else {
                    // M3: 1(+ext) + 2 bytes LE
                    if matchLen <= 33 {
                        out.append(0x20 | UInt8(matchLen - 2))
                    } else {
                        out.append(0x20)
                        appendExtendedLength(matchLen, base: 33, to: &out)
                    }
                    let lp = d << 2
                    stateByteIndex = out.count
                    out.append(UInt8(lp & 0xFF))
                    out.append(UInt8((lp >> 8) & 0xFF))
                }

                ip += matchLen
                anchor = ip
            } else {
                ip += 1
            }
        }

        // Flush remaining trailing literals and emit EOF marker (`11 00 00`)
        emitLiterals(anchor, n)
        out.append(contentsOf: [0x11, 0x00, 0x00])
        return Data(out)
    }

    /// Reference decoder for verifying LZO1X round-trip compression in tests.
    static func decompress(_ input: Data) -> Data? {
        let src = [UInt8](input)
        var ip = 0
        var out = [UInt8]()
        var state = 0

        @inline(__always)
        func readExtended(base: Int) -> Int? {
            var total = base
            while ip < src.count && src[ip] == 0 {
                total += 255
                ip += 1
            }
            guard ip < src.count else { return nil }
            total += Int(src[ip])
            ip += 1
            return total
        }

        @inline(__always)
        func copyLiterals(_ count: Int) -> Bool {
            guard count >= 0, ip + count <= src.count else { return false }
            out.append(contentsOf: src[ip..<(ip + count)])
            ip += count
            return true
        }

        guard ip < src.count else { return nil }

        // Handle leading >17 literal run shortcut
        var firstByte = Int(src[ip])
        var needMatchNext = false
        if firstByte > 17 {
            let count = firstByte - 17
            ip += 1
            guard copyLiterals(count) else { return nil }
            state = count < 4 ? count : 0
            needMatchNext = count < 4
        } else {
            needMatchNext = false
        }

        while ip < src.count {
            if !needMatchNext {
                firstByte = Int(src[ip])
                if firstByte < 16 {
                    ip += 1
                    let count: Int
                    if firstByte == 0 {
                        guard let ext = readExtended(base: 18) else { return nil }
                        count = ext
                    } else {
                        count = firstByte + 3
                    }
                    guard copyLiterals(count) else { return nil }
                    state = 0
                }
            }
            needMatchNext = false

            guard ip < src.count else { return nil }
            let op = Int(src[ip])
            ip += 1

            let matchLen: Int
            let matchDist: Int
            let trailing: Int

            if op >= 64 {
                // M2
                guard ip < src.count else { return nil }
                let b1 = Int(src[ip])
                ip += 1
                matchLen = ((op >> 5) & 7) + 1
                matchDist = (b1 << 3) + ((op >> 2) & 7) + 1
                trailing = op & 3
            } else if op >= 32 {
                // M3
                let baseLen = op & 31
                if baseLen == 0 {
                    guard let ext = readExtended(base: 33) else { return nil }
                    matchLen = ext
                } else {
                    matchLen = baseLen + 2
                }
                guard ip + 1 < src.count else { return nil }
                let lp = Int(src[ip]) | (Int(src[ip + 1]) << 8)
                ip += 2
                matchDist = (lp >> 2) + 1
                trailing = lp & 3
            } else if op >= 16 {
                // M4 / EOF
                let baseLen = op & 7
                if baseLen == 0 {
                    guard let ext = readExtended(base: 9) else { return nil }
                    matchLen = ext
                } else {
                    matchLen = baseLen + 2
                }
                let high = (op & 8) << 11
                guard ip + 1 < src.count else { return nil }
                let lp = Int(src[ip]) | (Int(src[ip + 1]) << 8)
                ip += 2
                let offset = high | (lp >> 2)
                if offset == 0 {
                    // EOF marker
                    return Data(out)
                }
                matchDist = offset + 0x4000
                trailing = lp & 3
            } else {
                // M1
                guard ip < src.count else { return nil }
                let b1 = Int(src[ip])
                ip += 1
                matchLen = 2
                matchDist = 1 + (op >> 2) + (b1 << 2)
                trailing = op & 3
            }

            guard matchDist >= 1, matchDist <= out.count else { return nil }
            for _ in 0..<matchLen {
                out.append(out[out.count - matchDist])
            }
            if trailing > 0 {
                guard copyLiterals(trailing) else { return nil }
                state = trailing
                needMatchNext = true
            } else {
                state = 0
                needMatchNext = false
            }
        }
        return nil
    }
}

// MARK: - VidaBay Snap Protocol (`00 4A` over ISO 7816-4 APDU)

struct VidaBayStatus: Equatable, Sendable {
    let chipID: UInt16
    let cipher: UInt8
    var is2652Variant: Bool { chipID == 0x2652 }
    var chipHex: String { String(format: "%04X", Int(chipID)) }
}

struct VidaBayInfo: Equatable, Sendable {
    let modelName: String
    let firmwareVersion: Int
    let width: Int
    let height: Int
    let sessionToken: [UInt8] // 4 bytes (kept internal, never logged)

    var needsTrailingPacket: Bool {
        firmwareVersion >= 501
    }
}

enum VidaBayProtocol {
    static let statusQueryAPDU: Data = {
        var body = [UInt8](repeating: 0, count: 32)
        body[4] = 0x01
        return wrap(body)
    }()

    static let infoReadAPDU: Data = {
        var body = [UInt8](repeating: 0, count: 32)
        body[0] = 0x00; body[1] = 0x4A; body[2] = 0x01; body[3] = 0x00
        return wrap(body)
    }()

    static func wrap(_ body: [UInt8]) -> Data {
        Data([0x00, 0x4A, 0x00, 0x00, UInt8(body.count)] + body)
    }

    static func lockIdReadAPDU(token: [UInt8]) -> Data {
        var body = [UInt8](repeating: 0, count: 32)
        body[0] = 0x00; body[1] = 0x4A; body[2] = 0x01; body[3] = 0x09; body[4] = 0x00
        applyToken(token, to: &body)
        return wrap(body)
    }

    static func operationAPDU(token: [UInt8]) -> Data {
        var body = [UInt8](repeating: 0, count: 32)
        body[0] = 0x00; body[1] = 0x4A; body[2] = 0x09; body[3] = 0x00; body[4] = 0x00; body[5] = 0xFF
        applyToken(token, to: &body)
        return wrap(body)
    }

    static func writeStartAPDU(packetCount: Int, token: [UInt8]) -> Data {
        var body = [UInt8](repeating: 0, count: 32)
        body[0] = 0x00; body[1] = 0x4A; body[2] = 0x09; body[3] = 0x01; body[4] = 0x02
        body[5] = UInt8((packetCount >> 8) & 0xFF)
        body[6] = UInt8(packetCount & 0xFF)
        applyToken(token, to: &body)
        return wrap(body)
    }

    static func packetAPDU(index1Based: Int, chunk181: [UInt8]) -> Data {
        var body = [UInt8](repeating: 0, count: 188)
        body[0] = 0x00; body[1] = 0x4A; body[2] = 0x09; body[3] = 0x02
        body[4] = UInt8((index1Based >> 8) & 0xFF)
        body[5] = UInt8(index1Based & 0xFF)
        let copyCount = min(181, chunk181.count)
        for i in 0..<copyCount {
            body[6 + i] = chunk181[i]
        }
        body[187] = 0x00
        return wrap(body)
    }

    static func trailingPacketAPDU(index1Based: Int) -> Data {
        var body = [UInt8](repeating: 0, count: 188)
        body[0] = 0x00; body[1] = 0x4A; body[2] = 0x09; body[3] = 0x02
        body[4] = UInt8((index1Based >> 8) & 0xFF)
        body[5] = UInt8(index1Based & 0xFF)
        return wrap(body)
    }

    static func refreshAPDU(token: [UInt8]) -> Data {
        var body = [UInt8](repeating: 0, count: 32)
        body[0] = 0x00; body[1] = 0x4A; body[2] = 0x05; body[3] = 0x00
        applyToken(token, to: &body)
        return wrap(body)
    }

    private static func applyToken(_ token: [UInt8], to body: inout [UInt8]) {
        guard token.count == 4, body.count >= 4 else { return }
        let base = body.count - 4
        for i in 0..<4 { body[base + i] = token[i] }
    }

    private static func payloadBytes(_ data: Data, sw1: UInt8, sw2: UInt8) -> [UInt8]? {
        var full = [UInt8](data)
        full.append(sw1)
        full.append(sw2)
        let hasTrailingSW = sw1 == 0x90 && sw2 == 0x00
        let hasLeadingSW = full.count >= 2 && full[0] == 0x90 && full[1] == 0x00
        guard hasTrailingSW || hasLeadingSW else { return nil }
        // Strip the 2-byte prefix (e.g. `50 20` or leading `90 00`) if present.
        if full.count >= 4 && full[2] == 0x90 && full[3] == 0x00 {
            return Array(full.dropFirst(2))
        }
        return full
    }

    static func parseStatus(_ data: Data, sw1: UInt8, sw2: UInt8) -> VidaBayStatus? {
        guard let payload = payloadBytes(data, sw1: sw1, sw2: sw2), payload.count >= 6 else {
            return nil
        }
        let chipID = (UInt16(payload[2]) << 8) | UInt16(payload[3])
        return VidaBayStatus(chipID: chipID, cipher: payload[5])
    }

    static func parseFirmwareVersion(from model: String) -> Int {
        func extract(_ s: String) -> Int? {
            guard let tail = s.split(separator: "-").last else { return nil }
            let cleaned = tail.uppercased().hasPrefix("V") ? String(tail.dropFirst()) : String(tail)
            return Int(cleaned.trimmingCharacters(in: .whitespaces))
        }
        if let v = extract(model) { return v }
        if model.count > 12, let v = extract(String(model.prefix(12))) { return v }
        return 0
    }

    static func parseInfo(_ data: Data, sw1: UInt8, sw2: UInt8) -> VidaBayInfo? {
        guard let payload = payloadBytes(data, sw1: sw1, sw2: sw2), payload.count >= 29 else {
            return nil
        }
        // Strip trailing ISO 7816 SW (90 00) before reading the 4-byte session token.
        var body = payload
        if body.count >= 2 && body[body.count - 2] == 0x90 && body[body.count - 1] == 0x00 {
            body.removeLast(2)
        }
        guard body.count >= 29 else { return nil }
        let modelBytes = body[6..<min(20, body.count)]
        let model = String(bytes: modelBytes, encoding: .ascii)?
            .trimmingCharacters(in: CharacterSet.controlCharacters.union(.whitespaces)) ?? "Unknown"
        let width = (Int(body[21]) << 8) | Int(body[22])
        let height = (Int(body[23]) << 8) | Int(body[24])
        guard width > 0, height > 0 else { return nil }
        let token = Array(body.suffix(4))
        return VidaBayInfo(
            modelName: model,
            firmwareVersion: parseFirmwareVersion(from: model),
            width: width,
            height: height,
            sessionToken: token
        )
    }

    /// Packs row-major BWRY indices (0=Black, 1=White, 2=Yellow, 3=Red) into 2bpp column-major 270° CW order.
    /// 400×400 -> 40,000 bytes; 240×240 -> 14,400 bytes.
    static func packImage(indices: [UInt8], width: Int, height: Int, mirrorHorizontal: Bool) -> Data {
        precondition(indices.count == width * height)
        var packed = [UInt8]()
        packed.reserveCapacity((width * height + 3) / 4)

        var currentByte: UInt8 = 0
        var bitCount = 0

        for y in 0..<height {
            for colStep in 0..<width {
                let x = mirrorHorizontal ? colStep : (width - 1 - colStep)
                let color = indices[y * width + x] & 0x03
                currentByte = (currentByte << 2) | color
                bitCount += 2
                if bitCount == 8 {
                    packed.append(currentByte)
                    currentByte = 0
                    bitCount = 0
                }
            }
        }
        if bitCount > 0 {
            packed.append(currentByte << (8 - bitCount))
        }
        return Data(packed)
    }

    /// Splits packed bytes into 181-byte chunks (180B data + mod-256 checksum).
    /// Matches verified final-chunk behavior: partial trailing slice zeroed, padded with 0xFF to 180B, summed.
    static func buildChunks(from packed: Data) -> [[UInt8]] {
        let bytes = [UInt8](packed)
        var chunks = [[UInt8]]()
        var offset = 0
        while offset < bytes.count {
            let remaining = bytes.count - offset
            var slice = [UInt8](repeating: 0xFF, count: 180)
            if remaining >= 180 {
                for i in 0..<180 { slice[i] = bytes[offset + i] }
            } else {
                // Verified Inkframe quirk: final short chunk zeroed then padded with 0xFF
                for i in 0..<remaining { slice[i] = 0x00 }
            }
            let sum = slice.reduce(UInt8(0)) { $0 &+ $1 }
            slice.append(sum)
            chunks.append(slice)
            offset += 180
        }
        return chunks
    }

    private static func sendWithRetry(
        _ apdu: Data,
        transport: ISO7816Transport,
        delays: [UInt64],
        retriesCounter: inout Int
    ) async throws -> (data: Data, sw1: UInt8, sw2: UInt8) {
        var attempt = 0
        while true {
            do {
                return try await transport.sendAPDU(apdu)
            } catch TagTransportError.noResponse {
                guard attempt < delays.count else { throw TagTransportError.noResponse }
                retriesCounter += 1
                let delay = delays[attempt]
                attempt += 1
                if delay > 0 { try? await Task.sleep(nanoseconds: delay) }
            }
        }
    }

    static func executeWrite(
        transport: ISO7816Transport,
        info: VidaBayInfo,
        indices: [UInt8],
        mirrorHorizontal: Bool,
        retryDelaysNanoseconds: [UInt64] = [500_000_000, 1_000_000_000, 1_500_000_000],
        settleNanoseconds: UInt64 = 100_000_000,
        refreshPollIntervalNanoseconds: UInt64 = 150_000_000,
        maxPolls: Int = 250,
        progress: @Sendable (Double, String) -> Void,
        log: @Sendable (String) -> Void
    ) async throws -> TransferOutcome {
        let packed = packImage(indices: indices, width: info.width, height: info.height, mirrorHorizontal: mirrorHorizontal)
        let chunks = buildChunks(from: packed)
        var retries = 0

        // Lock ID read (some firmware takes longer than Core NFC's timeout; tolerate silence)
        log("VidaBay: lock ID read (model \(info.modelName), \(info.width)×\(info.height), \(chunks.count) packets)")
        _ = try? await sendWithRetry(
            lockIdReadAPDU(token: info.sessionToken),
            transport: transport,
            delays: retryDelaysNanoseconds,
            retriesCounter: &retries
        )

        progress(0.02, "Opening frame session…")
        let opReply = try await sendWithRetry(
            operationAPDU(token: info.sessionToken),
            transport: transport,
            delays: retryDelaysNanoseconds,
            retriesCounter: &retries
        )
        guard opReply.sw1 == 0x90 && opReply.sw2 == 0x00 else {
            throw TagTransportError.protocolError(String(format: "Frame refused operation (%02X%02X).", opReply.sw1, opReply.sw2))
        }

        let startReply = try await sendWithRetry(
            writeStartAPDU(packetCount: chunks.count, token: info.sessionToken),
            transport: transport,
            delays: retryDelaysNanoseconds,
            retriesCounter: &retries
        )
        guard let startPayload = payloadBytes(startReply.data, sw1: startReply.sw1, sw2: startReply.sw2),
              startPayload.count >= 8 else {
            throw TagTransportError.protocolError("Frame refused write start.")
        }

        var nextPacket = (Int(startPayload[6]) << 8) | Int(startPayload[7])
        if nextPacket == 0 { nextPacket = 1 }

        var sentCount = 0
        var perPacketSends = [Int: Int]()

        while nextPacket >= 1 && nextPacket <= chunks.count {
            let sends = (perPacketSends[nextPacket] ?? 0) + 1
            guard sends <= 3 else {
                throw TagTransportError.protocolError("Packet \(nextPacket) exceeded retry limit.")
            }
            perPacketSends[nextPacket] = sends

            let reply = try await sendWithRetry(
                packetAPDU(index1Based: nextPacket, chunk181: chunks[nextPacket - 1]),
                transport: transport,
                delays: retryDelaysNanoseconds,
                retriesCounter: &retries
            )
            sentCount += 1
            let fraction = 0.05 + 0.80 * (Double(min(nextPacket, chunks.count)) / Double(chunks.count))
            progress(fraction, "Sending packet \(nextPacket)/\(chunks.count)…")

            guard let payload = payloadBytes(reply.data, sw1: reply.sw1, sw2: reply.sw2), payload.count >= 8 else {
                throw TagTransportError.protocolError("Invalid packet reply at \(nextPacket).")
            }
            let requested = (Int(payload[6]) << 8) | Int(payload[7])
            if requested == 0 {
                throw TagTransportError.protocolError("Frame aborted transfer at packet \(nextPacket).")
            }
            nextPacket = requested
        }

        if info.needsTrailingPacket {
            _ = try? await sendWithRetry(
                trailingPacketAPDU(index1Based: chunks.count + 1),
                transport: transport,
                delays: retryDelaysNanoseconds,
                retriesCounter: &retries
            )
            log("VidaBay: sent trailing packet #\(chunks.count + 1)")
        }

        if settleNanoseconds > 0 { try? await Task.sleep(nanoseconds: settleNanoseconds) }
        progress(0.88, "Refreshing e-ink display… Keep still.")

        let refreshCmd = refreshAPDU(token: info.sessionToken)
        var confirmed = false
        for poll in 0..<maxPolls {
            do {
                let res = try await transport.sendAPDU(refreshCmd)
                if let p = payloadBytes(res.data, sw1: res.sw1, sw2: res.sw2),
                   p.count >= 6, p[2] == 0x09, p[3] == 0x03 {
                    confirmed = (p[5] == 0x00)
                    log("VidaBay: refresh completed on poll \(poll + 1), status=\(p[5])")
                    break
                }
            } catch TagTransportError.noResponse {
                // Normal while passive display microcapsules are refreshing.
            } catch {
                log("VidaBay: link ended during refresh poll \(poll + 1)")
                break
            }
            if refreshPollIntervalNanoseconds > 0 {
                try? await Task.sleep(nanoseconds: refreshPollIntervalNanoseconds)
            }
        }

        let msg = confirmed
            ? "Photo updated on \(info.modelName)!"
            : "Refresh sent to \(info.modelName). Check the display to confirm completion."
        progress(1.0, msg)
        return TransferOutcome(confirmed: confirmed, packetsSent: sentCount, retries: retries, message: msg)
    }
}

// MARK: - FMSC / Good Display / EZ Sign / Reink / Xteink (`F0 D2 / D3 / D4`)

enum FMSCProtocol {
    static let selectNDEFAPDU = Data([0x00, 0xA4, 0x04, 0x00, 0x07, 0xD2, 0x76, 0x00, 0x00, 0x85, 0x01, 0x01])
    static let defaultEZSignPIN: [UInt8] = [0x20, 0x09, 0x12, 0x10]

    static func pinAuthAPDU(pin: [UInt8] = defaultEZSignPIN) -> Data {
        Data([0x00, 0x20, 0x00, 0x01, UInt8(pin.count)] + pin)
    }

    static func blockingRefreshAPDU(version: Int) -> Data {
        let timing: UInt8 = version >= 2 ? 0x85 : 0x05
        return Data([0xF0, 0xD4, timing, 0x00, 0x00])
    }

    static func packPixels(
        indices: [UInt8],
        width: Int,
        height: Int,
        bitsPerPixel: Int,
        rotate90: Bool,
        flipHorizontal: Bool,
        flipVertical: Bool
    ) -> Data {
        let destW = rotate90 ? height : width
        let destH = rotate90 ? width : height
        let pixelsPerByte = 8 / bitsPerPixel
        let mask = UInt8((1 << bitsPerPixel) - 1)
        let bytesPerCol = (destH + pixelsPerByte - 1) / pixelsPerByte
        var out = [UInt8]()
        out.reserveCapacity(destW * bytesPerCol)

        for destX in stride(from: destW - 1, through: 0, by: -1) {
            for colByte in 0..<bytesPerCol {
                var byte: UInt8 = 0
                for k in 0..<pixelsPerByte {
                    byte <<= bitsPerPixel
                    let destY = colByte * pixelsPerByte + k
                    if destY < destH {
                        var srcX = rotate90 ? destY : destX
                        var srcY = rotate90 ? (height - 1 - destX) : destY
                        if flipVertical { srcY = height - 1 - srcY }
                        if flipHorizontal { srcX = width - 1 - srcX }
                        if srcX >= 0 && srcX < width && srcY >= 0 && srcY < height {
                            byte |= (indices[srcY * width + srcX] & mask)
                        }
                    }
                }
                out.append(byte)
            }
        }
        return Data(out)
    }

    static func uncompressedChunkAPDUs(from packed: Data, screenIndex: UInt8 = 0) -> [Data] {
        let bytes = [UInt8](packed)
        let chunkSize = 250
        var apdus = [Data]()
        var idx = 0
        var offset = 0
        while offset < bytes.count {
            let count = min(chunkSize, bytes.count - offset)
            var frame = [UInt8](repeating: 0x01, count: chunkSize + 5)
            frame[0] = 0xF0
            frame[1] = 0xD2
            frame[2] = screenIndex
            frame[3] = UInt8(idx & 0xFF)
            frame[4] = UInt8(chunkSize)
            for i in 0..<count { frame[5 + i] = bytes[offset + i] }
            apdus.append(Data(frame))
            offset += chunkSize
            idx += 1
        }
        return apdus
    }

    static func compressedChunkAPDUs(from packed: Data, screenIndex: UInt8 = 0, useLiteralFallback: Bool = false) -> [Data] {
        let bytes = [UInt8](packed)
        let blockSize = 2000
        let maxPayload = 250
        var apdus = [Data]()
        var blockIdx = 0
        var offset = 0

        while offset < bytes.count {
            let end = min(offset + blockSize, bytes.count)
            let block = Data(bytes[offset..<end])
            let compressed = [UInt8](useLiteralFallback ? LZO1X.literalStream(block) : LZO1X.compress(block))

            var cOffset = 0
            var chunkIdx = 0
            while cOffset < compressed.count {
                let count = min(maxPayload, compressed.count - cOffset)
                let isLast: UInt8 = (cOffset + count == compressed.count) ? 1 : 0
                var frame = [UInt8]()
                frame.reserveCapacity(count + 7)
                frame.append(0xF0)
                frame.append(0xD3)
                frame.append(screenIndex)
                frame.append(isLast)
                frame.append(UInt8((count + 2) & 0xFF))
                frame.append(UInt8(blockIdx & 0xFF))
                frame.append(UInt8(chunkIdx & 0xFF))
                frame.append(contentsOf: compressed[cOffset..<(cOffset + count)])
                apdus.append(Data(frame))
                cOffset += count
                chunkIdx += 1
            }

            offset = end
            blockIdx += 1
        }
        return apdus
    }

    static func executeWrite(
        transport: ISO7816Transport,
        config: FMSCConfig,
        profile: RFIDFrameProfile,
        indices: [UInt8],
        progress: @Sendable (Double, String) -> Void,
        log: @Sendable (String) -> Void
    ) async throws -> TransferOutcome {
        let directMatch = config.width == profile.width && config.height == profile.height
        let swappedMatch = config.width == profile.height && config.height == profile.width
        guard directMatch || swappedMatch else {
            throw TagTransportError.protocolError("Panel reported \(config.width)×\(config.height), expected \(profile.width)×\(profile.height).")
        }
        guard profile.supportsDirectWrite, !config.hasExtendedColorTable else {
            throw TagTransportError.protocolError("Direct write is not enabled yet for \(profile.displayTitle).")
        }

        let bpp = profile.palette == .bw ? 1 : 2
        let packed = packPixels(
            indices: indices,
            width: profile.width,
            height: profile.height,
            bitsPerPixel: bpp,
            rotate90: profile.rotate90,
            flipHorizontal: profile.flipHorizontal,
            flipVertical: profile.flipVertical
        )

        if profile.requiresPIN {
            progress(0.03, "Authenticating frame…")
            let sel = try await transport.sendAPDU(selectNDEFAPDU)
            guard sel.sw1 == 0x90 && sel.sw2 == 0x00 else {
                throw TagTransportError.protocolError("SELECT failed.")
            }
            let auth = try await transport.sendAPDU(pinAuthAPDU())
            guard auth.sw1 == 0x90 && auth.sw2 == 0x00 else {
                throw TagTransportError.protocolError(String(format: "PIN auth rejected (%02X%02X).", auth.sw1, auth.sw2))
            }
        }

        let useComp = profile.useCompression && config.compressionSupported
        let apdus = useComp
            ? compressedChunkAPDUs(from: packed)
            : uncompressedChunkAPDUs(from: packed)
        log("FMSC: \(profile.displayTitle) • \(packed.count)B packed • \(apdus.count) APDUs (\(useComp ? "LZO1X" : "raw"))")

        for (i, apdu) in apdus.enumerated() {
            let res = try await transport.sendAPDU(apdu)
            guard res.sw1 == 0x90 && res.sw2 == 0x00 else {
                throw TagTransportError.protocolError(String(format: "Chunk %d/%d rejected (%02X%02X).", i + 1, apdus.count, res.sw1, res.sw2))
            }
            progress(0.05 + 0.80 * (Double(i + 1) / Double(apdus.count)), "Sending chunk \(i + 1)/\(apdus.count)…")
        }

        progress(0.90, "Refreshing display… Turn or hold phone steady.")
        let refresh = try await transport.sendAPDU(blockingRefreshAPDU(version: profile.refreshVersion))
        let ok = refresh.sw1 == 0x90 && refresh.sw2 == 0x00
        log("FMSC: blocking refresh status \(String(format: "%02X%02X", refresh.sw1, refresh.sw2))")
        let msg = ok ? "Photo updated on \(profile.displayTitle)!" : "Refresh ended with \(String(format: "%02X%02X", refresh.sw1, refresh.sw2))."
        progress(1.0, msg)
        return TransferOutcome(confirmed: ok, packetsSent: apdus.count, retries: 0, message: msg)
    }
}

// MARK: - Waveshare Classic (`CD`) & Rev2.2 / BWRY (`CLA 0x74`)

enum WaveshareProtocol {
    static let classicUID = Data("WSDZ10m".utf8)
    static let rev22HistoricalPrefix = Data("YZRCOS".utf8)

    static func isClassicUID(_ uid: Data) -> Bool {
        uid == classicUID
    }

    static func isRev22HistoricalBytes(_ bytes: Data?) -> Bool {
        guard let bytes else { return false }
        return bytes.starts(with: rev22HistoricalPrefix)
    }

    /// 1bpp MSB-first (1 = white) rotated 180° for Waveshare 2.7" Classic (`5,808` bytes).
    static func packClassic1bpp(indices: [UInt8], width: Int, height: Int) -> Data {
        let bytesPerRow = (width + 7) / 8
        var out = [UInt8](repeating: 0xFF, count: bytesPerRow * height)
        for memY in 0..<height {
            let srcY = height - 1 - memY
            for memX in 0..<width {
                let srcX = width - 1 - memX
                let isWhite = indices[srcY * width + srcX] != 0
                let byteIdx = memY * bytesPerRow + (memX / 8)
                let bitMask = UInt8(0x80 >> (memX % 8))
                if isWhite {
                    out[byteIdx] |= bitMask
                } else {
                    out[byteIdx] &= ~bitMask
                }
            }
        }
        return Data(out)
    }

    /// Waveshare Rev2.2 2.7" RAM holds 176×296 (264 visible rows + 32 hidden white rows -> `6,512` bytes).
    static func packRev22_270(indices: [UInt8], width: Int = 176, height: Int = 264) -> Data {
        var visible = packClassic1bpp(indices: indices, width: width, height: height)
        visible.append(Data(repeating: 0xFF, count: ((width + 7) / 8) * 32))
        return visible
    }

    static func executeRev22Write(
        transport: ISO7816Transport,
        profile: RFIDFrameProfile,
        indices: [UInt8],
        pauseNanoseconds: UInt64 = 50_000_000,
        refreshSettleNanoseconds: UInt64 = 6_000_000_000,
        pollIntervalNanoseconds: UInt64 = 200_000_000,
        maxPolls: Int = 24,
        progress: @Sendable (Double, String) -> Void,
        log: @Sendable (String) -> Void
    ) async throws -> TransferOutcome {
        func send(_ ins: UInt8, _ p1: UInt8, _ p2: UInt8, _ payload: [UInt8] = [], le: UInt8 = 0x00) async throws {
            let apdu = payload.isEmpty
                ? Data([0x74, ins, p1, p2, le])
                : Data([0x74, ins, p1, p2, UInt8(payload.count)] + payload)
            let res = try await transport.sendAPDU(apdu)
            guard res.sw1 == 0x90 && res.sw2 == 0x00 else {
                throw TagTransportError.protocolError(String(format: "Waveshare APDU %02X rejected (%02X%02X).", ins, res.sw1, res.sw2))
            }
        }

        func regPair(_ cmd: UInt8, _ val: UInt8) async throws {
            try await send(0x99, 0x00, 0x0D, [cmd])
            try await send(0x9A, 0x00, 0x0E, [val])
        }

        progress(0.05, "Unlocking Waveshare controller…")
        try await send(0xB1, 0x00, 0x00, [0x00, 0x11, 0x22, 0x33, 0x44, 0x55, 0x66, 0x77])
        try await send(0x97, 0x00, 0x08)
        if pauseNanoseconds > 0 { try? await Task.sleep(nanoseconds: pauseNanoseconds) }
        try await send(0x97, 0x01, 0x08)
        if pauseNanoseconds > 0 { try? await Task.sleep(nanoseconds: pauseNanoseconds) }

        let packed: Data
        let isBWRY = profile.palette == .bwry
        if isBWRY {
            try await send(0x00, 0x15, 0x00)
            try await regPair(0xE0, 0x02)
            try await regPair(0xE6, 0x5D)
            try await regPair(0xA5, 0x00)
            try await send(0x01, 0x15, 0x01)
            packed = FMSCProtocol.packPixels(
                indices: indices,
                width: profile.width,
                height: profile.height,
                bitsPerPixel: 2,
                rotate90: profile.rotate90,
                flipHorizontal: profile.flipHorizontal,
                flipVertical: profile.flipVertical
            )
        } else {
            // SSD16xx-style register sequence for 2.7" Rev2.2 (176×264 visible inside 296-row RAM)
            try await regPair(0x01, 0x27); try await send(0x9A, 0x00, 0x0E, [0x01]); try await send(0x9A, 0x00, 0x0E, [0x00])
            try await regPair(0x11, 0x01)
            try await regPair(0x44, 0x00); try await send(0x9A, 0x00, 0x0E, [0x15])
            try await regPair(0x45, 0x27); try await send(0x9A, 0x00, 0x0E, [0x01]); try await send(0x9A, 0x00, 0x0E, [0x00]); try await send(0x9A, 0x00, 0x0E, [0x00])
            try await regPair(0x3C, 0x05)
            try await regPair(0x18, 0x80)
            try await regPair(0x4E, 0x00)
            try await regPair(0x4F, 0x27); try await send(0x9A, 0x00, 0x0E, [0x01])
            try await send(0x99, 0x00, 0x0D, [0x24])
            packed = packRev22_270(indices: indices, width: profile.width, height: profile.height)
        }

        let bytes = [UInt8](packed)
        let chunkSize = 250
        let total = (bytes.count + chunkSize - 1) / chunkSize
        log("Waveshare Rev2.2: \(profile.displayTitle) • \(bytes.count)B • \(total) chunks")

        for i in 0..<total {
            let start = i * chunkSize
            let count = min(chunkSize, bytes.count - start)
            var frame = [UInt8](repeating: 0x01, count: chunkSize)
            for j in 0..<count { frame[j] = bytes[start + j] }
            try await send(0x9A, 0x00, 0x0E, frame)
            progress(0.10 + 0.72 * (Double(i + 1) / Double(total)), "Sending block \(i + 1)/\(total)…")
        }

        progress(0.86, "Refreshing Waveshare display…")
        if isBWRY {
            _ = try? await transport.sendAPDU(Data([0x74, 0x02, 0x15, 0x02, 0x00]))
        } else {
            try await regPair(0x22, 0xF7)
            try await send(0x99, 0x00, 0x0D, [0x20])
        }

        if refreshSettleNanoseconds > 0 { try? await Task.sleep(nanoseconds: refreshSettleNanoseconds) }
        var confirmed = false
        for _ in 0..<maxPolls {
            if let reply = try? await transport.sendAPDU(Data([0x74, 0x9B, 0x00, 0x0F, 0x01])),
               reply.sw1 == 0x90 && reply.sw2 == 0x00,
               let busy = reply.data.first {
                let done = isBWRY ? (busy != 0x00) : (busy != 0x01)
                if done { confirmed = true; break }
            }
            if pollIntervalNanoseconds > 0 { try? await Task.sleep(nanoseconds: pollIntervalNanoseconds) }
        }

        let msg = confirmed ? "Photo updated on \(profile.displayTitle)!" : "Refresh sent to \(profile.displayTitle)."
        progress(1.0, msg)
        return TransferOutcome(confirmed: confirmed, packetsSent: total, retries: 0, message: msg)
    }

    static func executeClassicWrite(
        transport: MiFareTransport,
        profile: RFIDFrameProfile,
        indices: [UInt8],
        pauseNanoseconds: UInt64 = 25_000_000,
        pollIntervalNanoseconds: UInt64 = 25_000_000,
        maxPolls: Int = 124,
        progress: @Sendable (Double, String) -> Void,
        log: @Sendable (String) -> Void
    ) async throws -> TransferOutcome {
        guard let panelByte = profile.wavesharePanelByte else {
            throw TagTransportError.protocolError("Missing panel type byte for \(profile.displayTitle).")
        }

        func cmd(_ bytes: [UInt8]) async throws -> Data {
            let reply = try await transport.sendMiFare(Data(bytes))
            return reply
        }

        progress(0.05, "Initializing classic Waveshare frame…")
        _ = try await cmd([0xCD, 0x0D])
        _ = try await cmd([0xCD, 0x00, panelByte])
        for step: UInt8 in [0x01, 0x02, 0x03, 0x05, 0x06] {
            _ = try await cmd([0xCD, step])
            if pauseNanoseconds > 0 { try? await Task.sleep(nanoseconds: pauseNanoseconds) }
        }
        _ = try await cmd([0xCD, 0x07, 0x00])

        let packed = [UInt8](packClassic1bpp(indices: indices, width: profile.width, height: profile.height))
        let is27 = panelByte == 0x10
        let chunkSize = is27 ? 121 : 100
        let total = (packed.count + chunkSize - 1) / chunkSize
        log("Waveshare Classic: \(profile.displayTitle) • \(packed.count)B • \(total) chunks")

        if is27 {
            _ = try await cmd([0xCD, 0x18])
        }
        let dataOpcode: UInt8 = is27 ? 0x19 : 0x08
        for i in 0..<total {
            let start = i * chunkSize
            let count = min(chunkSize, packed.count - start)
            var packet: [UInt8] = [0xCD, dataOpcode, UInt8(count)]
            packet.append(contentsOf: packed[start..<(start + count)])
            _ = try await cmd(packet)
            progress(0.10 + 0.72 * (Double(i + 1) / Double(total)), "Sending chunk \(i + 1)/\(total)…")
        }
        if !is27 {
            _ = try await cmd([0xCD, 0x18])
        }

        progress(0.86, "Refreshing display…")
        _ = try await cmd([0xCD, 0x09])

        var confirmed = false
        for _ in 0..<maxPolls {
            if let status = try? await cmd([0xCD, 0x0A]),
               status.count >= 2 && status[status.startIndex] == 0xFF && status[status.startIndex + 1] == 0x00 {
                confirmed = true
                break
            }
            if pollIntervalNanoseconds > 0 { try? await Task.sleep(nanoseconds: pollIntervalNanoseconds) }
        }
        _ = try? await cmd([0xCD, 0x04])

        let msg = confirmed ? "Photo updated on \(profile.displayTitle)!" : "Refresh sent to \(profile.displayTitle)."
        progress(1.0, msg)
        return TransferOutcome(confirmed: confirmed, packetsSent: total, retries: 0, message: msg)
    }
}
