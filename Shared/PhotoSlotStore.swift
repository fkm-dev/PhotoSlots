import Foundation
import ImageIO
import UIKit
import WidgetKit

struct PhotoSlot: Identifiable, Codable {
    let id: Int
    var title: String
    var hasImage: Bool
}

enum AppLanguage: String, CaseIterable, Identifiable {
    case system, german, english
    var id: String { rawValue }

    static var selected: AppLanguage {
        AppLanguage(rawValue: UserDefaults(suiteName: PhotoSlotStore.groupID)?.string(forKey: "appLanguage") ?? "system") ?? .system
    }

    private var usesGerman: Bool {
        switch self {
        case .german: true
        case .english: false
        case .system: Locale.preferredLanguages.first?.hasPrefix("de") == true
        }
    }

    func text(_ german: String, _ english: String) -> String {
        usesGerman ? german : english
    }
}

enum PhotoWidgetSize: String, CaseIterable, Identifiable {
    case small, medium, large, extraLarge, circular, rectangular, inline
    var id: String { rawValue }
    var title: String {
        title(for: .selected)
    }
    func title(for language: AppLanguage) -> String {
        switch self {
        case .small: language.text("Klein", "Small")
        case .medium: language.text("Mittel", "Medium")
        case .large: language.text("Groß", "Large")
        case .extraLarge: language.text("Extra groß (iPad)", "Extra large (iPad)")
        case .circular: language.text("Kreis (Sperrbildschirm)", "Circle (Lock Screen)")
        case .rectangular: language.text("Rechteck (Sperrbildschirm)", "Rectangle (Lock Screen)")
        case .inline: language.text("Inline (Sperrbildschirm)", "Inline (Lock Screen)")
        }
    }
    func buttonTitle(for language: AppLanguage) -> String {
        switch self {
        case .circular: language.text("Kreis", "Circle")
        case .rectangular: language.text("Rechteck", "Rectangle")
        case .inline: "Inline"
        default: title(for: language)
        }
    }
    var symbol: String {
        switch self {
        case .small: "square"
        case .medium: "rectangle"
        case .large: "square.fill"
        case .extraLarge: "rectangle.fill"
        case .circular: "circle"
        case .rectangular: "rectangle"
        case .inline: "textformat"
        }
    }
    var previewRatio: CGFloat {
        switch self {
        case .small, .large: 1
        case .medium, .extraLarge: 2
        case .circular: 1
        case .rectangular: 2.5
        case .inline: 4
        }
    }
    var recommendedPixels: CGSize? {
        switch self {
        case .small: CGSize(width: 900, height: 900)
        case .medium: CGSize(width: 1200, height: 600)
        case .large: CGSize(width: 1200, height: 1200)
        case .extraLarge: CGSize(width: 1600, height: 800)
        case .circular: CGSize(width: 400, height: 400)
        case .rectangular: CGSize(width: 400, height: 400)
        case .inline: nil
        }
    }
    var isCircular: Bool { self == .circular }
}

enum PhotoSlotStore {
    static let groupID = "group.de.fkm.photoslots"
    static let slotCount = 6

    static func setLanguage(_ language: AppLanguage) {
        UserDefaults(suiteName: groupID)?.set(language.rawValue, forKey: "appLanguage")
        WidgetCenter.shared.reloadAllTimelines()
    }

