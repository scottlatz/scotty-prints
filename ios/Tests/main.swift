import Foundation

let uid = Data([0x1D, 0x02, 0x03, 0x04, 0x05, 0x06, 0x07])
let uidHex = uid.map { String(format: "%02X", Int($0)) }.joined()

var frame = Data()
for (tag, bytes) in [(0xC1, uid), (0xC0, Data(count: 4)), (0xA0, Data(count: 7)), (0xA1, Data(count: 7)), (0xD1, Data(count: 7)), (0xB1, Data([1]))] {
    frame.append(UInt8(tag))
    frame.append(UInt8(bytes.count))
    frame.append(bytes)
}

func valid(_ data: Data, _ id: Data = uid, _ status: UInt8 = 0x90) -> Bool {
    BoardCheck.report(data, uid: id, sw1: status, sw2: 0).contains("layout and tag ID match")
}

precondition(valid(frame))
precondition(!valid(frame, Data([0x1D, 1, 1, 1, 1, 1, 1])))
precondition(!valid(frame, uid, 0x6A))
precondition(!valid(frame + frame))
for i in 0..<frame.count {
    precondition(!valid(Data(frame.prefix(i))))
}

// Verify redacted TLV summary omits UID/serial values on non-matching 9000 TLV payloads.
var altFrame = Data()
for (tag, bytes) in [(0xC1, uid), (0xC0, Data(count: 4)), (0xA0, Data(count: 6))] {
    altFrame.append(UInt8(tag))
    altFrame.append(UInt8(bytes.count))
    altFrame.append(bytes)
}
let altReport = BoardCheck.report(altFrame, uid: uid, sw1: 0x90, sw2: 0)
precondition(altReport.contains("TLV tags: C1(7) C0(4) A0(6)"))
precondition(altReport.contains("No verified FMSC configuration."))
precondition(!altReport.contains(uidHex))

print("BoardCheck fixtures passed")
