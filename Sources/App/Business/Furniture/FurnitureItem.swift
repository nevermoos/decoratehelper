import Foundation
import RealityKit
import UIKit

/// 一件家具的数据模型 + 运行时程序化生成 ModelEntity。
///
/// 尺寸以真实世界「厘米」表达（见 `Dimensions`），建模时统一经 `sizeInMeters()` 换算为米，
/// 保证家具在 AR 场景中呈现真实比例。`color` 用于主体配色，`icon` 供面板 / 引导页展示。
struct FurnitureItem: Identifiable {
    let id: UUID
    let type: FurnitureType
    let displayName: String
    /// 底部面板 / 引导页使用的 SF Symbols 图标。
    let icon: String
    /// 主体配色（程序化建模时用作主体颜色）。
    let color: UIColor
    let dimensions: Dimensions

    init(type: FurnitureType, displayName: String, icon: String, color: UIColor, dimensions: Dimensions, id: UUID = UUID()) {
        self.id = id
        self.type = type
        self.displayName = displayName
        self.icon = icon
        self.color = color
        self.dimensions = dimensions
    }

    /// 运行时用基础几何体组合出真实尺寸的家具模型（零外部 USDZ 资源）。
    /// 生成的实体原点位于家具底部中心，便于贴合检测到的地面。
    @MainActor
    func buildEntity() -> ModelEntity {
        let m = dimensions.sizeInMeters()
        let root = ModelEntity()
        root.name = type.displayName

        switch type {
        case .table, .coffeeTable, .nightstand:
            root.addChild(buildTable(m, withLegs: true))
        case .chair:
            root.addChild(buildChair(m))
        case .sofa:
            root.addChild(buildSofa(m))
        case .bed:
            root.addChild(buildBed(m))
        case .wardrobe, .cabinet:
            root.addChild(buildCabinet(m, withLegs: false))
        case .tvStand:
            root.addChild(buildCabinet(m, withLegs: true))
        case .floorLamp:
            root.addChild(buildLamp(m))
        case .plant:
            root.addChild(buildPlant(m))
        case .rug:
            root.addChild(buildRug(m))
        case .unknown:
            root.addChild(buildCabinet(m, withLegs: false))
        }
        return root
    }

    // MARK: - 建模辅助

    private func buildTable(_ m: SIMD3<Float>, withLegs: Bool) -> ModelEntity {
        let (w, d, h) = (m.x, m.z, m.y)
        let root = ModelEntity()
        let topT = max(0.03, h * 0.08)
        let top = box(w: w, h: topT, d: d, color: color)
        top.position.y = h - topT / 2
        root.addChild(top)
        guard withLegs else { return root }
        let legH = h - topT
        let leg = max(0.04, min(w, d) * 0.07)
        let ox = w / 2 - leg
        let oz = d / 2 - leg
        for (sx, sz) in [(Float(-1), Float(-1)), (Float(1), Float(-1)), (Float(-1), Float(1)), (Float(1), Float(1))] {
            let l = box(w: leg, h: legH, d: leg, color: color.darkened)
            l.position = [sx * ox, legH / 2, sz * oz]
            root.addChild(l)
        }
        return root
    }

    private func buildChair(_ m: SIMD3<Float>) -> ModelEntity {
        let (w, d, h) = (m.x, m.z, m.y)
        let root = ModelEntity()
        let seatT = max(0.05, h * 0.08)
        let seatH = h * 0.45
        let seat = box(w: w, h: seatT, d: d, color: color)
        seat.position.y = seatH
        root.addChild(seat)
        let backH = h - seatH - seatT
        let backT = max(0.04, d * 0.12)
        let back = box(w: w, h: backH, d: backT, color: color)
        back.position = [0, seatH + seatT + backH / 2, -(d / 2 - backT / 2)]
        root.addChild(back)
        let leg = max(0.04, min(w, d) * 0.09)
        let lh = seatH
        let ox = w / 2 - leg
        let oz = d / 2 - leg
        for (sx, sz) in [(Float(-1), Float(-1)), (Float(1), Float(-1)), (Float(-1), Float(1)), (Float(1), Float(1))] {
            let l = box(w: leg, h: lh, d: leg, color: color.darkened)
            l.position = [sx * ox, lh / 2, sz * oz]
            root.addChild(l)
        }
        return root
    }

    private func buildSofa(_ m: SIMD3<Float>) -> ModelEntity {
        let (w, d, h) = (m.x, m.z, m.y)
        let root = ModelEntity()
        let baseH = h * 0.4
        let base = box(w: w, h: baseH, d: d, color: color)
        base.position.y = baseH / 2
        root.addChild(base)
        let cushionH = h * 0.16
        let cushion = box(w: w * 0.92, h: cushionH, d: d * 0.85, color: color.lightened)
        cushion.position = [0, baseH + cushionH / 2, d * 0.02]
        root.addChild(cushion)
        let backH = h - baseH - cushionH
        let backT = d * 0.18
        let back = box(w: w, h: backH, d: backT, color: color)
        back.position = [0, baseH + cushionH + backH / 2, -(d / 2 - backT / 2)]
        root.addChild(back)
        let armH = h * 0.55
        let armT = w * 0.12
        for sx in [Float(-1), Float(1)] {
            let arm = box(w: armT, h: armH, d: d, color: color)
            arm.position = [sx * (w / 2 - armT / 2), armH / 2, 0]
            root.addChild(arm)
        }
        return root
    }

