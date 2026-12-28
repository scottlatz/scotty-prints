import SwiftUI
import PhotosUI

@main
struct LittlePrint: App {
    var body: some Scene {
        WindowGroup {
            Studio()
                .preferredColorScheme(.dark)
                .tint(Color(red: 0.85, green: 0.35, blue: 0.19))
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
                    .background(Color(red: 0.11, green: 0.10, blue: 0.095), in: RoundedRectangle(cornerRadius: 10))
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
                    .foregroundStyle(Color(red: 0.79, green: 0.64, blue: 0.37))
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
    @Environment(\.scenePhase) private var phase
    @Environment(\.accessibilityReduceMotion) private var reduced
    @StateObject private var reader = Reader()

    @State private var item: PhotosPickerItem?
    @State private var photo: UIImage?
    @State private var saved: [URL] = []
    @State private var demoPrint: UIImage?
    @State private var safelight = false

    @State private var activeRecipe: DarkroomRecipe = .default
    @State private var activeFrame: PrintFrame = .instant
    @State private var activeCaption = ""

    @State private var result: UIImage?
    @State private var resultURL: URL?
    @State private var resultFrame: PrintFrame = .instant
    @State private var sourcePhotoForEdit: UIImage?

    @State private var problem: String?
    @State private var hardware = false
    @State private var confirmProbe = false
    @State private var deletion: URL?
    @State private var loading = false
    @State private var gallery = false

    @State private var selectedProofProfile: RFIDFrameProfile = RFIDFrameProfile.catalog[0]
    @State private var simulationColor: UIImage?
    @State private var simulationMono: UIImage?
    @State private var proofMono = false
    @State private var showingInk = false

    @State private var showingTransfer = false
    @State private var autoDetectFrame = true
    @State private var transferProfile: RFIDFrameProfile = RFIDFrameProfile.catalog[0]
    @State private var transferPreview: UIImage?
    @State private var developed = false

    private var backdrop: Color {
        safelight
            ? Color(red: 0.098, green: 0.047, blue: 0.039)
            : Color(red: 0.075, green: 0.070, blue: 0.067)
    }

    private func reload() {
        do {
            saved = try PrintStore.all()
        } catch {
            problem = "Can’t access saved prints. Check the shared App Group."
        }
    }

    private func saveDeveloped(
        _ image: UIImage,
        recipe: DarkroomRecipe,
        frame: PrintFrame,
        caption: String
    ) {
        do {
            let url = try PrintStore.save(image)
            developed = false
            sourcePhotoForEdit = photo
            activeRecipe = recipe
            activeFrame = frame
            activeCaption = caption
            result = image
            resultURL = url
            resultFrame = frame
            photo = nil
            item = nil
            reload()
        } catch {
            problem = "Couldn’t save. Check storage and App Groups."
        }
    }

    private func openEinkProof(for image: UIImage, frame: PrintFrame) {
        proofMono = false
        showingInk = true
        renderProofImages(for: image, frame: frame, profile: selectedProofProfile)
    }

    private func renderProofImages(for image: UIImage, frame: PrintFrame, profile: RFIDFrameProfile) {
        simulationColor = nil
        simulationMono = nil
        Task.detached(priority: .userInitiated) {
            let square = DarkroomEngine.innerSquare(from: image, frame: frame) ?? image
            let colorImg = Ink.dither(square, width: profile.width, height: profile.height, palette: profile.palette)?.preview
            let monoImg = Ink.dither(square, width: profile.width, height: profile.height, palette: .bw)?.preview
            await MainActor.run {
                simulationColor = colorImg
                simulationMono = monoImg
            }
        }
    }

    private func renderTransferPreview(for image: UIImage, frame: PrintFrame, profile: RFIDFrameProfile) {
        transferPreview = nil
        Task.detached(priority: .userInitiated) {
            let square = DarkroomEngine.innerSquare(from: image, frame: frame) ?? image
            let preview = Ink.dither(square, width: profile.width, height: profile.height, palette: profile.palette)?.preview
            await MainActor.run {
                transferPreview = preview
            }
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                if let photo {
                    Proof(
                        image: photo,
                        initialRecipe: activeRecipe,
                        initialFrame: activeFrame,
                        initialCaption: activeCaption,
                        onDevelop: saveDeveloped
                    )
                    .id(ObjectIdentifier(photo))
                } else if let result {
                    VStack(spacing: 18) {
                        Image(uiImage: result)
                            .resizable()
                            .scaledToFit()
                            .clipShape(RoundedRectangle(cornerRadius: 3))
                            .shadow(color: .black.opacity(0.6), radius: 22, y: 12)
                            .rotationEffect(.degrees(-1.5))
                            .opacity(developed ? 1 : 0.1)
                            .onAppear {
                                withAnimation(.easeOut(duration: reduced ? 0 : 1.35)) {
                                    developed = true
                                }
                            }

                        Button {
                            showingTransfer = true
                            renderTransferPreview(for: result, frame: resultFrame, profile: transferProfile)
                        } label: {
                            Label("Send to RFID frame", systemImage: "wave.3.right")
                                .frame(maxWidth: .infinity, minHeight: 46)
                        }
                        .buttonStyle(.borderedProminent)
                        .buttonBorderShape(.capsule)
                        .tint(Color(red: 0.85, green: 0.35, blue: 0.19))

                        if let resultURL {
                            ShareLink(
                                item: resultURL,
                                preview: SharePreview("Scotty Prints", image: Image(uiImage: result))
                            ) {
                                Label("Share print", systemImage: "square.and.arrow.up")
                                    .frame(maxWidth: .infinity, minHeight: 46)
                            }
                            .buttonStyle(.bordered)
                            .buttonBorderShape(.capsule)
                            .tint(.white)
                        } else {
                            ShareLink(
                                item: Image(uiImage: result),
                                preview: SharePreview("Scotty Prints", image: Image(uiImage: result))
                            ) {
                                Label("Share print", systemImage: "square.and.arrow.up")
                                    .frame(maxWidth: .infinity, minHeight: 46)
                            }
                            .buttonStyle(.bordered)
                            .buttonBorderShape(.capsule)
                            .tint(.white)
                        }

                        HStack(spacing: 12) {
                            if sourcePhotoForEdit != nil {
                                Button("Edit in darkroom") {
                                    photo = sourcePhotoForEdit
                                    self.result = nil
                                }
                                .buttonStyle(.bordered)
                                .tint(.white)
                            }
                            Button("E-ink proof") {
                                openEinkProof(for: result, frame: resultFrame)
                            }
                            .buttonStyle(.bordered)
                            .tint(.white)
                        }

                        PhotosPicker(selection: $item, matching: .images) {
                            Label("New print", systemImage: "photo")
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(.secondary)
                        }
                        .padding(.top, 4)
                    }
                    .padding(26)
                } else if gallery {
                    VStack(alignment: .leading, spacing: 18) {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Contact sheet")
                                    .font(.title2.bold())
                                Text(saved.count == 1 ? "1 saved print" : "\(saved.count) saved prints")
                                    .font(.system(size: 11, design: .monospaced))
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                        }

                        if saved.isEmpty {
                            Text("No prints on this contact sheet yet.")
                                .foregroundStyle(.secondary)
                                .frame(maxWidth: .infinity, alignment: .center)
                                .padding(.vertical, 60)
                        } else {
                            LazyVGrid(columns: [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)], spacing: 18) {
                                ForEach(Array(saved.enumerated()), id: \.element) { idx, url in
                                    let frameNum = String(format: "%02d", saved.count - idx)
                                    ContactSheetCell(
                                        url: url,
                                        frameNumber: frameNum,
                                        onOpen: {
                                            Task.detached(priority: .userInitiated) {
                                                let loaded = UIImage(contentsOfFile: url.path)
                                                await MainActor.run {
                                                    if let loaded {
                                                        sourcePhotoForEdit = nil
                                                        result = loaded
                                                        resultURL = url
                                                        resultFrame = loaded.size.width == loaded.size.height ? .borderless : .instant
                                                        developed = true
                                                        gallery = false
                                                    } else {
                                                        problem = "Couldn’t open saved print."
                                                    }
                                                }
                                            }
                                        },
                                        onDelete: { deletion = url }
                                    )
                                }
                            }
                        }
                    }
                    .padding(20)
                } else {
                    VStack(spacing: 28) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 3)
                                .fill(Color(red: 0.14, green: 0.13, blue: 0.12))
                                .aspectRatio(1200.0 / 1380.0, contentMode: .fit)
                                .rotationEffect(.degrees(6))
                                .offset(x: 10, y: 6)
                                .shadow(color: .black.opacity(0.45), radius: 16, y: 8)

                            if let demoPrint {
                                Image(uiImage: demoPrint)
                                    .resizable()
                                    .scaledToFit()
                                    .clipShape(RoundedRectangle(cornerRadius: 3))
                                    .rotationEffect(.degrees(-4))
                                    .shadow(color: .black.opacity(0.6), radius: 22, y: 12)
                            } else {
                                RoundedRectangle(cornerRadius: 3)
                                    .fill(Color(red: 0.18, green: 0.16, blue: 0.15))
                                    .aspectRatio(1200.0 / 1380.0, contentMode: .fit)
                                    .rotationEffect(.degrees(-4))
                                    .overlay(ProgressView())
                            }
                        }
                        .padding(.horizontal, 34)

                        VStack(spacing: 12) {
                            Text("Load a digital negative, dial chemistry and exposure, then develop an archival print or tap an RFID e-ink frame.")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                                .padding(.horizontal, 12)

                            Button("Try sample photo") {
                                if let demo = UIImage(named: "coast.jpg") {
                                    activeRecipe = .default
                                    activeFrame = .instant
                                    activeCaption = "Pacific Coast"
                                    photo = demo
                                }
                            }
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(Color(red: 0.79, green: 0.64, blue: 0.37))
                        }
                    }
                    .padding(.vertical, 30)
                    .padding(.horizontal, 18)
                }
            }
            .background(backdrop.ignoresSafeArea())
            .safeAreaInset(edge: .bottom) {
                if photo == nil && result == nil && !gallery {
                    VStack(spacing: 10) {
                        if loading { ProgressView() }
                        PhotosPicker(selection: $item, matching: .images) {
                            Label("Choose a photo", systemImage: "photo")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.large)
                        .buttonBorderShape(.capsule)
                        .tint(.white)
                        .foregroundStyle(.black)
                    }
                    .padding()
                    .background(.ultraThinMaterial)
                }
            }
            .navigationTitle("Scotty Prints")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if photo != nil || result != nil || gallery {
                    ToolbarItem(placement: .topBarLeading) {
                        Button("Close") {
                            photo = nil
                            item = nil
                            result = nil
                            resultURL = nil
                            sourcePhotoForEdit = nil
                            gallery = false
                        }
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    HStack(spacing: 4) {
                        Button {
                            safelight.toggle()
                        } label: {
                            Image(systemName: safelight ? "lightbulb.fill" : "lightbulb")
                                .foregroundStyle(safelight ? Color(red: 0.90, green: 0.30, blue: 0.16) : .primary)
                        }
                        .accessibilityLabel(safelight ? "Disable safelight mode" : "Enable safelight mode")

                        Menu {
                            Button("Contact sheet") {
                                gallery = true
                                photo = nil
                                item = nil
                                result = nil
                                resultURL = nil
                                reload()
                            }
                            Button("RFID Frames & Diagnostics") {
                                hardware = true
                            }
                        } label: {
                            Image(systemName: "ellipsis.circle")
                        }
                    }
                }
            }
            .sheet(isPresented: $showingTransfer) {
                NavigationStack {
                    ScrollView {
                        VStack(spacing: 18) {
                            Toggle("Auto-detect frame on tap", isOn: $autoDetectFrame)
                                .tint(Color(red: 0.85, green: 0.35, blue: 0.19))

                            Picker("Frame profile", selection: $transferProfile) {
                                ForEach(RFIDFrameProfile.catalog) { profile in
                                    Text("\(profile.displayTitle) (\(profile.resolutionLabel) \(profile.palette.shortName))")
                                        .tag(profile)
                                }
                            }
                            .pickerStyle(.menu)
                            .onChange(of: transferProfile) {
                                if let result {
                                    renderTransferPreview(for: result, frame: resultFrame, profile: transferProfile)
                                }
                            }

                            if let transferPreview {
                                Image(uiImage: transferPreview)
                                    .interpolation(.none)
                                    .resizable()
                                    .scaledToFit()
                                    .frame(maxWidth: 260, maxHeight: 260)
                                    .padding(12)
                                    .background(Color(white: 0.08), in: RoundedRectangle(cornerRadius: 12))
                            } else {
                                ProgressView("Preparing panel dither…")
                                    .frame(height: 220)
                            }

                            Text(transferProfile.summaryLabel)
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)

                            if !autoDetectFrame && !transferProfile.supportsDirectWrite {
                                Text("This frame supports proofing and identification only. Extended color plane writing is not yet verified on hardware.")
                                    .font(.footnote)
                                    .foregroundStyle(Color(red: 0.90, green: 0.72, blue: 0.42))
                                    .multilineTextAlignment(.center)
                            }

                            if reader.busy {
                                VStack(spacing: 8) {
                                    ProgressView(value: reader.progress)
                                    Text(reader.stageText)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }

                            if let report = reader.message {
                                Text(report)
                                    .font(.system(.footnote, design: .monospaced))
                                    .foregroundStyle(reader.lastTransferSucceeded == true ? .green : .primary)
                                    .multilineTextAlignment(.center)
                                    .textSelection(.enabled)
                                    .padding(12)
                                    .frame(maxWidth: .infinity)
                                    .background(Color(white: 0.1), in: RoundedRectangle(cornerRadius: 10))
                            }

                            Button {
                                guard let result else { return }
                                let inner = DarkroomEngine.innerSquare(from: result, frame: resultFrame) ?? result
                                reader.sendPhoto(inner, preferredProfile: autoDetectFrame ? nil : transferProfile)
                            } label: {
                                Label("Tap frame to send", systemImage: "wave.3.right")
                                    .frame(maxWidth: .infinity, minHeight: 48)
                            }
                            .buttonStyle(.borderedProminent)
                            .buttonBorderShape(.capsule)
                            .tint(Color(red: 0.85, green: 0.35, blue: 0.19))
                            .disabled(reader.busy || (!autoDetectFrame && !transferProfile.supportsDirectWrite))

                            Text("Hold the top back of your iPhone over the frame antenna. Leave it still until the display refresh finishes (15–30 seconds for 4-color panels). Only the inner photo is sent — never the border or caption.")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                        }
                        .padding(20)
                    }
                    .navigationTitle("Send to RFID frame")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Done") { showingTransfer = false }
                        }
                    }
                }
                .presentationDetents([.large])
            }
            .sheet(isPresented: $showingInk) {
                NavigationStack {
                    VStack(spacing: 16) {
                        Picker("Frame", selection: $selectedProofProfile) {
                            ForEach(RFIDFrameProfile.catalog) { profile in
                                Text("\(profile.displayTitle) • \(profile.resolutionLabel)").tag(profile)
                            }
                        }
                        .pickerStyle(.menu)
                        .onChange(of: selectedProofProfile) {
                            if let result {
                                renderProofImages(for: result, frame: resultFrame, profile: selectedProofProfile)
                            }
                        }

                        Picker("Palette", selection: $proofMono) {
                            Text(selectedProofProfile.palette.shortName).tag(false)
                            Text("Mono").tag(true)
                        }
                        .pickerStyle(.segmented)

                        let activeSim = proofMono ? simulationMono : simulationColor
                        if let activeSim {
                            Image(uiImage: activeSim)
                                .interpolation(.none)
                                .resizable()
                                .scaledToFit()
                                .frame(maxWidth: 280, maxHeight: 280)
                                .padding(12)
                                .background(Color(white: 0.08), in: RoundedRectangle(cornerRadius: 12))
                        } else {
                            ProgressView("Rendering dither…")
                                .frame(width: 260, height: 260)
                        }

                        Text("\(selectedProofProfile.resolutionLabel) clamped serpentine dither proof (\(proofMono ? "B&W" : selectedProofProfile.palette.displayName)). Only the inner photo transfers over NFC.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .padding()
                    .navigationTitle("E-ink proof")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Done") { showingInk = false }
                        }
                    }
                }
                .presentationDetents([.medium, .large])
            }
            .sheet(isPresented: $hardware) {
                NavigationStack {
                    List {
                        Section("Identify & Diagnostics") {
                            Button("Identify any RFID frame") { reader.identifyAnyFrame() }
                                .disabled(reader.busy)
                            Button("Inspect NFC tag family") { reader.scan() }
                                .disabled(reader.busy)
                            Button("Check Fudan D1 only") { confirmProbe = true }
                                .disabled(reader.busy)
                                .alert("Check this magnet?", isPresented: $confirmProbe) {
                                    Button("Cancel", role: .cancel) {}
                                    Button("Run one query") { reader.scan(checkBoard: true) }
                                } message: {
                                    Text("Only use with your magnet. D1 reads configuration on compatible FMSC boards. No photo or refresh command will be sent.")
                                }
                        }

                        if let report = reader.message {
                            Section("Latest Result") {
                                Text(report)
                                    .font(.system(.footnote, design: .monospaced))
                                    .textSelection(.enabled)
                                ShareLink(item: report) {
                                    Label("Share report", systemImage: "square.and.arrow.up")
                                }
                            }
                        }

                        if let logText = reader.lastTransferLog {
                            Section("Last Transfer Log (Redacted)") {
                                Text(logText)
                                    .font(.system(.caption, design: .monospaced))
                                    .textSelection(.enabled)
                                ShareLink(item: logText) {
                                    Label("Share transfer log", systemImage: "square.and.arrow.up")
                                }
                            }
                        }

                        Section("Supported Families") {
                            ForEach(RFIDFrameProfile.catalog) { profile in
                                VStack(alignment: .leading, spacing: 2) {
                                    HStack {
                                        Text(profile.displayTitle).font(.subheadline.weight(.medium))
                                        Spacer()
                                        Text(profile.supportsDirectWrite ? "Write" : "Proof")
                                            .font(.system(size: 10, weight: .semibold, design: .monospaced))
                                            .foregroundStyle(profile.supportsDirectWrite ? .green : .secondary)
                                    }
                                    Text(profile.summaryLabel)
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                    .navigationTitle("RFID Frames")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Done") { hardware = false }
                        }
                    }
                }
                .presentationDetents([.medium, .large])
            }
            .task {
                if demoPrint == nil, let demo = UIImage(named: "coast.jpg") {
                    demoPrint = await Task.detached(priority: .utility) {
                        PrintStore.framed(
                            PrintStore.square(demo, fit: false, shift: .zero),
                            caption: "Pacific Coast"
                        )
                    }.value
                }
            }
            .task(id: item) {
                guard let item else {
                    loading = false
                    return
                }
                loading = true
                let data = try? await item.loadTransferable(type: Data.self)
                guard !Task.isCancelled else { return }
                loading = false
                if let data, let image = PrintStore.decode(data) {
                    activeRecipe = .default
                    activeFrame = .instant
                    activeCaption = ""
                    photo = image
                    result = nil
                    resultURL = nil
                    gallery = false
                } else {
                    problem = "Couldn’t open the photo. Try another image."
                }
            }
            .onAppear { reload() }
            .onChange(of: phase) {
                if phase == .active { reload() }
            }
            .alert("Scotty Prints", isPresented: Binding(get: { problem != nil }, set: { if !$0 { problem = nil } })) {
                Button("OK") { problem = nil }
            } message: {
                Text(problem ?? "")
            }
            .confirmationDialog(
                "Delete this saved print?",
                isPresented: Binding(get: { deletion != nil }, set: { if !$0 { deletion = nil } }),
                titleVisibility: .visible
            ) {
                Button("Delete", role: .destructive) {
                    if let url = deletion {
                        do {
                            try FileManager.default.removeItem(at: url)
                            reload()
                        } catch {
                            problem = "Couldn’t delete this copy."
                        }
                    }
                }
            }
        }
    }
}
