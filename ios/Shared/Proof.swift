import SwiftUI

extension PrintStore {
    static func framed(_ square:UIImage, caption:String) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.opaque = true
        format.scale = 1
        return UIGraphicsImageRenderer(size:CGSize(width:1200,height:1380),format:format).image { _ in
            UIColor(red:0.99,green:0.985,blue:0.972,alpha:1).setFill()
            UIRectFill(CGRect(x:0,y:0,width:1200,height:1380))
            square.draw(in:CGRect(x:60,y:60,width:1080,height:1080))
            let line = caption as NSString
            var size:CGFloat = 84
            var attrs:[NSAttributedString.Key:Any] = [:]
            repeat {
                attrs = [.font:UIFont(name:"BradleyHandITCTT-Bold",size:size) ?? UIFont.italicSystemFont(ofSize:size),.foregroundColor:UIColor(white:0.16,alpha:1)]
                size -= 1
            } while line.size(withAttributes:attrs).width > 1060 && size>14
            let box = line.size(withAttributes:attrs)
            line.draw(at:CGPoint(x:600-box.width/2,y:1260-box.height/2),withAttributes:attrs)
        }
    }
}

struct Proof: View {
    let image:UIImage
    let save:(UIImage)->Void
    @State private var fit = false
    @State private var shift = CGSize.zero
    @State private var pending = CGSize.zero
    @State private var caption = ""
    @State private var square:UIImage?
    @FocusState private var focused:Bool

    func render(_ offset:CGSize) {
        square = PrintStore.square(image,fit:fit,shift:offset)
    }
    var body: some View {
        VStack(spacing:22) {
            VStack(spacing:0) {
                if let square {
                    GeometryReader { geo in
                        Image(uiImage:square).resizable()
                            .gesture(DragGesture(minimumDistance:4).onChanged { value in
                                guard !fit,geo.size.width>0 else {return}
                                let w=image.size.width,h=image.size.height
                                func move(_ v:CGFloat,_ size:CGFloat)->CGFloat {
                                    let limit=max(0,(size/min(w,h)-1)/2)
                                    return max(-limit,min(limit,v))
                                }
                                pending = CGSize(width:move(shift.width+value.translation.width/geo.size.width,w),height:move(shift.height+value.translation.height/geo.size.width,h))
                                render(pending)
                            }.onEnded { _ in if !fit {shift=pending} })
                    }.aspectRatio(1,contentMode:.fit)
                }
                TextField("Add a caption",text:$caption)
                    .font(.custom("BradleyHandITCTT-Bold",size:23))
                    .multilineTextAlignment(.center).frame(height:66)
                    .focused($focused).submitLabel(.done).onSubmit {focused=false}
                    .onChange(of:caption) {caption=String(caption.prefix(36))}
            }.padding([.top,.horizontal],16).background(Color(white:0.995))
                .shadow(color:.black.opacity(0.15),radius:13,y:9)
            Button {
                guard let square else {return}
                focused=false
                save(PrintStore.framed(square,caption:caption))
            } label: {
                HStack {Circle().fill(.orange).frame(width:12,height:12);Text("Make print").fontWeight(.semibold)}
                    .frame(maxWidth:.infinity,minHeight:48)
            }.buttonStyle(.borderedProminent).buttonBorderShape(.capsule).tint(Color(white:0.13))
            Button(fit ? "Fill frame" : "Fit whole photo") {
                shift = .zero; pending = .zero; fit.toggle(); render(.zero)
            }.font(.subheadline)
        }.padding(24).onAppear {render(shift)}
    }
}