    private func buildBed(_ m: SIMD3<Float>) -> ModelEntity {
        let (w, d, h) = (m.x, m.z, m.y)
        let root = ModelEntity()
        let frameH = h * 0.33
        let frame = box(w: w * 1.02, h: frameH, d: d * 1.02, color: color.darkened)
        frame.position.y = frameH / 2
        root.addChild(frame)
        let mattressH = h * 0.5
        let mattress = box(w: w, h: mattressH, d: d, color: color.lightened)
        mattress.position.y = frameH + mattressH / 2
        root.addChild(mattress)
        let pillowH = h * 0.12
        let pillowW = w * 0.32
        let pillowD = d * 0.2
        for sx in [Float(-1), Float(1)] {
            let pillow = box(w: pillowW, h: pillowH, d: pillowD, color: .white)
            pillow.position = [sx * w * 0.22, frameH + mattressH + pillowH / 2, -(d / 2 - pillowD / 2 - d * 0.03)]
            root.addChild(pillow)
        }
        return root
    }

    private func buildCabinet(_ m: SIMD3<Float>, withLegs: Bool) -> ModelEntity {
        let (w, d, h) = (m.x, m.z, m.y)
        let root = ModelEntity()
        if withLegs {
            let legH = h * 0.12
            let bodyH = h - legH
            let body = box(w: w, h: bodyH, d: d, color: color)
            body.position.y = legH + bodyH / 2
            root.addChild(body)
            let leg = max(0.04, min(w, d) * 0.06)
            let ox = w / 2 - leg
            let oz = d / 2 - leg
            for (sx, sz) in [(Float(-1), Float(-1)), (Float(1), Float(-1)), (Float(-1), Float(1)), (Float(1), Float(1))] {
                let l = box(w: leg, h: legH, d: leg, color: color.darkened)
                l.position = [sx * ox, legH / 2, sz * oz]
                root.addChild(l)
            }
        } else {
            let body = box(w: w, h: h, d: d, color: color)
            body.position.y = h / 2
            root.addChild(body)
            let handle = box(w: max(0.02, w * 0.02), h: max(0.02, h * 0.12), d: 0.03, color: .darkGray)
            handle.position = [-w * 0.1, h * 0.5, d / 2 + 0.015]
            root.addChild(handle)
        }
        return root
    }

    private func buildLamp(_ m: SIMD3<Float>) -> ModelEntity {
        let (w, d, h) = (m.x, m.z, m.y)
        let root = ModelEntity()
        let baseH = max(0.03, h * 0.03)
        let base = box(w: w, h: baseH, d: d, color: color)
        base.position.y = baseH / 2
        root.addChild(base)
        let shadeH = h * 0.18
        let poleH = h - baseH - shadeH
        let pole = box(w: max(0.03, w * 0.12), h: poleH, d: max(0.03, w * 0.12), color: color)
        pole.position.y = baseH + poleH / 2
        root.addChild(pole)
        let shadeMat = SimpleMaterial(color: UIColor(red: 1.0, green: 0.96, blue: 0.82, alpha: 1), roughness: 0.5, isMetallic: false)
        let shade = ModelEntity(mesh: .generateBox(width: w * 1.5, height: shadeH, depth: d * 1.5), materials: [shadeMat])
        shade.position.y = baseH + poleH + shadeH / 2
        root.addChild(shade)
        return root
    }

    private func buildPlant(_ m: SIMD3<Float>) -> ModelEntity {
        let (w, d, h) = (m.x, m.z, m.y)
        let root = ModelEntity()
        let potH = h * 0.28
        let pot = box(w: w * 0.6, h: potH, d: w * 0.6, color: UIColor(red: 0.66, green: 0.42, blue: 0.30, alpha: 1))
        pot.position.y = potH / 2
        root.addChild(pot)
        let foliageMat = SimpleMaterial(color: UIColor(red: 0.33, green: 0.55, blue: 0.32, alpha: 1), roughness: 0.9, isMetallic: false)
        let r = w * 0.5
        let f1 = ModelEntity(mesh: .generateSphere(radius: r), materials: [foliageMat])
        f1.position.y = potH + r * 0.9
        root.addChild(f1)
        let f2 = ModelEntity(mesh: .generateSphere(radius: r * 0.7), materials: [foliageMat])
        f2.position = [w * 0.2, potH + r * 1.4, d * 0.1]
        root.addChild(f2)
        return root
    }

    private func buildRug(_ m: SIMD3<Float>) -> ModelEntity {
        let (w, d, h) = (m.x, m.z, m.y)
        let root = ModelEntity()
        let t = max(0.01, h * 0.5)
        let rug = box(w: w, h: t, d: d, color: color)
        rug.position.y = t / 2 + 0.006
        root.addChild(rug)
        return root
    }

    private func box(w: Float, h: Float, d: Float, color: UIColor) -> ModelEntity {
        ModelEntity(
            mesh: .generateBox(width: w, height: h, depth: d),
            materials: [SimpleMaterial(color: color, roughness: 0.7, isMetallic: false)]
        )
    }
}

extension UIColor {
    /// 略微压暗，用于家具的腿 / 框架等细节。
    var darkened: UIColor {
        var h: CGFloat = 0, s: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        getHue(&h, saturation: &s, brightness: &b, alpha: &a)
        return UIColor(hue: h, saturation: min(1, s + 0.05), brightness: max(0, b * 0.82), alpha: a)
    }

    /// 略微提亮，用于坐垫 / 床垫等软包。
    var lightened: UIColor {
        var h: CGFloat = 0, s: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        getHue(&h, saturation: &s, brightness: &b, alpha: &a)
        return UIColor(hue: h, saturation: max(0, s * 0.7), brightness: min(1, b * 1.12), alpha: a)
    }
}
