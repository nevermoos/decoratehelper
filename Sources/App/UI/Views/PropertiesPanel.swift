import SwiftUI

/// 属性面板（对应 Ardot 设计稿 03 · 已放置·选中后的底部调节面板）
struct PropertiesPanel: View {
    @Bindable var placement: PlacementViewModel
    let onDelete: () -> Void

    var body: some View {
        GlassCard(radius: DesignTokens.radiusL, padding: 0) {
            VStack(spacing: 16) {
                header

                VStack(spacing: 18) {
                    SliderRow(
                        icon: "rotate.right",
                        label: "旋转",
                        value: $placement.rotationDeg,
                        in: 0...360,
                        step: 1,
                        format: { "\(Int($0))°" },
                        onChange: { placement.rotateTo(degrees: $0) }
                    )

                    SliderRow(
                        icon: "arrow.up.left.and.arrow.down.right",
                        label: "缩放",
                        value: $placement.scaleFactor,
                        in: 0.1...3,
                        step: 0.05,
                        format: { String(format: "%.2f×", $0) },
                        onChange: { placement.scaleTo(factor: $0) }
                    )
                }

                deleteButton
            }
            .padding(DesignTokens.padM)
        }
    }

    private var header: some View {
        HStack {
            Text("属性调节")
                .font(.system(size: DesignTokens.title2, weight: .bold))
                .foregroundStyle(DesignTokens.textPrimary)
            Spacer()
            if let selected = placement.selectedItem {
                Text(selected.displayName)
                    .font(.system(size: DesignTokens.callout, weight: .semibold))
                    .foregroundStyle(DesignTokens.accent)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(DesignTokens.accent.opacity(0.12))
                    .clipShape(Capsule())
            }
        }
    }

    private var deleteButton: some View {
        Button {
            UIImpactFeedbackGenerator(style: .rigid).impactOccurred()
            onDelete()
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "trash")
                Text("删除家具")
                    .font(.system(size: DesignTokens.body, weight: .semibold))
            }
            .foregroundStyle(DesignTokens.danger)
            .frame(maxWidth: .infinity)
            .frame(height: 46)
            .background(DesignTokens.danger.opacity(0.12))
            .overlay(
                RoundedRectangle(cornerRadius: DesignTokens.radiusM)
                    .stroke(DesignTokens.danger.opacity(0.35), lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: DesignTokens.radiusM))
        }
        .buttonStyle(.plain)
    }
}

private struct SliderRow: View {
    let icon: String
    let label: String
    @Binding var value: Double
    let `in`: ClosedRange<Double>
    let step: Double
    let format: (Double) -> String
    let onChange: (Double) -> Void

    var body: some View {
        VStack(spacing: 8) {
            HStack {
                Image(systemName: icon)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(DesignTokens.textSecondary)
                Text(label)
                    .font(.system(size: DesignTokens.callout, weight: .medium))
                    .foregroundStyle(DesignTokens.textPrimary)
                Spacer()
                Text(format(value))
                    .font(.system(size: DesignTokens.callout, weight: .semibold))
                    .foregroundStyle(DesignTokens.accent)
                    .frame(minWidth: 48, alignment: .trailing)
            }
            Slider(value: $value, in: `in`, step: step)
                .tint(DesignTokens.accent)
                .onChange(of: value) { _, newValue in onChange(newValue) }
        }
    }
}
