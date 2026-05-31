import AppIntents
import Foundation

struct ShowSunlightIntent: AppIntent {
    static var title: LocalizedStringResource { "查看房间日照" }
    static var description: IntentDescription { "打开装修助手的日照工具，预设年内日期和当地时间。" }
    static var openAppWhenRun: Bool { true }

    @Parameter(title: "窗户名称")
    var windowLabel: String?

    @Parameter(title: "一年中的第几天", default: 172)
    var dayOfYear: Int

    @Parameter(title: "小时", default: 12)
    var hour: Int

    @Parameter(title: "分钟", default: 0)
    var minute: Int

    @MainActor
    func perform() async throws -> some IntentResult {
        IntentHandling.shared.pending = .sunlight(
            day: min(max(dayOfYear, 1), 366),
            minutes: min(max(hour, 0), 23) * 60 + min(max(minute, 0), 59),
            label: windowLabel
        )
        return .result()
    }
}
