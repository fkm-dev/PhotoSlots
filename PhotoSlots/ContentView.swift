import CoreImage
import PhotosUI
import SwiftUI
import UIKit

struct ContentView: View {
    @State private var size: PhotoWidgetSize = .small
    @State private var slots = PhotoSlotStore.slots(for: .small)
    @State private var previewRevision = 0
    @State private var showsSettings = false
    @AppStorage("appLanguage", store: UserDefaults(suiteName: PhotoSlotStore.groupID)) private var languageCode = "system"
    @AppStorage("appearance") private var appearanceCode = "automatic"

    private var language: AppLanguage { AppLanguage(rawValue: languageCode) ?? .system }
    private func tr(_ de: String, _ en: String) -> String { language.text(de, en) }

    private var availableSizes: [PhotoWidgetSize] {
        PhotoWidgetSize.allCases.filter { $0 != .extraLarge || UIDevice.current.userInterfaceIdiom == .pad }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Picker(tr("Widgetgröße", "Widget size"), selection: $size) {
                        ForEach(availableSizes) { option in
                            Label(option.title(for: language), systemImage: option.symbol).tag(option)
                        }
                    }
                    .pickerStyle(.menu)
                    .onChange(of: size) { _, value in
                        slots = PhotoSlotStore.slots(for: value)
                        previewRevision += 1
                    }
                }
                if FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: PhotoSlotStore.groupID) == nil {
                    Section {
                        Label(tr("App Group group.de.fkm.photoslots für App und Widget in Xcode aktivieren.",
                                 "Enable App Group group.de.fkm.photoslots for the app and widget in Xcode."),
                              systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(.orange)
                    }
                }
                Section {
                    ForEach(slots) { slot in
                        NavigationLink {
                            SlotEditor(size: size, id: slot.id, language: language) {
                                slots = PhotoSlotStore.slots(for: size)
                                previewRevision += 1
                            }
                        } label: {
                            HStack(spacing: 14) {
                                SlotPreview(size: size, id: slot.id, title: slot.title, language: language,
                                            image: PhotoSlotStore.image(for: slot.id, size: size))
                                    .frame(width: 92, height: 72)
                                    .id(previewRevision)
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(tr("Slot \(slot.id)", "Slot \(slot.id)")).font(.headline)
                                    Text(slot.title.isEmpty ? (slot.hasImage ? tr("Ohne Beschriftung", "No caption") : tr("Bild auswählen", "Choose photo")) : slot.title)
                                        .font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
                                }
                            }
                        }
                    }
                } header: {
                    Text(tr("Slots für \(size.title(for: language))", "Slots for \(size.title(for: language))"))
                } footer: {
                    if let pixels = size.recommendedPixels {
                        Text(tr("Empfohlener Ausschnitt: \(Int(pixels.width)) × \(Int(pixels.height)) Pixel. Für jede Größe gibt es sechs eigene Slots.",
                                "Recommended crop: \(Int(pixels.width)) × \(Int(pixels.height)) pixels. Each size has six separate slots."))
                    } else {
                        Text(tr("Inline zeigt nur Text.", "Inline displays text only."))
                    }
                }
            }
            .navigationTitle("PhotoSlots")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button { showsSettings = true } label: {
                        Image(systemName: "line.3.horizontal")
                    }
                    .accessibilityLabel(tr("Einstellungen", "Settings"))
                }
            }
            .sheet(isPresented: $showsSettings) {
                SettingsView(languageCode: $languageCode, appearanceCode: $appearanceCode)
            }
            .onAppear {
                PhotoSlotStore.migrateWidgetImages()
                slots = PhotoSlotStore.slots(for: size)
                previewRevision += 1
            }
            .onChange(of: languageCode) { _, value in
                PhotoSlotStore.setLanguage(AppLanguage(rawValue: value) ?? .system)
                previewRevision += 1
            }
        }
    }
}

private struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var languageCode: String
    @Binding var appearanceCode: String

    private var language: AppLanguage { AppLanguage(rawValue: languageCode) ?? .system }
    private func tr(_ de: String, _ en: String) -> String { language.text(de, en) }

    var body: some View {
        NavigationStack {
            Form {
                Picker(tr("Sprache", "Language"), selection: $languageCode) {
                    Text("System").tag("system")
                    Text("Deutsch").tag("german")
                    Text("English").tag("english")
                }
                Picker(tr("Darstellung", "Appearance"), selection: $appearanceCode) {
                    Text(tr("Automatisch", "Automatic")).tag("automatic")
                    Text(tr("Hell", "Light")).tag("light")
                    Text(tr("Dunkel", "Dark")).tag("dark")
                }
            }
            .navigationTitle(tr("Einstellungen", "Settings"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(tr("Fertig", "Done")) { dismiss() }
                }
            }
        }
        .presentationDetents([.medium])
    }
}

