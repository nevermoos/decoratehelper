import AppIntents

struct CapturePreviewIntent: AppIntent {
    static var title: LocalizedStringResource { "打开拍照预览" }
    static var description: IntentDescription { "打开已布置房间的拍照预览。" }
    static var openAppWhenRun: Bool { true }

    @MainActor
    func perform() async throws -> some IntentResult {
        IntentHandling.shared.pending = .capture
        return .result()
    }
}
