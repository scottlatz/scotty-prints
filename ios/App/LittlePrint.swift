import SwiftUI
import PhotosUI

@main
struct LittlePrint: App {
    var body: some Scene {
        WindowGroup {
            Studio()
                .preferredColorScheme(.light)
                .tint(Color.black)
        }
    }
}

private struct ContactSheetCell: View {
    let url: URL
    let frameNumber: String
    let onOpen: () -> Void
    let onDelete: () -> Void
    @State private var thumb: UIImage?

    var body: some View {
        VStack(spacing: 6) {
            ZStack(alignment: .topTrailing) {
                Button(action: onOpen) {
                    Group {
                        if let thumb {
                            Image(uiImage: thumb)
                                .resizable()
                                .scaledToFit()
                                .clipShape(RoundedRectangle(cornerRadius: 4))
                        } else {
                            RoundedRectangle(cornerRadius: 4)
                                .fill(Color(white: 0.14))
                                .aspectRatio(1200.0 / 1380.0, contentMode: .fit)
                                .overlay(ProgressView().scaleEffect(0.75))
                        }
                    }
                    .padding(8)
                    .background(Color.white, in: RoundedRectangle(cornerRadius: 10))
                    .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.white.opacity(0.09), lineWidth: 1))
                }
                .buttonStyle(.plain)

                Button(role: .destructive, action: onDelete) {
                    Image(systemName: "trash")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 30, height: 30)
                        .background(Color.black.opacity(0.78), in: Circle())
                        .overlay(Circle().stroke(Color.white.opacity(0.14), lineWidth: 1))
                }
                .padding(6)
                .accessibilityLabel("Delete print \(frameNumber)")
            }

            HStack {
                Text(frameNumber)
                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                    .foregroundStyle(Color.secondary)
                Spacer()
                Text("PRINT")
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 4)
        }
        .task(id: url) {
            let targetURL = url
            thumb = await Task.detached(priority: .utility) {
                PrintStore.thumbnail(at: targetURL, limit: 480)
            }.value
        }
    }
}

struct Studio: View {
    @StateObject private var reader = Reader()
    @State private var selection: PhotosPickerItem?
    @State private var photo: UIImage?
    @State private var sentCrop: UIImage?
    @State private var loading = false
    @State private var problem: String?
    @State private var library = false
    @State private var saved: [URL] = []
    @State private var deletion: URL?
    @Environment(\.accessibilityReduceMotion) private var reduced

    private func choose(_ image: UIImage?) {
        reader.message = nil
        reader.lastTransferSucceeded = nil
        sentCrop = nil
        photo = image
    }

    private func reload() {
        do { saved = try PrintStore.all() }
        catch { problem = "Couldn’t open saved photos." }
    }

    private var picker: some View {
        PhotosPicker(selection: $selection, matching: .images) {
            Label(photo == nil ? "Choose a photo" : "Change photo", systemImage: "photo")
                .font(.headline).frame(maxWidth: .infinity, minHeight: 44)
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    if loading {
                        ProgressView("Opening photo…").padding(60)
                    } else if let photo {
                        if reader.busy || reader.lastTransferSucceeded == true, let sentCrop {
                            Image(uiImage: sentCrop).resizable().scaledToFit().magnetBorder().padding(24)
                            if reader.busy {
                                ProgressView(value: reader.progress).padding(.horizontal, 32)
                                Text(reader.stageText)
                            } else {
                                Text("Transfer complete").font(.headline)
                                Button("Done") { choose(nil) }.buttonStyle(.borderedProminent)
                            }
                        } else {
                            Proof(image: photo, title: "Send to frame") { square in
                                sentCrop = square
                                reader.sendPhoto(square, preferredProfile: nil)
                            }.id(ObjectIdentifier(photo))
                            picker
                        }
                        if let message = reader.message, !reader.busy {
                            Text(message).font(.footnote).padding(.horizontal)
                        }
                    } else {
                        if let sample = UIImage(named: "coast.jpg") {
                            Image(uiImage: PrintStore.square(sample, fit: false, shift: .zero))
                                .resizable().scaledToFit().magnetBorder()
                                .rotationEffect(.degrees(-3)).padding(32)
                        }
                        picker.buttonStyle(.borderedProminent).buttonBorderShape(.capsule)
                            .padding(.horizontal, 24)
                        Button("Try sample photo") { choose(UIImage(named: "coast.jpg")) }
                            .font(.subheadline).padding(10)
                    }
                }
                .multilineTextAlignment(.center)
                .frame(maxWidth: 480).frame(maxWidth: .infinity).padding(.vertical, 20)
                .animation(reduced ? nil : .easeOut(duration: 0.3), value: photo != nil)
            }
            .background(Color(red: 0.96, green: 0.95, blue: 0.93))
            .navigationTitle("Scotty Prints").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if photo != nil && !reader.busy && !loading {
                    ToolbarItem(placement: .topBarLeading) {
                        Button("Cancel") { choose(nil) }
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { reload(); library = true } label: {
                        Image(systemName: "square.stack").accessibilityLabel("Saved photos")
                    }.disabled(reader.busy || loading)
                }
            }
            .sheet(isPresented: $library) {
                NavigationStack {
                    ScrollView {
                        if saved.isEmpty { Text("Photos saved from the share sheet appear here.").padding() }
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 140))]) {
                            ForEach(saved, id: \.self) { url in
                                ContactSheetCell(url: url, frameNumber: "Saved", onOpen: {
                                    library = false
                                    if let image = UIImage(contentsOfFile: url.path) { choose(image) }
                                    else { problem = "Couldn’t open that photo." }
                                }, onDelete: { deletion = url })
                            }
                        }.padding()
                    }
                    .navigationTitle("Saved photos")
                    .toolbar { Button("Done") { library = false } }
                    .confirmationDialog("Delete saved photo?", isPresented: Binding(
                        get: { deletion != nil }, set: { if !$0 { deletion = nil } }
                    ), presenting: deletion) { url in
                        Button("Delete", role: .destructive) {
                            do { try FileManager.default.removeItem(at: url); reload() }
                            catch { library = false; problem = "Couldn’t delete photo." }
                        }
                    }
                }
            }
            .task(id: selection) {
                guard let selection else { return }
                loading = true
                let data = try? await selection.loadTransferable(type: Data.self)
                guard !Task.isCancelled else { return }
                loading = false
                self.selection = nil
                if let data, let image = PrintStore.decode(data) { choose(image) }
                else { problem = "Choose another still photo." }
            }
            .alert("Scotty Prints", isPresented: Binding(get: { problem != nil },
                set: { if !$0 { problem = nil } })) { Button("OK") { problem = nil } }
                message: { Text(problem ?? "") }
        }
    }
}
