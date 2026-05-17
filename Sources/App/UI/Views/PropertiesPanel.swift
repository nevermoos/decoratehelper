import SwiftUI

/// 选中家具后的属性调节面板：旋转 / 缩放 / 删除。
struct PropertiesPanel: View {
    @Bindable var placement: PlacementViewModel
    let onDelete: () -> Void

    var body: some View {
        if placement.selectedEntity != nil {
            GlassCard {
                VStack(alignment: .leading, spacing: 14) {
                    Text("属性调节").font(.headline)

                    HStack {
                        Text("旋转")
                        Slider(value: $placement.rotationDeg, in: 0...360, step: 1)
                            .onChange(of: placement.rotationDeg) { _, newValue in
                                placement.rotateTo(degrees: newValue)
                            }
                    }

                    HStack {
                        Text("缩放")
                        Slider(value: $placement.scaleFactor, in: 0.2...3, step: 0.1)
                            .onChange(of: placement.scaleFactor) { _, newValue in
                                placement.scaleTo(factor: newValue)
                            }
                    }

                    Button("删除家具", role: .destructive) { onDelete() }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .transition(.move(edge: .bottom).combined(with: .opacity))
        }
    }
}