private struct SlotEditor: View {
    let size: PhotoWidgetSize
    let id: Int
    let language: AppLanguage
    let onChange: () -> Void

    private func tr(_ de: String, _ en: String) -> String { language.text(de, en) }

    @State private var title = ""
    @State private var selection: PhotosPickerItem?
    @State private var errorMessage: String?
    @State private var displayedImage: UIImage?
    @State private var pendingPhoto: PendingPhoto?

    var body: some View {
        Form {
            Section {
                SlotPreview(size: size, id: id, title: title, language: language, image: displayedImage)
                    .frame(maxWidth: 320)
                    .frame(maxWidth: .infinity)
                .listRowInsets(EdgeInsets())
            }
            if size == .inline {
                Section(tr("Foto", "Photo")) {
                    Text(tr("Inline zeigt nur die Beschriftung. Ein Foto wird dafür nicht verwendet.",
                            "Inline shows only the caption. It does not use a photo."))
                        .foregroundStyle(.secondary)
                }
            } else {
                Section {
                    PhotosPicker(selection: $selection, matching: .images) {
                        Label(tr("Bild auswählen oder ändern", "Choose or change photo"), systemImage: "photo.on.rectangle")
                    }
                    if displayedImage != nil {
                        if PhotoSlotStore.originalData(for: id, size: size) != nil {
                            Button(tr("Ausschnitt anpassen", "Adjust crop")) {
                                if let data = PhotoSlotStore.originalData(for: id, size: size),
                                   let image = UIImage(data: data) {
                                    pendingPhoto = PendingPhoto(data: data, image: image)
                                }
                            }
                        }
                        Button(tr("Bild entfernen", "Remove photo"), role: .destructive) {
                            do {
                                try PhotoSlotStore.removeImage(for: id, size: size)
                                displayedImage = nil
                                onChange()
                            }
                            catch { errorMessage = error.localizedDescription }
                        }
                    }
                } header: {
                    Text(tr("Foto", "Photo"))
                } footer: {
                    if let pixels = size.recommendedPixels {
                        Text(tr("Empfohlener Ausschnitt: \(Int(pixels.width)) × \(Int(pixels.height)) Pixel",
                                "Recommended crop: \(Int(pixels.width)) × \(Int(pixels.height)) pixels"))
                    }
                }
            }
            Section(tr("Beschriftung", "Caption")) {
                TextField(tr("Optional", "Optional"), text: $title)
                    .onChange(of: title) { _, value in
                        PhotoSlotStore.setTitle(value, for: id, size: size)
                        onChange()
                    }
            }
        }
        .navigationTitle("\(size.title(for: language)) · Slot \(id)")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            title = PhotoSlotStore.slots(for: size).first(where: { $0.id == id })?.title ?? ""
            displayedImage = PhotoSlotStore.image(for: id, size: size)
        }
        .onChange(of: selection) { _, item in
            guard let item else { return }
            Task { await loadPhoto(item) }
        }
        .sheet(item: $pendingPhoto) { photo in
            PhotoCropEditor(image: photo.image, size: size, slotID: id, title: title, language: language) { cropped in
                try PhotoSlotStore.setImage(photo.data, croppedImage: cropped, for: id, size: size)
                displayedImage = PhotoSlotStore.image(for: id, size: size)
                onChange()
            }
        }
        .alert(tr("Foto konnte nicht gespeichert werden", "Could not save photo"), isPresented: Binding(
            get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) { errorMessage = nil }
        } message: { Text(errorMessage ?? tr("Unbekannter Fehler", "Unknown error")) }
    }

    @MainActor private func loadPhoto(_ item: PhotosPickerItem) async {
        defer { selection = nil }
        do {
            guard let data = try await item.loadTransferable(type: Data.self) else {
                throw CocoaError(.fileReadCorruptFile)
            }
            guard let image = UIImage(data: data) else { throw CocoaError(.fileReadCorruptFile) }
            pendingPhoto = PendingPhoto(data: data, image: image)
        } catch { errorMessage = error.localizedDescription }
    }
}

private struct PendingPhoto: Identifiable {
    let id = UUID()
    let data: Data
    let image: UIImage
}

private struct PhotoCropEditor: View {
    @Environment(\.dismiss) private var dismiss
    let image: UIImage
    let size: PhotoWidgetSize
    let slotID: Int
    let title: String
    let language: AppLanguage
    let onSave: (UIImage) throws -> Void

    @State private var zoom: CGFloat = 1
    @State private var offset: CGSize = .zero
    @GestureState private var drag: CGSize = .zero
    @GestureState private var pinch: CGFloat = 1
    @State private var errorMessage: String?

