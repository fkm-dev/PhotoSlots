import AppIntents
import SwiftUI
import UIKit
import WidgetKit

enum SlotChoice: Int, AppEnum {
    case one = 1, two, three, four, five, six

    static var typeDisplayRepresentation = TypeDisplayRepresentation(name: "Foto-Platz")
    static var caseDisplayRepresentations: [SlotChoice: DisplayRepresentation] = [
        .one: "Platz 1", .two: "Platz 2", .three: "Platz 3",
        .four: "Platz 4", .five: "Platz 5", .six: "Platz 6"
    ]
}

struct SelectPhotoIntent: WidgetConfigurationIntent {
    static var title: LocalizedStringResource = "Foto auswählen"
    static var description = IntentDescription("Wähle einen der sechs Foto-Plätze.")

    @Parameter(title: "Foto-Platz") var slot: SlotChoice

    init() { slot = .one }
    init(slot: SlotChoice) { self.slot = slot }
}

struct PhotoEntry: TimelineEntry {
    let date: Date
    let slot: PhotoSlot
    let image: UIImage?
}

struct PhotoProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> PhotoEntry { entry(for: 1, family: context.family) }
    func snapshot(for configuration: SelectPhotoIntent, in context: Context) async -> PhotoEntry {
        entry(for: configuration.slot.rawValue, family: context.family)
    }
    func timeline(for configuration: SelectPhotoIntent, in context: Context) async -> Timeline<PhotoEntry> {
        Timeline(entries: [entry(for: configuration.slot.rawValue, family: context.family)],
                 policy: .after(Date().addingTimeInterval(15 * 60)))
    }
    private func entry(for id: Int, family: WidgetFamily) -> PhotoEntry {
        let size: PhotoWidgetSize
        switch family {
        case .systemSmall: size = .small
        case .systemMedium: size = .medium
        case .systemLarge: size = .large
        case .systemExtraLarge: size = .extraLarge
        case .accessoryCircular: size = .circular
        case .accessoryRectangular: size = .rectangular
        case .accessoryInline: size = .inline
        default: size = .small
        }
        let slot = PhotoSlotStore.slots(for: size).first(where: { $0.id == id }) ?? PhotoSlot(id: id, title: "", hasImage: false)
        return PhotoEntry(date: .now, slot: slot, image: PhotoSlotStore.image(for: id, size: size))
    }
}

struct PhotoWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: PhotoEntry
    private var language: AppLanguage { .selected }
    private var fallbackTitle: String { language.text("Foto \(entry.slot.id)", "Photo \(entry.slot.id)") }

    var body: some View {
        Group {
            switch family {
            case .accessoryInline:
                Text(entry.slot.title.isEmpty ? fallbackTitle : entry.slot.title)
            case .accessoryCircular:
                if let image = entry.image {
                    Image(uiImage: image).resizable().scaledToFill()
                } else {
                    Image(systemName: "photo")
                }
            case .accessoryRectangular:
                HStack(spacing: 8) {
                    if let image = entry.image {
                        Image(uiImage: image).resizable().scaledToFill()
                            .frame(width: 44, height: 44).clipShape(RoundedRectangle(cornerRadius: 6))
                    } else { Image(systemName: "photo") }
                    Text(entry.slot.title.isEmpty ? fallbackTitle : entry.slot.title)
                        .lineLimit(2)
                }
            default:
                GeometryReader { geometry in
                    ZStack(alignment: .bottomLeading) {
                        if let image = entry.image {
                            Image(uiImage: image).resizable().scaledToFill()
                                .frame(width: geometry.size.width, height: geometry.size.height)
                                .clipped()
                        } else {
                            Rectangle().fill(.quaternary)
                            Image(systemName: "photo.badge.plus")
                                .font(.largeTitle)
                                .frame(width: geometry.size.width, height: geometry.size.height)
                        }
                        if !entry.slot.title.isEmpty {
                            Text(entry.slot.title).font(.headline).foregroundStyle(.white)
                                .lineLimit(2).padding(10)
                                .background(.black.opacity(0.55), in: RoundedRectangle(cornerRadius: 10))
                                .padding(12)
                        }
                    }
                    .frame(width: geometry.size.width, height: geometry.size.height)
                }
            }
        }
        .containerBackground(for: .widget) { Color(.systemBackground) }
    }
}

@main
struct PhotoSlotsWidget: Widget {
    let kind = "PhotoSlotsResizable4"

    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: kind, intent: SelectPhotoIntent.self, provider: PhotoProvider()) { entry in
            PhotoWidgetView(entry: entry)
        }
        .configurationDisplayName("PhotoSlots")
        .description("Zeigt ein Foto mit optionaler Beschriftung.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .systemExtraLarge,
                            .accessoryInline, .accessoryCircular, .accessoryRectangular])
        .contentMarginsDisabled()
    }
}
