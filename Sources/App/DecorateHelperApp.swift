import SwiftUI

@main
struct DecorateHelperApp: App {
    var body: some Scene {
        WindowGroup {
            AppRootView()
                .onContinueUserActivity(IntentHandling.placeActivityType) { activity in
                    Task { @MainActor in IntentHandling.shared.handle(activity) }
                }
                .onContinueUserActivity(IntentHandling.captureActivityType) { activity in
                    Task { @MainActor in IntentHandling.shared.handle(activity) }
                }
        }
    }
}