    private func tr(_ de: String, _ en: String) -> String { language.text(de, en) }

    var body: some View {
        NavigationStack {
            GeometryReader { geometry in
                let viewport = fittedViewport(in: geometry.size)
                VStack(spacing: 20) {
                    Text(tr("Bild mit dem Finger verschieben oder mit zwei Fingern zoomen.",
                            "Drag the photo or pinch with two fingers to zoom."))
                        .font(.subheadline).foregroundStyle(.secondary)
                    cropView(viewport: viewport)
                        .frame(width: viewport.width, height: viewport.height)
                        .clipShape(size.isCircular ? AnyShape(Circle()) : AnyShape(RoundedRectangle(cornerRadius: 16)))
                        .overlay {
                            if size.isCircular { Circle().strokeBorder(.white.opacity(0.7), lineWidth: 2) }
                            else { RoundedRectangle(cornerRadius: 16).strokeBorder(.white.opacity(0.7), lineWidth: 2) }
                        }
                    if size == .rectangular {
                        Text(tr("Widget-Vorschau: Bild links, Beschriftung rechts",
                                "Widget preview: photo on the left, caption on the right"))
                            .font(.footnote).foregroundStyle(.secondary)
                        SlotPreview(size: size, id: slotID, title: title, language: language,
                                    image: renderedCrop(viewport: viewport))
                            .frame(width: min(320, geometry.size.width - 32), height: 128)
                    }
                    HStack {
                        Image(systemName: "minus.magnifyingglass")
                        Slider(value: $zoom, in: 1...4)
                        Image(systemName: "plus.magnifyingglass")
                    }
                    .accessibilityLabel(tr("Zoom", "Zoom"))
                    if let pixels = size.recommendedPixels {
                        Text(tr("Ausgabe: \(Int(pixels.width)) × \(Int(pixels.height)) Pixel",
                                "Output: \(Int(pixels.width)) × \(Int(pixels.height)) pixels"))
                            .font(.footnote).foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 0)
                }
                .frame(maxWidth: .infinity)
                .padding()
                .navigationTitle(tr("Bildausschnitt", "Crop photo"))
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        Button(tr("Abbrechen", "Cancel")) { dismiss() }
                    }
                    ToolbarItem(placement: .topBarTrailing) {
                        Button(tr("Speichern", "Save")) {
                            do {
                                try onSave(renderedCrop(viewport: viewport))
                                dismiss()
                            } catch { errorMessage = error.localizedDescription }
                        }
                        .bold()
                    }
                }
            }
        }
        .alert(tr("Foto konnte nicht gespeichert werden", "Could not save photo"), isPresented: Binding(
            get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) { errorMessage = nil }
        } message: { Text(errorMessage ?? tr("Unbekannter Fehler", "Unknown error")) }
    }

    private func fittedViewport(in space: CGSize) -> CGSize {
        let width = min(max(space.width - 32, 100), size == .rectangular ? 320 : 500)
        let height = min(max(space.height * (size == .rectangular ? 0.42 : 0.58), 100),
                         size == .rectangular ? 320 : 430)
        let pixels = size.recommendedPixels ?? CGSize(width: 900, height: 900)
        let ratio = pixels.width / pixels.height
        return width / ratio <= height
            ? CGSize(width: width, height: width / ratio)
            : CGSize(width: height * ratio, height: height)
    }

    private func clamped(_ value: CGSize, viewport: CGSize, zoom: CGFloat) -> CGSize {
        let base = max(viewport.width / image.size.width, viewport.height / image.size.height)
        let maxX = max(0, (image.size.width * base * zoom - viewport.width) / 2)
        let maxY = max(0, (image.size.height * base * zoom - viewport.height) / 2)
        return CGSize(width: min(max(value.width, -maxX), maxX),
                      height: min(max(value.height, -maxY), maxY))
    }

    private func cropView(viewport: CGSize) -> some View {
        let currentZoom = min(max(zoom * pinch, 1), 4)
        let currentOffset = clamped(CGSize(width: offset.width + drag.width,
                                           height: offset.height + drag.height),
                                    viewport: viewport, zoom: currentZoom)
        let move = DragGesture()
            .updating($drag) { value, state, _ in state = value.translation }
            .onEnded { value in
                offset = clamped(CGSize(width: offset.width + value.translation.width,
                                        height: offset.height + value.translation.height),
                                 viewport: viewport, zoom: zoom)
            }
        let magnify = MagnificationGesture()
            .updating($pinch) { value, state, _ in state = value }
            .onEnded { value in
                zoom = min(max(zoom * value, 1), 4)
                offset = clamped(offset, viewport: viewport, zoom: zoom)
            }
        return Image(uiImage: image)
            .resizable().scaledToFill()
            .frame(width: viewport.width, height: viewport.height)
            .scaleEffect(currentZoom)
            .offset(currentOffset)
            .frame(width: viewport.width, height: viewport.height)
            .clipped()
            .gesture(move.simultaneously(with: magnify))
    }

    private func renderedCrop(viewport: CGSize) -> UIImage {
        let output = size.recommendedPixels ?? CGSize(width: 900, height: 900)
        let base = max(viewport.width / image.size.width, viewport.height / image.size.height)
        let displayScale = base * zoom
        let visibleWidth = viewport.width / displayScale
        let visibleHeight = viewport.height / displayScale
        let finalOffset = clamped(offset, viewport: viewport, zoom: zoom)
        let originX = (image.size.width - visibleWidth) / 2 - finalOffset.width / displayScale
        let originY = (image.size.height - visibleHeight) / 2 - finalOffset.height / displayScale
        let factor = output.width / visibleWidth
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        return UIGraphicsImageRenderer(size: output, format: format).image { context in
            UIColor.white.setFill()
            context.fill(CGRect(origin: .zero, size: output))
            image.draw(in: CGRect(x: -originX * factor, y: -originY * factor,
                                  width: image.size.width * factor, height: image.size.height * factor))
        }
    }
}

