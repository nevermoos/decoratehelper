import ARKit
import SwiftUI

struct AppRootView: View {
    @State private var tool: RoomTool?
    @State private var showsExample = false
    @State private var shortcuts = IntentHandling.shared
    private let container = DependencyContainer.shared

    var body: some View {
        Group {
            if let tool {
                ScanView(initialTool: tool, client: container.apiClient, capturer: container.captureService,
                         coveredByExample: showsExample) {
                    self.tool = nil
                } onDemo: {
                    showsExample = true
                }
            } else {
                LaunchView(onStart: { tool = $0 }, onDemo: { showsExample = true })
            }
        }
        .preferredColorScheme(.dark)
        .sheet(isPresented: $showsExample) {
            SunlightDemoView()
        }
        .onAppear { routeShortcut() }
        .onChange(of: shortcuts.pending) { _, _ in routeShortcut() }
    }

    private func routeShortcut() {
        guard tool == nil, let command = shortcuts.pending else { return }
        switch command {
        case .sunlight where !ARWorldTrackingConfiguration.isSupported:
            showsExample = true
        case .sunlight:
            tool = .sunlight
        case .capture, .select:
            tool = .furniture
        }
    }
}
