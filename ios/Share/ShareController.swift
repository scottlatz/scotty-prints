import SwiftUI
import UniformTypeIdentifiers

final class ShareController: UIViewController {
    private var host: UIHostingController<AnyView>?

    override func viewDidLoad() {
        super.viewDidLoad()
        overrideUserInterfaceStyle = .dark
        view.backgroundColor = UIColor(red: 0.075, green: 0.070, blue: 0.067, alpha: 1)

        let controller = UIHostingController(
            rootView: AnyView(
                ProgressView("Preparing negative…")
                    .preferredColorScheme(.dark)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color(red: 0.075, green: 0.070, blue: 0.067))
            )
        )
        host = controller
        addChild(controller)
        controller.view.frame = view.bounds
        controller.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(controller.view)
        controller.didMove(toParent: self)

        let items = extensionContext?.inputItems as? [NSExtensionItem] ?? []
        let type = UTType.image.identifier
        guard let provider = items.flatMap({ $0.attachments ?? [] }).first(where: { $0.hasItemConformingToTypeIdentifier(type) }) else {
            presentPhoto(nil)
            return
        }
        provider.loadFileRepresentation(forTypeIdentifier: type) { [weak self] url, _ in
            let picture = url.flatMap { Ink.read($0, limit: 1600) }
            DispatchQueue.main.async { self?.presentPhoto(picture) }
        }
    }

    private func presentPhoto(_ image: UIImage?) {
        host?.rootView = AnyView(
            NavigationStack {
                ScrollView {
                    if let image {
                        Proof(image: image, save: { [weak self] output in
                            do {
                                let savedURL = try PrintStore.save(output)
                                self?.presentSaved(output, url: savedURL)
                            } catch {
                                let alert = UIAlertController(
                                    title: "Couldn’t save",
                                    message: "Check App Groups and available storage.",
                                    preferredStyle: .alert
                                )
                                alert.addAction(UIAlertAction(title: "OK", style: .default))
                                self?.present(alert, animated: true)
                            }
                        })
                    } else {
                        Text("Choose a single still photo and try again.")
                            .foregroundStyle(.secondary)
                            .padding(32)
                    }
                }
                .background(Color(red: 0.075, green: 0.070, blue: 0.067))
                .navigationTitle("Scotty Prints")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") { [weak self] in
                            self?.extensionContext?.cancelRequest(withError: CocoaError(.userCancelled))
                        }
                    }
                }
            }
            .preferredColorScheme(.dark)
            .tint(Color(red: 0.85, green: 0.35, blue: 0.19))
        )
    }

    private func presentSaved(_ output: UIImage, url: URL) {
        host?.rootView = AnyView(
            NavigationStack {
                VStack(spacing: 22) {
                    Image(uiImage: output)
                        .resizable()
                        .scaledToFit()
                        .frame(maxHeight: 340)
                        .clipShape(RoundedRectangle(cornerRadius: 4))
                        .shadow(color: .black.opacity(0.6), radius: 18, y: 10)

                    VStack(spacing: 4) {
                        Label("Saved to Contact Sheet", systemImage: "checkmark.circle.fill")
                            .font(.headline)
                            .foregroundStyle(.white)
                        Text("Your developed print is stored locally in Scotty Prints.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }

                    ShareLink(item: url, preview: SharePreview("Scotty Prints", image: Image(uiImage: output))) {
                        Label("Share print", systemImage: "square.and.arrow.up")
                            .frame(maxWidth: .infinity, minHeight: 46)
                    }
                    .buttonStyle(.borderedProminent)
                    .buttonBorderShape(.capsule)
                    .tint(.white)
                    .foregroundStyle(.black)

                    Button("Done") { [weak self] in
                        self?.extensionContext?.completeRequest(returningItems: nil, completionHandler: nil)
                    }
                    .buttonStyle(.bordered)
                    .buttonBorderShape(.capsule)
                    .tint(.white)
                }
                .padding(24)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color(red: 0.075, green: 0.070, blue: 0.067))
                .navigationTitle("Developed")
                .navigationBarTitleDisplayMode(.inline)
            }
            .preferredColorScheme(.dark)
            .tint(Color(red: 0.85, green: 0.35, blue: 0.19))
        )
    }
}