    private static var container: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: groupID)
    }

    private static func widgetImageKey(for id: Int, size: PhotoWidgetSize) -> String {
        "widgetImage.\(size.rawValue).\(id)"
    }

    private static func convertedImageData(_ image: UIImage, maxPixels: CGFloat, quality: CGFloat) -> Data? {
        guard image.size.width > 0, image.size.height > 0 else { return nil }
        let scale = min(1, maxPixels / max(image.size.width, image.size.height))
        let outputSize = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let renderer = UIGraphicsImageRenderer(size: outputSize, format: format)
        return renderer.image { _ in image.draw(in: CGRect(origin: .zero, size: outputSize)) }
            .jpegData(compressionQuality: quality)
    }

    private static func widgetData(_ image: UIImage) -> Data? {
        let options: [(CGFloat, CGFloat)] = [(900, 0.68), (700, 0.6), (550, 0.55)]
        for (pixels, quality) in options {
            if let data = convertedImageData(image, maxPixels: pixels, quality: quality),
               data.count <= 500_000 { return data }
        }
        return convertedImageData(image, maxPixels: 450, quality: 0.5)
    }

    static func slots(for size: PhotoWidgetSize) -> [PhotoSlot] {
        let defaults = UserDefaults(suiteName: groupID)
        return (1...slotCount).map { id in
            PhotoSlot(id: id,
                      title: defaults?.string(forKey: "title.\(size.rawValue).\(id)")
                        ?? defaults?.string(forKey: "title.\(id)") ?? "",
                      hasImage: (imageURL(for: id, size: size).map { FileManager.default.fileExists(atPath: $0.path) } ?? false)
                        || defaults?.data(forKey: widgetImageKey(for: id, size: size)) != nil)
        }
    }

    static func imageURL(for id: Int, size: PhotoWidgetSize) -> URL? {
        guard (1...slotCount).contains(id) else { return nil }
        let scoped = container?.appendingPathComponent("photo-\(size.rawValue)-\(id).jpg")
        if let scoped, FileManager.default.fileExists(atPath: scoped.path) { return scoped }
        if UserDefaults(suiteName: groupID)?.bool(forKey: "removed.\(size.rawValue).\(id)") == true { return nil }
        return container?.appendingPathComponent("photo-\(id).jpg")
    }

    static func image(for id: Int, size: PhotoWidgetSize) -> UIImage? {
        if let data = UserDefaults(suiteName: groupID)?.data(forKey: widgetImageKey(for: id, size: size)),
           let image = UIImage(data: data) { return image }
        guard let url = imageURL(for: id, size: size) else { return nil }
        // Converted slot files are already sized for the widget. Decode them directly.
        if url.lastPathComponent == "photo-\(size.rawValue)-\(id).jpg",
           let image = UIImage(contentsOfFile: url.path) { return image }
        // Older shared files may still contain full-resolution photos.
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let thumbnail = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceThumbnailMaxPixelSize: 1600
              ] as CFDictionary) else { return nil }
        return UIImage(cgImage: thumbnail)
    }

    static func originalData(for id: Int, size: PhotoWidgetSize) -> Data? {
        guard (1...slotCount).contains(id), let container else { return nil }
        let url = container.appendingPathComponent("original-\(size.rawValue)-\(id)")
        return try? Data(contentsOf: url)
    }

    static func migrateWidgetImages() {
        guard let container, let defaults = UserDefaults(suiteName: groupID) else { return }
        var changed = false
        for size in PhotoWidgetSize.allCases {
            for id in 1...slotCount {
                let key = widgetImageKey(for: id, size: size)
                if let existing = defaults.data(forKey: key) {
                    if existing.count > 500_000, let image = UIImage(data: existing),
                       let compact = widgetData(image) {
                        defaults.set(compact, forKey: key)
                        changed = true
                    }
                    continue
                }
                guard
                      let url = imageURL(for: id, size: size),
                      url.deletingLastPathComponent() == container,
                      let source = CGImageSourceCreateWithURL(url as CFURL, nil),
                      let thumbnail = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                        kCGImageSourceCreateThumbnailFromImageAlways: true,
                        kCGImageSourceCreateThumbnailWithTransform: true,
                        kCGImageSourceThumbnailMaxPixelSize: 900
                      ] as CFDictionary),
                      let data = widgetData(UIImage(cgImage: thumbnail)) else { continue }
                defaults.set(data, forKey: key)
                changed = true
            }
        }
        if changed {
            defaults.synchronize()
            WidgetCenter.shared.reloadAllTimelines()
        }
    }

    static func setTitle(_ title: String, for id: Int, size: PhotoWidgetSize) {
        guard (1...slotCount).contains(id) else { return }
        UserDefaults(suiteName: groupID)?.set(String(title.prefix(80)), forKey: "title.\(size.rawValue).\(id)")
        WidgetCenter.shared.reloadAllTimelines()
    }

    static func setImage(_ originalData: Data, croppedImage: UIImage, for id: Int, size: PhotoWidgetSize) throws {
        guard let url = container?.appendingPathComponent("photo-\(size.rawValue)-\(id).jpg"),
              let originalURL = container?.appendingPathComponent("original-\(size.rawValue)-\(id)"),
              UIImage(data: originalData) != nil,
              croppedImage.size.width > 0, croppedImage.size.height > 0 else {
            throw CocoaError(.fileReadCorruptFile)
        }
        guard let compactData = convertedImageData(croppedImage, maxPixels: 1600, quality: 0.85),
              let previewData = widgetData(croppedImage) else {
            throw CocoaError(.fileWriteUnknown)
        }
        try originalData.write(to: originalURL, options: .atomic)
        try compactData.write(to: url, options: .atomic)
        guard UIImage(contentsOfFile: url.path) != nil else { throw CocoaError(.fileReadCorruptFile) }
        let defaults = UserDefaults(suiteName: groupID)
        defaults?.set(previewData, forKey: widgetImageKey(for: id, size: size))
        defaults?.set(false, forKey: "removed.\(size.rawValue).\(id)")
        defaults?.synchronize()
        WidgetCenter.shared.reloadAllTimelines()
    }

    static func removeImage(for id: Int, size: PhotoWidgetSize) throws {
        guard let url = container?.appendingPathComponent("photo-\(size.rawValue)-\(id).jpg") else { return }
        if FileManager.default.fileExists(atPath: url.path) {
            try FileManager.default.removeItem(at: url)
        }
        if let originalURL = container?.appendingPathComponent("original-\(size.rawValue)-\(id)"),
           FileManager.default.fileExists(atPath: originalURL.path) {
            try FileManager.default.removeItem(at: originalURL)
        }
        let defaults = UserDefaults(suiteName: groupID)
        defaults?.removeObject(forKey: widgetImageKey(for: id, size: size))
        defaults?.set(true, forKey: "removed.\(size.rawValue).\(id)")
        defaults?.synchronize()
        WidgetCenter.shared.reloadAllTimelines()
    }
}
