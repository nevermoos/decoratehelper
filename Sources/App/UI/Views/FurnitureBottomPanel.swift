import SwiftUI

/// 底部家具选择面板（横向卡片网格）。
struct FurnitureBottomPanel: View {
    let panel: FurniturePanelViewModel
    let onSelect: (FurnitureItem) -> Void

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 12) {
                ForEach(panel.types, id: \.self) { type in
                    Button {
                        if let item = panel.select(type) {
                            onSelect(item)
                        }
                    } label: {
                        GlassCard {
                            VStack(spacing: 6) {
                                Image(systemName: type == .table ? "table.furniture" : "chair.lounge")
                                    .font(.title)
                                Text(type.displayName).font(.subheadline)
                            }
                            .frame(width: 96, height: 96)
                        }
                    }
                }
            }
            .padding(.horizontal)
        }
        .padding(.vertical, 10)
    }
}
