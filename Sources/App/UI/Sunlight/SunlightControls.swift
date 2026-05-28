import SwiftUI

struct SunlightControls: View {
    var study: SunlightStudy

    private var clockMinutes: Int { study.query.hour * 60 + study.query.minute }

    private var dateFormatter: DateFormatter {
        let formatter = DateFormatter()
        formatter.calendar = SolarQuery.calendar(in: study.timeZone)
        formatter.timeZone = study.timeZone
        formatter.dateFormat = "MM月dd日 · HH:mm"
        return formatter
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text(dateFormatter.string(from: study.date))
                    .font(.headline.monospacedDigit())
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Menu {
                    Button("上一年") { study.setClock(year: study.year - 1) }.disabled(study.year <= 1901)
                    Button("下一年") { study.setClock(year: study.year + 1) }.disabled(study.year >= 2099)
                    Button("回到今天") { study.setToday() }
                } label: {
                    Label(String(study.year), systemImage: "calendar")
                        .font(.subheadline.monospacedDigit())
                }
                .accessibilityLabel("年份 \(study.year)")
            }
            slider("日期", value: Binding(
                get: { Double(study.query.dayOfYear) },
                set: { study.setClock(day: Int($0)) }
            ), range: 1...Double(SolarQuery.days(in: study.year)),
                   spokenValue: "第 \(study.query.dayOfYear) 天")
            slider("时间", value: Binding(
                get: { Double(clockMinutes) },
                set: { study.setClock(minutes: Int($0)) }
            ), range: 0...1439, spokenValue: String(format: "%02d:%02d", study.query.hour, study.query.minute))
            HStack {
                Button("今天") { study.setToday() }
                Spacer()
                Button("6 月 21 日") { setSeason(month: 6, day: 21) }
                Spacer()
                Button("12 月 21 日") { setSeason(month: 12, day: 21) }
            }
            .buttonStyle(.bordered)
            .font(.caption)
        }
        .tint(DesignTokens.sunlight)
    }

    private func slider(_ title: String, value: Binding<Double>, range: ClosedRange<Double>,
                        spokenValue: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title).font(.caption).foregroundStyle(DesignTokens.textSecondary)
                .accessibilityHidden(true)
            Slider(value: value, in: range, step: 1)
                .accessibilityLabel(title)
                .accessibilityValue(spokenValue)
                .accessibilityIdentifier(title == "时间" ? "sunlight.clock" : "sunlight.day")
        }
    }

    private func setSeason(month: Int, day: Int) {
        let calendar = SolarQuery.calendar(in: study.timeZone)
        guard let date = calendar.date(from: DateComponents(year: study.year, month: month, day: day)),
              let ordinal = calendar.ordinality(of: .day, in: .year, for: date) else { return }
        study.setClock(day: ordinal)
    }
}

struct SunlightReadout: View {
    let result: SunlightResult?

    var body: some View {
        if let result {
            VStack(alignment: .leading, spacing: 9) {
                Label(status(for: result), systemImage: result.hasSunlight ? "sun.max.fill" : "sun.horizon")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(result.hasSunlight ? DesignTokens.sunlight : DesignTokens.textSecondary)
                HStack(alignment: .top, spacing: 12) {
                    metric("高度角", String(format: "%.1f°", result.solarPosition.altitude))
                    metric("方位角", String(format: "%.1f° %@", result.solarPosition.azimuth,
                                           direction(result.solarPosition.azimuth)))
                    metric("地面投影", result.estimatedArea.map { String(format: "%.2f m²", $0) } ?? "—")
                }
            }
        } else {
            ProgressView("正在计算日照…")
                .font(.caption)
        }
    }

    private func status(for result: SunlightResult) -> String {
        if result.hasSunlight { return "此时有直射日照" }
        return result.solarPosition.altitude <= 0 ? "太阳在地平线以下" : "阳光未从这扇窗直射地面"
    }

    private func direction(_ azimuth: Double) -> String {
        guard azimuth.isFinite else { return "—" }
        let names = ["北", "东北", "东", "东南", "南", "西南", "西", "西北"]
        return names[Int((azimuth + 22.5) / 45) % names.count]
    }

    private func metric(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title).font(.caption).foregroundStyle(DesignTokens.textSecondary)
            Text(value).font(.subheadline.weight(.semibold).monospacedDigit())
                .foregroundStyle(DesignTokens.textPrimary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}
