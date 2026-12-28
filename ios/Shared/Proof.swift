import SwiftUI

extension PrintStore {
    static func framed(_ square: UIImage, caption: String) -> UIImage {
        DarkroomEngine.renderFramed(
            square,
            frame: .instant,
            caption: caption,
            processName: DarkroomProcess.natural.name,
            exposureLabel: DarkroomRecipe.default.exposureLabel
        )
    }
}

struct Proof: View {
    let image: UIImage
    var initialRecipe: DarkroomRecipe = .default
    var initialFrame: PrintFrame = .instant
    var initialCaption: String = ""
    var onDevelop: (UIImage, DarkroomRecipe, PrintFrame, String) -> Void

    @State private var recipe: DarkroomRecipe
    @State private var frame: PrintFrame
    @State private var caption: String
    @State private var fit = false
    @State private var shift = CGSize.zero
    @State private var dragTranslation = CGSize.zero
    @State private var zoom: CGFloat = 1.0
    @State private var pinchScale: CGFloat = 1.0
    @State private var quarterTurns = 0

    @State private var basePreview: UIImage?
    @State private var processedPreview: UIImage?
    @State private var isComparing = false
    @State private var isDeveloping = false
    @State private var selectedTab = 0 // 0 = Chemistry, 1 = Enlarger, 2 = Easel
    @FocusState private var captionFocused: Bool

    init(
        image: UIImage,
        initialRecipe: DarkroomRecipe = .default,
        initialFrame: PrintFrame = .instant,
        initialCaption: String = "",
        save: @escaping (UIImage) -> Void
    ) {
        self.image = image
        self.initialRecipe = initialRecipe
        self.initialFrame = initialFrame
        self.initialCaption = initialCaption
        self.onDevelop = { img, _, _, _ in save(img) }
        _recipe = State(initialValue: initialRecipe)
        _frame = State(initialValue: initialFrame)
        _caption = State(initialValue: initialCaption)
    }

    init(
        image: UIImage,
        initialRecipe: DarkroomRecipe = .default,
        initialFrame: PrintFrame = .instant,
        initialCaption: String = "",
        onDevelop: @escaping (UIImage, DarkroomRecipe, PrintFrame, String) -> Void
    ) {
        self.image = image
        self.initialRecipe = initialRecipe
        self.initialFrame = initialFrame
        self.initialCaption = initialCaption
        self.onDevelop = onDevelop
        _recipe = State(initialValue: initialRecipe)
        _frame = State(initialValue: initialFrame)
        _caption = State(initialValue: initialCaption)
    }

    private var activeZoom: CGFloat {
        min(3.0, max(1.0, zoom * pinchScale))
    }

    private func clampShift(_ candidate: CGSize, side: CGFloat, sourceSize: CGSize) -> CGSize {
        guard side > 0, sourceSize.width > 0, sourceSize.height > 0 else { return .zero }
        let turns = ((quarterTurns % 4) + 4) % 4
        let swapped = turns == 1 || turns == 3
        let effW = swapped ? sourceSize.height : sourceSize.width
        let effH = swapped ? sourceSize.width : sourceSize.height
        let baseScale = side / max(1, fit ? max(effW, effH) : min(effW, effH))
        let scale = baseScale * activeZoom
        let limitX = max(0, (effW * scale - side) / (2 * side))
        let limitY = max(0, (effH * scale - side) / (2 * side))
        return CGSize(
            width: min(limitX, max(-limitX, candidate.width)),
            height: min(limitY, max(-limitY, candidate.height))
        )
    }

    private func downsampleForPreview(_ src: UIImage, maxSide: CGFloat = 640) -> UIImage {
        let longest = max(src.size.width, src.size.height)
        guard longest > maxSide, longest > 0 else { return src }
        let ratio = maxSide / longest
        let target = CGSize(
            width: max(1, (src.size.width * ratio).rounded()),
            height: max(1, (src.size.height * ratio).rounded())
        )
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        return UIGraphicsImageRenderer(size: target, format: format).image { _ in
            src.draw(in: CGRect(origin: .zero, size: target))
        }
    }