private struct SlotPreview: View {
    @Environment(\.colorScheme) private var colorScheme
    let size: PhotoWidgetSize
    let id: Int
    let title: String
    let language: AppLanguage
    let image: UIImage?

    private var lockBackground: Color { colorScheme == .dark ? .black : .white }
    private var lockForeground: Color { colorScheme == .dark ? .white : .black }
    private var lockTitle: String { title.isEmpty ? language.text("Foto \(id)", "Photo \(id)") : title }

    var body: some View {
        Group {
            switch size {
            case .inline:
                Text(lockTitle).font(.caption).lineLimit(1)
                    .foregroundStyle(lockForeground)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                    .padding(.horizontal, 8)
                    .background(lockBackground)
            case .circular:
                GeometryReader { geometry in
                    ZStack {
                        lockBackground
                        if let image {
                            Image(uiImage: LockScreenPreviewConverter.convert(image))
                                .resizable().scaledToFill()
                                .frame(width: geometry.size.width, height: geometry.size.height)
                                .clipped()
                        } else {
                            Image(systemName: "photo")
                                .foregroundStyle(lockForeground)
                        }
                    }
                }
            case .rectangular:
                GeometryReader { geometry in
                    HStack(spacing: max(4, geometry.size.height * 0.1)) {
                        if let image {
                            Image(uiImage: LockScreenPreviewConverter.convert(image))
                                .resizable().scaledToFill()
                                .frame(width: geometry.size.height * 0.75, height: geometry.size.height * 0.75)
                                .clipShape(RoundedRectangle(cornerRadius: 5))
                        } else {
                            Image(systemName: "photo")
                                .frame(width: geometry.size.height * 0.75)
                        }
                        Text(lockTitle).font(.caption).lineLimit(2)
                        Spacer(minLength: 0)
                    }
                    .foregroundStyle(lockForeground)
                    .padding(.horizontal, 6)
                    .frame(width: geometry.size.width, height: geometry.size.height)
                    .background(lockBackground)
                }
            default:
                ZStack(alignment: .bottomLeading) {
                    Rectangle().fill(.quaternary)
                    if let image {
                        GeometryReader { geometry in
                            Image(uiImage: image).resizable().scaledToFill()
                                .frame(width: geometry.size.width, height: geometry.size.height)
                                .clipped()
                        }
                    } else {
                        Image(systemName: "photo.badge.plus")
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                    if !title.isEmpty {
                        Text(title).font(.caption2).foregroundStyle(.white)
                            .lineLimit(2).padding(5)
                            .background(.black.opacity(0.55), in: RoundedRectangle(cornerRadius: 5))
                            .padding(6)
                    }
                }
            }
        }
        .aspectRatio(size.previewRatio, contentMode: .fit)
        .clipShape(size.isCircular ? AnyShape(Circle()) : AnyShape(RoundedRectangle(cornerRadius: 12)))
    }
}

private enum LockScreenPreviewConverter {
    static let context = CIContext()

    static func convert(_ image: UIImage) -> UIImage {
        guard let source = CIImage(image: image),
              let grayscale = CIFilter(name: "CIColorControls", parameters: [
                kCIInputImageKey: source,
                kCIInputSaturationKey: 0
              ])?.outputImage,
              let twoTone = CIFilter(name: "CIColorPosterize", parameters: [
                kCIInputImageKey: grayscale,
                "inputLevels": 2
              ])?.outputImage,
              let output = context.createCGImage(twoTone, from: twoTone.extent) else { return image }
        return UIImage(cgImage: output)
    }
}
