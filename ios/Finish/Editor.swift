import PhotosUI
import UIKit

final class Editor: UIViewController, PHContentEditingController {
    private let preview = UIImageView()
    private let choice = UISegmentedControl(items:["Four inks","Mono"])
    private let note = UILabel()
    private var input: PHContentEditingInput?
    private var base: UIImage?
    private let identifier = "xyz.latz.LittlePrint.ink"
    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        preview.contentMode = .scaleAspectFit
        preview.layer.magnificationFilter = .nearest
        preview.setContentCompressionResistancePriority(.defaultLow,for:.vertical)
        choice.selectedSegmentIndex = 0
        choice.addTarget(self,action:#selector(refresh),for:.valueChanged)
        note.text = "Saves a stylized edit in Photos. Duplicate first to keep a separate clean version."
        note.numberOfLines = 0
        note.font = .preferredFont(forTextStyle:.footnote)
        note.textColor = .secondaryLabel
        let stack = UIStackView(arrangedSubviews:[preview,choice,note])
        stack.axis = .vertical
        stack.spacing = 16
        view.addSubview(stack)
        stack.translatesAutoresizingMaskIntoConstraints = false
        let safe = view.safeAreaLayoutGuide
        NSLayoutConstraint.activate([stack.leadingAnchor.constraint(equalTo:safe.leadingAnchor,constant:20),stack.trailingAnchor.constraint(equalTo:safe.trailingAnchor,constant:-20),stack.topAnchor.constraint(equalTo:safe.topAnchor,constant:12),stack.bottomAnchor.constraint(equalTo:safe.bottomAnchor,constant:-16)])
    }
    func canHandle(_ adjustmentData: PHAdjustmentData) -> Bool {
        adjustmentData.formatIdentifier == identifier && adjustmentData.formatVersion == "1" && adjustmentData.data.count == 1
    }
    func startContentEditing(with contentEditingInput: PHContentEditingInput, placeholderImage: UIImage) {
        loadViewIfNeeded()
        input = contentEditingInput
        if let adjustment = contentEditingInput.adjustmentData, canHandle(adjustment) {
            choice.selectedSegmentIndex = adjustment.data.first == 1 ? 1 : 0
        }
        base = contentEditingInput.fullSizeImageURL.flatMap { Ink.read($0,limit:1600) } ?? contentEditingInput.displaySizeImage
        refresh()
    }
    @objc private func refresh() {
        preview.image = base.flatMap { Ink.render($0,mono:choice.selectedSegmentIndex == 1) }
        if preview.image == nil {note.text = "Unable to load this image. Cancel and try a local photo."}
    }
    func finishContentEditing(completionHandler: @escaping (PHContentEditingOutput?) -> Void) {
        guard let input, let result = preview.image else {completionHandler(nil);return}
        let output = PHContentEditingOutput(contentEditingInput:input)
        output.adjustmentData = PHAdjustmentData(formatIdentifier:identifier,formatVersion:"1",data:Data([UInt8(choice.selectedSegmentIndex)]))
        let size = base?.size ?? result.size
        DispatchQueue.global(qos:.userInitiated).async {
            let format = UIGraphicsImageRendererFormat()
            format.scale = 1
            format.opaque = true
            let print = UIGraphicsImageRenderer(size:size,format:format).image { context in
                context.cgContext.interpolationQuality = .none
                result.draw(in:CGRect(origin:.zero,size:size))
            }
            do {
                guard let jpeg = print.jpegData(compressionQuality:0.99) else { throw CocoaError(.fileWriteUnknown) }
                try jpeg.write(to:output.renderedContentURL)
                DispatchQueue.main.async {completionHandler(output)}
            } catch {DispatchQueue.main.async {completionHandler(nil)}}
        }
    }
    var shouldShowCancelConfirmation: Bool {false}
    func cancelContentEditing() {base = nil; input = nil; preview.image = nil}
}
