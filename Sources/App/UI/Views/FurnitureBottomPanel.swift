import SwiftUI

/// 底部家具选择面板（对应 Ardot 设计稿 02 / 03 下方的横向家具条）
struct FurnitureBottomPanel: View {
    let panel: FurniturePanelViewModel
    let onSelect: (FurnitureItem) -> Void

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 12) {
                ForEach(panel.allItems, id: \.type) { item in
                    FurnitureChip(
                        item: item,
                        isActive: panel.selectedType == item.type
                    ) {
                        if let selected = panel.select(item.type) {
                            onSelect(selected)
                        }
                    }
                }
            }
            .padding(.horizontal, DesignTokens.padL)
            .padding(.vertical, 14)
        }
    }
}

private struct FurnitureChip: View {
    let item: FurnitureItem
    let isActive: Bool
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            VStack(spacing: 7) {
                Image(systemName: item.icon)
                    .font(.system(size: 26, weight: .semibold))
                    .foregroundStyle(isActive ? DesignTokens.accent : DesignTokens.textPrimary)
                    .frame(height: 30)

                Text(item.displayName)
                    .font(.system(size: DesignTokens.caption, weight: .semibold))
                    .foregroundStyle(isActive ? DesignTokens.accent : DesignTokens.textPrimary)

                Text(dimLabel)
                    .font(.system(size: DesignTokens.micro))
                    .foregroundStyle(DesignTokens.textSecondary)

                if item.type.isSmall {
                    Text("小件")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(DesignTokens.textTertiary)
                        .padding(.horizontal, 6).padding(.vertical, 2)
                        .background(DesignTokens.glassFill)
                        .clipShape(Capsule())
                }
            }
            .frame(width: 88)
            .padding(.vertical, 12)
            .background(isActive ? DesignTokens.accent.opacity(0.14) : DesignTokens.glassFill)
            .overlay(
                RoundedRectangle(cornerRadius: DesignTokens.radiusM)
                    .stroke(isActive ? DesignTokens.accent : DesignTokens.hairline,
                            lineWidth: isActive ? 1.5 : 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: DesignTokens.radiusM))
        }
        .buttonStyle(.plain)
    }

    private var dimLabel: String {
        "\(Int(item.dimensions.widthCm))×\(Int(item.dimensions.depthCm)) cm"
    }
}
