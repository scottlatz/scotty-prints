import Foundation
let uid = Data([0x1D,2,3,4,5,6,7])
var frame = Data()
for (tag,bytes) in [(0xC1,uid),(0xC0,Data(count:4)),(0xA0,Data(count:7)),(0xA1,Data(count:7)),(0xD1,Data(count:7)),(0xB1,Data([1]))] {
    frame.append(UInt8(tag))
    frame.append(UInt8(bytes.count))
    frame.append(bytes)
}
func valid(_ data:Data,_ id:Data = uid,_ status:UInt8 = 0x90)->Bool {
    BoardCheck.report(data,uid:id,sw1:status,sw2:0).contains("layout and tag ID match")
}
precondition(valid(frame))
precondition(!valid(frame,Data([0x1D,1,1,1,1,1,1])))
precondition(!valid(frame,uid,0x6A))
precondition(!valid(frame+frame))
for i in 0..<frame.count { precondition(!valid(Data(frame.prefix(i)))) }
print("BoardCheck fixtures passed")
