import SwiftUI

struct Proof: View {
    let image: UIImage
    var title = "Save photo"
    var save: (UIImage) -> Void
    init(image: UIImage, title: String = "Save photo", save: @escaping (UIImage) -> Void) {
        self.image = image
        self.title = title
        self.save = save
    }
    @State private var offset = CGSize.zero
    @State private var zoom: CGFloat = 1
    @GestureState private var drag = CGSize.zero
    @GestureState private var pinch: CGFloat = 1

    private func bounded(_ point: CGSize, at scale: CGFloat) -> CGSize {
        let unit = scale / min(image.size.width, image.size.height)
        let dx = max(0, (image.size.width * unit - 1) / 2)
        let dy = max(0, (image.size.height * unit - 1) / 2)
        return CGSize(width: min(dx, max(-dx, point.width)),
                      height: min(dy, max(-dy, point.height)))
    }

    private func shifted(_ d: CGSize, side: CGFloat) -> CGSize {
        CGSize(width: offset.width + d.width / side, height: offset.height + d.height / side)
    }

    var body: some View {
        VStack(spacing: 24) {
            GeometryReader { box in
                let side = max(1, box.size.width)
                let scale = min(3, max(1, zoom * pinch))
                let point = bounded(shifted(drag, side: side), at: scale)
                Image(uiImage: image).resizable().scaledToFill()
                    .frame(width: side, height: side)
                    .scaleEffect(scale)
                    .offset(x: point.width * side, y: point.height * side)
                    .clipped()
                    .contentShape(Rectangle())
                    .gesture(DragGesture().updating($drag) { value, state, _ in
                        state = value.translation
                    }.onEnded { value in
                        offset = bounded(shifted(value.translation, side: side), at: scale)
                    })
                    .simultaneousGesture(MagnificationGesture().updating($pinch) { value, state, _ in
                        state = value
                    }.onEnded { value in
                        zoom = min(3, max(1, zoom * value))
                        offset = bounded(offset, at: zoom)
                    })
                    .onTapGesture(count: 2) { offset = .zero; zoom = 1 }
                    .accessibilityLabel("Photo crop")
            }
            .aspectRatio(1, contentMode: .fit)
            .magnetBorder()
            Text("Drag to move · Pinch to zoom")
                .font(.footnote).foregroundStyle(.secondary)
            Button {
                save(PrintStore.square(image, fit: false, shift: bounded(offset, at: zoom),
                                       zoom: zoom, quarterTurns: 0))
            } label: {
                Text(title).font(.headline).frame(maxWidth: .infinity, minHeight: 44)
            }
            .buttonStyle(.borderedProminent).buttonBorderShape(.capsule)
        }.padding(24)
    }
}

extension View {
    func magnetBorder() -> some View {
        padding(13).padding(.bottom, 18)
            .background(.white, in: RoundedRectangle(cornerRadius: 8))
            .shadow(color: .black.opacity(0.18), radius: 15, y: 10)
    }
}
