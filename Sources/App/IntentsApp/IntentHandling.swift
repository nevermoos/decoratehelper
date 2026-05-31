import AppIntents
import Observation

@MainActor
@Observable
final class IntentHandling {
    enum Command: Equatable {
        case select(FurnitureType)
        case capture
        case sunlight(day: Int, minutes: Int, label: String?)
    }

    static let shared = IntentHandling()
    var pending: Command?
    private init() {}
}

struct DecorateShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: PlaceFurnitureIntent(), phrases: ["在\(.applicationName)中选择家具"],
                    shortTitle: "选择家具", systemImageName: "chair")
        AppShortcut(intent: CapturePreviewIntent(), phrases: ["在\(.applicationName)中打开拍照预览"],
                    shortTitle: "拍照预览", systemImageName: "camera")
        AppShortcut(intent: ShowSunlightIntent(), phrases: ["查看\(.applicationName)的房间日照"],
                    shortTitle: "查看日照", systemImageName: "sun.max")
    }
}
