import SwiftUI
import WidgetKit

@main
struct PhotoSlotsApp: App {
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("appearance") private var appearance = "automatic"

    private var preferredScheme: ColorScheme? {
        switch appearance {
        case "light": .light
        case "dark": .dark
        default: nil
        }
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .preferredColorScheme(preferredScheme)
                .onChange(of: scenePhase) { _, phase in
                    if phase == .active {
                        PhotoSlotStore.migrateWidgetImages()
                        WidgetCenter.shared.reloadAllTimelines()
                    }
                }
        }
    }
}
