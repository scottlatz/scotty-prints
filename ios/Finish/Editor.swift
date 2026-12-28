import PhotosUI
import UIKit

final class Editor: UIViewController, PHContentEditingController {
    private struct Look {
        let title: String
        let process: DarkroomProcess?
        let monoEink: Bool
    }

    private let looks: [Look] = [
        Look(title: "Tri-X", process: .silver, monoEink: false),
        Look(title: "Warm", process: .warmtone, monoEink: false),
        Look(title: "Portra", process: .portra, monoEink: false),
        Look(title: "Sepia", process: .sepia, monoEink: false),
        Look(title: "Cyan", process: .cyanotype, monoEink: false),
        Look(title: "4-Ink", process: .eink, monoEink: false),
        Look(title: "Mono", process: nil, monoEink: true),
    ]

    private let preview = UIImageView()
    private let choice: UISegmentedControl
    private let note = UILabel()
    private let spinner = UIActivityIndicatorView(style: .medium)
    private var input: PHContentEditingInput?
    private var base: UIImage?
    private var renderGeneration = 0
    private let identifier = "xyz.latz.LittlePrint.ink"

    override init(nibName nibNameOrNil: String?, bundle nibBundleOrNil: Bundle?) {
        self.choice = UISegmentedControl(items: looks.map(\.title))
        super.init(nibName: nibNameOrNil, bundle: nibBundleOrNil)
    }

    required init?(coder: NSCoder) {
        self.choice = UISegmentedControl(items: looks.map(\.title))
        super.init(coder: coder)
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        overrideUserInterfaceStyle = .dark
        view.backgroundColor = UIColor(red: 0.075, green: 0.070, blue: 0.067, alpha: 1)

        preview.contentMode = .scaleAspectFit
        preview.setContentCompressionResistancePriority(.defaultLow, for: .vertical)

        choice.selectedSegmentIndex = 0
        choice.apportionsSegmentWidthsByContent = true
        choice.addTarget(self, action: #selector(refresh), for: .valueChanged)

        spinner.color = UIColor(red: 0.79, green: 0.64, blue: 0.37, alpha: 1)
        spinner.hidesWhenStopped = true

        note.text = "Applies a darkroom finish in Photos. Duplicate first to keep a separate clean copy."
        note.numberOfLines = 0
        note.font = .preferredFont(forTextStyle: .footnote)
        note.textColor = UIColor(white: 0.68, alpha: 1)

        let stack = UIStackView(arrangedSubviews: [preview, choice, note])
        stack.axis = .vertical
        stack.spacing = 16
        view.addSubview(stack)
        view.addSubview(spinner)
        stack.translatesAutoresizingMaskIntoConstraints = false
        spinner.translatesAutoresizingMaskIntoConstraints = false
        let safe = view.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: safe.leadingAnchor, constant: 20),
            stack.trailingAnchor.constraint(equalTo: safe.trailingAnchor, constant: -20),
            stack.topAnchor.constraint(equalTo: safe.topAnchor, constant: 12),
            stack.bottomAnchor.constraint(equalTo: safe.bottomAnchor, constant: -16),
            spinner.centerXAnchor.constraint(equalTo: preview.centerXAnchor),
            spinner.centerYAnchor.constraint(equalTo: preview.centerYAnchor),
        ])
    }

    func canHandle(_ adjustmentData: PHAdjustmentData) -> Bool {
        adjustmentData.formatIdentifier == identifier
            && (adjustmentData.formatVersion == "1" || adjustmentData.formatVersion == "2")
            && adjustmentData.data.count == 1
    }

    func startContentEditing(with contentEditingInput: PHContentEditingInput, placeholderImage: UIImage) {
        loadViewIfNeeded()
        input = contentEditingInput
        if let adjustment = contentEditingInput.adjustmentData, canHandle(adjustment), let raw = adjustment.data.first {
            if adjustment.formatVersion == "1" {
                // Backward compatibility: v1 stored 0 = Four inks, 1 = Mono
                choice.selectedSegmentIndex = raw == 1 ? 6 : 5
            } else if Int(raw) < looks.count {
                choice.selectedSegmentIndex = Int(raw)
            }
        }
        base = contentEditingInput.fullSizeImageURL.flatMap { Ink.read($0, limit: 1600) } ?? contentEditingInput.displaySizeImage
        refresh()
    }

    @objc private func refresh() {
        guard let source = base else {
            preview.image = nil
            note.text = "Unable to load this image. Cancel and try a local photo."
            return
        }
        let idx = max(0, min(looks.count - 1, choice.selectedSegmentIndex))
        let look = looks[idx]
        let isPixelated = look.monoEink || look.process == .eink
        preview.layer.magnificationFilter = isPixelated ? .nearest : .linear

        renderGeneration += 1
        let gen = renderGeneration
        spinner.startAnimating()

        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let rendered: UIImage?
            if look.monoEink {
                rendered = Ink.render(source, mono: true)
            } else if let process = look.process {
                var recipe = DarkroomRecipe.default
                recipe.process = process
                rendered = DarkroomEngine.process(source, recipe: recipe)
            } else {
                rendered = source
            }
            DispatchQueue.main.async {
                guard let self, self.renderGeneration == gen else { return }
                self.spinner.stopAnimating()
                self.preview.image = rendered
                if rendered == nil {
                    self.note.text = "Unable to render this look. Cancel and try a local photo."
                }
            }
        }
    }

    func finishContentEditing(completionHandler: @escaping (PHContentEditingOutput?) -> Void) {
        guard let input, let result = preview.image else {
            completionHandler(nil)
            return
        }
        let selectedIndex = max(0, min(looks.count - 1, choice.selectedSegmentIndex))
        let look = looks[selectedIndex]
        let isPixelated = look.monoEink || look.process == .eink
        let output = PHContentEditingOutput(contentEditingInput: input)
        output.adjustmentData = PHAdjustmentData(
            formatIdentifier: identifier,
            formatVersion: "2",
            data: Data([UInt8(selectedIndex)])
        )
        let size = base?.size ?? result.size
        DispatchQueue.global(qos: .userInitiated).async {
            let format = UIGraphicsImageRendererFormat()
            format.scale = 1
            format.opaque = true
            let rendered = UIGraphicsImageRenderer(size: size, format: format).image { context in
                context.cgContext.interpolationQuality = isPixelated ? .none : .high
                result.draw(in: CGRect(origin: .zero, size: size))
            }
            do {
                guard let jpeg = rendered.jpegData(compressionQuality: 0.99) else {
                    throw CocoaError(.fileWriteUnknown)
                }
                try jpeg.write(to: output.renderedContentURL)
                DispatchQueue.main.async { completionHandler(output) }
            } catch {
                DispatchQueue.main.async { completionHandler(nil) }
            }
        }
    }

    var shouldShowCancelConfirmation: Bool { false }
    func cancelContentEditing() {
        renderGeneration += 1
        base = nil
        input = nil
        preview.image = nil
    }
}
