import SwiftUI

struct PropertiesPanel: View {
    let placement: PlacementViewModel
    let onDelete: () -> Void
    let onDone: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(placement.placedItem?.displayName ?? "调整家具").font(.headline)
                Spacer()
                Button("完成", action: onDone).font(.subheadline.weight(.semibold))
            }
            slider("旋转", value: Binding(get: { placement.rotationDeg }, set: placement.rotateTo),
                   range: 0...360, increment: 1, display: "\(Int(placement.rotationDeg))°")
            slider("缩放", value: Binding(get: { placement.scaleFactor }, set: placement.scaleTo),
                   range: 0.1...3, increment: 0.05, display: placement.scaleFactor.formatted(.number.precision(.fractionLength(2))) + "×")
            HStack {
                Text("拖动家具可在地面移动").font(.caption).foregroundStyle(DesignTokens.textSecondary)
                Spacer()
                Button("移除", role: .destructive, action: onDelete).font(.subheadline).tint(DesignTokens.danger)
            }
        }
    }

    private func slider(_ title: String, value: Binding<Double>, range: ClosedRange<Double>,
                        increment: Double, display: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(title)
                Spacer()
                Text(display).monospacedDigit()
            }
            .font(.caption)
            .accessibilityHidden(true)
            Slider(value: value, in: range, step: increment)
                .tint(DesignTokens.accent)
                .accessibilityLabel(title)
                .accessibilityValue(display)
        }
    }
}
