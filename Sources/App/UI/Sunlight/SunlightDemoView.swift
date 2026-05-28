import SwiftUI
import simd

struct SunlightDemoView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var study = SunlightStudy(location: SunlightSample.location, floor: SunlightSample.floor,
                                               window: SunlightSample.window, query: SunlightSample.initialQuery)
    @State private var shortcuts = IntentHandling.shared

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text("深圳 · 南向窗")
                        .font(.title2.bold())
                    Text("从上方看房间。调整日期和时间，观察地面光斑如何移动。")
                        .foregroundStyle(DesignTokens.textSecondary)
                        .font(.subheadline)

                    plan
                        .frame(height: 210)
                        .background(DesignTokens.surface, in: RoundedRectangle(cornerRadius: 20))
                        .accessibilityLabel("示例房间平面图。北在上方，窗户在南面。")

                    SunlightReadout(result: study.result)
                    Divider()
                    SunlightControls(study: study)
                    Text("投影按无限地板估算。蓝线是窗户，黄色区域是光斑。图中的墙线仅供辨认方向。")
                        .font(.footnote)
                        .foregroundStyle(DesignTokens.textSecondary)
                }
                .frame(maxWidth: 570)
                .padding(20)
                .frame(maxWidth: .infinity)
            }
            .background(DesignTokens.background)
            .navigationTitle("日照示例")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("完成") { dismiss() } }
            .onAppear { applyShortcut() }
            .onChange(of: shortcuts.pending) { _, _ in applyShortcut() }
        }
    }

    private var plan: some View {
        Canvas { context, size in
            let unit = min((size.width - 60) / 6, (size.height - 38) / 5)
            let origin = CGPoint(x: size.width / 2, y: size.height - 19)
            func point(_ x: Float, _ z: Float) -> CGPoint {
                CGPoint(x: origin.x + CGFloat(x) * unit, y: origin.y + CGFloat(z) * unit)
            }
            let bounds = CGRect(origin: point(-3, -5), size: CGSize(width: unit * 6, height: unit * 5))
            context.stroke(Path(bounds), with: .color(.white.opacity(0.30)), lineWidth: 1.5)
            var grid = Path()
            for column in -2...2 {
                grid.move(to: point(Float(column), 0))
                grid.addLine(to: point(Float(column), -5))
            }
            for row in -4 ... -1 {
                grid.move(to: point(-3, Float(row)))
                grid.addLine(to: point(3, Float(row)))
            }
            context.stroke(grid, with: .color(.white.opacity(0.08)), lineWidth: 1)
            if let polygon = study.result?.projectedPolygon, let first = polygon.first {
                var footprint = Path()
                footprint.move(to: point(first.x, first.z))
                for vertex in polygon.dropFirst() { footprint.addLine(to: point(vertex.x, vertex.z)) }
                footprint.closeSubpath()
                context.fill(footprint, with: .color(DesignTokens.sunlight.opacity(0.45)))
                context.stroke(footprint, with: .color(DesignTokens.sunlight), lineWidth: 1)
            }
            var opening = Path()
            opening.move(to: point(-0.9, 0))
            opening.addLine(to: point(0.9, 0))
            context.stroke(opening, with: .color(DesignTokens.accent), style: StrokeStyle(lineWidth: 5, lineCap: .round))
            context.draw(Text("北 ↑").font(.caption2.bold()).foregroundStyle(.white), at: CGPoint(x: size.width - 21, y: 22))
        }
        .clipped()
    }

    private func applyShortcut() {
        guard case let .sunlight(day, minutes, label) = shortcuts.pending else { return }
        shortcuts.pending = nil
        study.setClock(day: day, minutes: minutes)
        if let label { study.windowLabel = label }
    }
}