    private var readoutLine: String {
        var parts = [
            recipe.process.shortCode,
            recipe.exposureLabel,
            recipe.contrastLabel,
            String(format: "%.1f×", activeZoom)
        ]
        let deg = ((quarterTurns % 4) + 4) % 4 * 90
        if deg != 0 { parts.append("\(deg)°") }
        return parts.joined(separator: " · ")
    }

    private var cardBackground: Color {
        switch frame {
        case .instant: return Color(red: 0.985, green: 0.975, blue: 0.955)
        case .film: return Color(red: 0.085, green: 0.078, blue: 0.072)
        case .mat: return Color(red: 0.955, green: 0.935, blue: 0.895)
        case .borderless: return .clear
        }
    }

    var body: some View {
        VStack(spacing: 18) {
            // WYSIWYG Easel Print Card
            VStack(spacing: 0) {
                if frame == .film {
                    filmStrip(left: "SCOTTY 400", right: "24A")
                }

                GeometryReader { geo in
                    let side = geo.size.width
                    let display = isComparing ? (basePreview ?? image) : (processedPreview ?? basePreview ?? image)
                    let srcSize = display.size
                    let turns = ((quarterTurns % 4) + 4) % 4
                    let swapped = turns == 1 || turns == 3
                    let effW = swapped ? srcSize.height : srcSize.width
                    let effH = swapped ? srcSize.width : srcSize.height
                    let baseScale = side / max(1, fit ? max(effW, effH) : min(effW, effH))
                    let scale = baseScale * activeZoom
                    let combinedShift = CGSize(
                        width: shift.width + (side > 0 ? dragTranslation.width / side : 0),
                        height: shift.height + (side > 0 ? dragTranslation.height / side : 0)
                    )
                    let clamped = clampShift(combinedShift, side: side, sourceSize: srcSize)

                    ZStack(alignment: .topLeading) {
                        Color(red: 0.055, green: 0.052, blue: 0.048)
                        Image(uiImage: display)
                            .resizable()
                            .interpolation(recipe.process == .eink && !isComparing ? .none : .high)
                            .frame(width: srcSize.width * scale, height: srcSize.height * scale)
                            .rotationEffect(.degrees(Double(turns * 90)))
                            .offset(x: clamped.width * side, y: clamped.height * side)
                            .frame(width: side, height: side)
                            .clipped()

                        if isComparing {
                            Text("ORIGINAL")
                                .font(.system(size: 10, weight: .bold, design: .monospaced))
                                .tracking(1.4)
                                .foregroundStyle(Color(red: 0.79, green: 0.64, blue: 0.37))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(Color.black.opacity(0.82), in: RoundedRectangle(cornerRadius: 4))
                                .padding(10)
                        }
                    }
                    .frame(width: side, height: side)
                    .clipped()
                    .contentShape(Rectangle())
                    .gesture(
                        DragGesture(minimumDistance: 4)
                            .onChanged { value in
                                dragTranslation = value.translation
                            }
                            .onEnded { value in
                                let finalCandidate = CGSize(
                                    width: shift.width + (side > 0 ? value.translation.width / side : 0),
                                    height: shift.height + (side > 0 ? value.translation.height / side : 0)
                                )
                                shift = clampShift(finalCandidate, side: side, sourceSize: srcSize)
                                dragTranslation = .zero
                            }
                    )
                    .simultaneousGesture(
                        MagnificationGesture()
                            .onChanged { value in
                                pinchScale = value
                            }
                            .onEnded { value in
                                zoom = min(3.0, max(1.0, zoom * value))
                                pinchScale = 1.0
                                shift = clampShift(shift, side: side, sourceSize: srcSize)
                            }
                    )
                }
                .aspectRatio(1, contentMode: .fit)
                .padding(.horizontal, frame == .borderless ? 0 : (frame == .mat ? 24 : 16))
                .padding(.top, frame == .borderless ? 0 : (frame == .film ? 2 : (frame == .mat ? 22 : 16)))
                .overlay {
                    if frame == .film {
                        Rectangle()
                            .stroke(Color(red: 0.94, green: 0.76, blue: 0.46).opacity(0.32), lineWidth: 1)
                            .padding(.horizontal, 16)
                            .padding(.top, 2)
                    } else if frame == .mat {
                        Rectangle()
                            .stroke(Color(red: 0.23, green: 0.18, blue: 0.13).opacity(0.22), lineWidth: 1)
                            .padding(.horizontal, 24)
                            .padding(.top, 22)
                    }
                }

                if frame != .borderless {
                    VStack(spacing: 2) {
                        TextField("Add a caption", text: $caption)
                            .font(captionFont)
                            .foregroundStyle(frame == .film ? Color(red: 0.90, green: 0.78, blue: 0.54) : Color(red: 0.16, green: 0.15, blue: 0.14))
                            .multilineTextAlignment(.center)
                            .lineLimit(1)
                            .minimumScaleFactor(0.55)
                            .focused($captionFocused)
                            .submitLabel(.done)
                            .onSubmit { captionFocused = false }
                            .onChange(of: caption) {
                                if caption.count > 36 {
                                    caption = String(caption.prefix(36))
                                }
                            }
                            .padding(.horizontal, 12)
                        if frame == .mat {
                            Text("\(recipe.process.name.uppercased()) · \(recipe.exposureLabel)")
                                .font(.system(size: 10, weight: .medium, design: .monospaced))
                                .foregroundStyle(Color(red: 0.48, green: 0.45, blue: 0.42))
                        }
                    }
                    .frame(height: frame == .film ? 44 : 62)
                }

                if frame == .film {
                    filmStrip(left: "SAFETY FILM", right: "▶ 25")
                }
            }
            .background(cardBackground)
            .clipShape(RoundedRectangle(cornerRadius: 3))
            .shadow(color: .black.opacity(0.55), radius: 22, y: 12)

            // Readout + Hold-to-Compare
            HStack {
                Text(readoutLine)
                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                    .foregroundStyle(Color(red: 0.66, green: 0.62, blue: 0.56))
                    .lineLimit(1)
                Spacer()
                Text("Compare")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(isComparing ? Color(red: 0.79, green: 0.64, blue: 0.37) : .white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(
                        isComparing ? Color(red: 0.79, green: 0.64, blue: 0.37).opacity(0.18) : Color(white: 0.14),
                        in: Capsule()
                    )
                    .overlay(Capsule().stroke(isComparing ? Color(red: 0.79, green: 0.64, blue: 0.37) : Color.white.opacity(0.12), lineWidth: 1))
                    .gesture(
                        DragGesture(minimumDistance: 0)
                            .onChanged { _ in isComparing = true }
                            .onEnded { _ in isComparing = false }
                    )
                    .accessibilityAddTraits(.isButton)
                    .accessibilityLabel("Hold to compare original photo")
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 7)
            .background(Color(red: 0.11, green: 0.10, blue: 0.095), in: Capsule())
            .overlay(Capsule().stroke(Color.white.opacity(0.09), lineWidth: 1))

            // Darkroom Console Deck
            VStack(spacing: 14) {
                Picker("Darkroom tool", selection: $selectedTab) {
                    Text("Chemistry").tag(0)
                    Text("Enlarger").tag(1)
                    Text("Easel").tag(2)
                }
                .pickerStyle(.segmented)

                if selectedTab == 0 {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(DarkroomProcess.allCases) { proc in
                                Button {
                                    recipe.process = proc
                                } label: {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(proc.name)
                                            .font(.subheadline.weight(.semibold))
                                            .foregroundStyle(.white)
                                        Text(proc.note)
                                            .font(.system(size: 10, design: .monospaced))
                                            .foregroundStyle(Color(red: 0.65, green: 0.61, blue: 0.56))
                                    }
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 10)
                                    .background(
                                        recipe.process == proc
                                            ? Color(red: 0.85, green: 0.35, blue: 0.19).opacity(0.2)
                                            : Color(red: 0.08, green: 0.075, blue: 0.07),
                                        in: RoundedRectangle(cornerRadius: 10)
                                    )
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 10)
                                            .stroke(
                                                recipe.process == proc
                                                    ? Color(red: 0.85, green: 0.35, blue: 0.19)
                                                    : Color.white.opacity(0.1),
                                                lineWidth: 1
                                            )
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.vertical, 2)
                    }
                } else if selectedTab == 1 {
                    VStack(spacing: 10) {
                        HStack {
                            Text("ENLARGER HEAD")
                                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                                .foregroundStyle(.secondary)
                            Spacer()
                            Button("Reset") {
                                let keepProcess = recipe.process
                                recipe = .default
                                recipe.process = keepProcess
                            }
                            .font(.caption.weight(.medium))
                            .foregroundStyle(Color(red: 0.79, green: 0.64, blue: 0.37))
                        }
                        dialRow("Exposure", value: $recipe.exposure, range: -2...2, step: 0.1, readout: recipe.exposureLabel)
                        dialRow("Contrast", value: $recipe.contrast, range: 0...5, step: 0.25, readout: recipe.contrastLabel)
                        dialRow("Highlights", value: $recipe.highlights, range: -100...100, step: 1, readout: signedString(recipe.highlights))
                        dialRow("Shadows", value: $recipe.shadows, range: -100...100, step: 1, readout: signedString(recipe.shadows))
                        dialRow("Warmth", value: $recipe.warmth, range: -100...100, step: 1, readout: signedString(recipe.warmth))
                        dialRow("Grain", value: $recipe.grain, range: 0...100, step: 1, readout: "\(Int(recipe.grain))")
                        dialRow("Vignette", value: $recipe.vignette, range: 0...100, step: 1, readout: "\(Int(recipe.vignette))")
                    }
                } else {
                    VStack(spacing: 12) {
                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                            ForEach(PrintFrame.allCases) { option in
                                Button {
                                    frame = option
                                } label: {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(option.name)
                                            .font(.subheadline.weight(.semibold))
                                            .foregroundStyle(.white)
                                        Text(option.detail)
                                            .font(.system(size: 10, design: .monospaced))
                                            .foregroundStyle(.secondary)
                                    }
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 9)
                                    .background(
                                        frame == option
                                            ? Color(red: 0.85, green: 0.35, blue: 0.19).opacity(0.2)
                                            : Color(red: 0.08, green: 0.075, blue: 0.07),
                                        in: RoundedRectangle(cornerRadius: 10)
                                    )
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 10)
                                            .stroke(
                                                frame == option
                                                    ? Color(red: 0.85, green: 0.35, blue: 0.19)
                                                    : Color.white.opacity(0.1),
                                                lineWidth: 1
                                            )
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }

                        dialRow(
                            "Zoom",
                            value: Binding(
                                get: { Double(zoom) },
                                set: { zoom = CGFloat($0) }
                            ),
                            range: 1...3,
                            step: 0.05,
                            readout: String(format: "%.1f×", zoom)
                        )

                        HStack(spacing: 10) {
                            Button {
                                fit.toggle()
                                shift = .zero
                                zoom = 1.0
                            } label: {
                                Text(fit ? "Fill frame" : "Fit whole photo")
                                    .frame(maxWidth: .infinity, minHeight: 38)
                            }
                            .buttonStyle(.bordered)
                            .tint(.white)

                            Button {
                                quarterTurns = (quarterTurns + 1) % 4
                                shift = .zero
                            } label: {
                                Label("Rotate 90°", systemImage: "rotate.right")
                                    .frame(maxWidth: .infinity, minHeight: 38)
                            }
                            .buttonStyle(.bordered)
                            .tint(.white)
                        }
                    }
                }

                // Develop CTA
                Button {
                    develop()
                } label: {
                    HStack(spacing: 9) {
                        if isDeveloping {
                            ProgressView().tint(.white)
                        } else {
                            Circle().fill(Color(red: 1.0, green: 0.95, blue: 0.90)).frame(width: 10, height: 10)
                        }
                        Text(isDeveloping ? "Developing…" : "Develop print")
                            .fontWeight(.semibold)
                    }
                    .frame(maxWidth: .infinity, minHeight: 48)
                }
                .buttonStyle(.borderedProminent)
                .buttonBorderShape(.capsule)
                .tint(Color(red: 0.85, green: 0.35, blue: 0.19))
                .disabled(isDeveloping)
            }
            .padding(14)
            .background(Color(red: 0.11, green: 0.10, blue: 0.095), in: RoundedRectangle(cornerRadius: 16))
            .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.white.opacity(0.1), lineWidth: 1))
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 14)
        .task(id: ObjectIdentifier(image)) {
            let preview = downsampleForPreview(image, maxSide: 640)
            basePreview = preview
            let initial = recipe
            processedPreview = await Task.detached(priority: .userInitiated) {
                DarkroomEngine.process(preview, recipe: initial)
            }.value
        }
        .task(id: recipe) {
            guard let base = basePreview else { return }
            let targetRecipe = recipe
            let rendered = await Task.detached(priority: .userInitiated) {
                DarkroomEngine.process(base, recipe: targetRecipe)
            }.value
            guard !Task.isCancelled else { return }
            processedPreview = rendered
        }
    }

    private var captionFont: Font {
        switch frame {
        case .film:
            return .system(size: 16, weight: .semibold, design: .monospaced)
        case .mat:
            return .custom("Georgia-Italic", size: 20)
        default:
            return .custom("BradleyHandITCTT-Bold", size: 23)
        }
    }

    @ViewBuilder
    private func filmStrip(left: String, right: String) -> some View {
        HStack(spacing: 8) {
            Text(left)
                .font(.system(size: 9, weight: .semibold, design: .monospaced))
                .foregroundStyle(Color(red: 0.81, green: 0.61, blue: 0.30))
            HStack(spacing: 8) {
                ForEach(0..<6, id: \.self) { _ in
                    RoundedRectangle(cornerRadius: 2)
                        .fill(Color(red: 0.96, green: 0.93, blue: 0.88).opacity(0.84))
                        .frame(width: 14, height: 10)
                }
            }
            .frame(maxWidth: .infinity)
            Text(right)
                .font(.system(size: 9, weight: .semibold, design: .monospaced))
                .foregroundStyle(Color(red: 0.81, green: 0.61, blue: 0.30))
        }
        .padding(.horizontal, 16)
        .frame(height: 24)
    }

    @ViewBuilder
    private func dialRow(
        _ title: String,
        value: Binding<Double>,
        range: ClosedRange<Double>,
        step: Double,
        readout: String
    ) -> some View {
        VStack(spacing: 2) {
            HStack {
                Text(title)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                Text(readout)
                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                    .foregroundStyle(.white)
            }
            Slider(value: value, in: range, step: step)
                .tint(Color(red: 0.85, green: 0.35, blue: 0.19))
        }
    }

    private func signedString(_ val: Double) -> String {
        let n = Int(val.rounded())
        return n > 0 ? "+\(n)" : "\(n)"
    }

    private func develop() {
        captionFocused = false
        isDeveloping = true
        let src = image
        let chosenFit = fit
        let chosenShift = shift
        let chosenZoom = zoom
        let chosenTurns = quarterTurns
        let chosenRecipe = recipe
        let chosenFrame = frame
        let chosenCaption = caption

        Task.detached(priority: .userInitiated) {
            let cropped = PrintStore.square(
                src,
                fit: chosenFit,
                shift: chosenShift,
                zoom: chosenZoom,
                quarterTurns: chosenTurns
            )
            let processed = DarkroomEngine.process(cropped, recipe: chosenRecipe)
            let framed = DarkroomEngine.renderFramed(
                processed,
                frame: chosenFrame,
                caption: chosenCaption,
                processName: chosenRecipe.process.name,
                exposureLabel: chosenRecipe.exposureLabel
            )
            await MainActor.run {
                isDeveloping = false
                onDevelop(framed, chosenRecipe, chosenFrame, chosenCaption)
            }
        }
    }
}
