import SwiftUI
import UniformTypeIdentifiers

final class ShareController: UIViewController {
    private var host:UIHostingController<AnyView>?
    override func viewDidLoad() {
        super.viewDidLoad()
        let controller = UIHostingController(rootView:AnyView(ProgressView("Preparing photo…")))
        host = controller
        addChild(controller)
        controller.view.frame = view.bounds
        controller.view.autoresizingMask = [.flexibleWidth,.flexibleHeight]
        view.addSubview(controller.view)
        controller.didMove(toParent:self)
        let items = extensionContext?.inputItems as? [NSExtensionItem] ?? []
        let type = UTType.image.identifier
        guard let provider = items.flatMap({$0.attachments ?? []}).first(where:{$0.hasItemConformingToTypeIdentifier(type)}) else {
            presentPhoto(nil)
            return
        }
        provider.loadFileRepresentation(forTypeIdentifier:type) { [weak self] url,_ in
            let picture = url.flatMap { Ink.read($0,limit:1600) }
            DispatchQueue.main.async { self?.presentPhoto(picture) }
        }
    }
    private func presentPhoto(_ image:UIImage?) {
        host?.rootView = AnyView(NavigationStack {
            ScrollView {
                if let image {
                    Proof(image:image,save:{ [weak self] output in
                        do {
                            try PrintStore.save(output)
                            self?.extensionContext?.completeRequest(returningItems:nil,completionHandler:nil)
                        } catch {
                            let alert = UIAlertController(title:"Couldn’t save",message:"Check App Groups and available storage.",preferredStyle:.alert)
                            alert.addAction(UIAlertAction(title:"OK",style:.default))
                            self?.present(alert,animated:true)
                        }
                    })
                } else { Text("Choose a single still photo and try again.").padding() }
            }.navigationTitle("Scotty Prints").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement:.cancellationAction) {
                Button("Cancel") { [weak self] in self?.extensionContext?.cancelRequest(withError:CocoaError(.userCancelled)) }
            }}
        }.preferredColorScheme(.light).tint(.black))
    }
}
