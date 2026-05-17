import SwiftUI
import RealityKit

/// 将 RealityKit 的 ARView 桥接进 SwiftUI。
struct ARViewRepresentable: UIViewRepresentable {
    let arView: ARView

    func makeUIView(context: Context) -> ARView {
        arView
    }

    func updateUIView(_ uiView: ARView, context: Context) {}
}
