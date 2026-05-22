import ARKit
import simd

/// Keeps only measurements belonging to anchors in the current AR world.
struct RoomSurfaces {
    struct HorizontalSurface {
        let height: Float
        let area: Float
        let classifiedFloor: Bool
    }

    private(set) var horizontal: [UUID: HorizontalSurface] = [:]
    private(set) var walls: Set<UUID> = []
    private var meshFloors: [UUID: (heightSum: Float, samples: Int)] = [:]

    mutating func updatePlane(_ anchor: ARPlaneAnchor) {
        if anchor.alignment == .vertical {
            walls.insert(anchor.identifier)
            return
        }

        guard anchor.classification == .none || anchor.classification == .floor else {
            horizontal.removeValue(forKey: anchor.identifier)
            return
        }

        // ARKit's plane-local y is the surface normal. Averaging all vertices
        // gives a deterministic world-space height on every refinement.
        let vertices = anchor.geometry.vertices
        let height = vertices.isEmpty ? anchor.transform.translation.y
            : vertices.reduce(Float(0)) { sum, vertex in
                sum + (anchor.transform * SIMD4(vertex.x, vertex.y, vertex.z, 1)).y
            } / Float(vertices.count)
        let extent = anchor.planeExtent
        recordHorizontal(id: anchor.identifier, height: height, area: extent.width * extent.height,
                         classifiedFloor: anchor.classification == .floor)
    }

    mutating func recordHorizontal(id: UUID, height: Float, area: Float, classifiedFloor: Bool) {
        guard height.isFinite, area.isFinite, area > 0 else { return }
        horizontal[id] = HorizontalSurface(height: height, area: area, classifiedFloor: classifiedFloor)
    }

    mutating func updateMesh(_ anchor: ARMeshAnchor) {
        if let measurement = Self.measureFloor(anchor) {
            recordMeshFloor(id: anchor.identifier, heightSum: measurement.heightSum, samples: measurement.samples)
        } else {
            meshFloors.removeValue(forKey: anchor.identifier)
        }
    }

    mutating func recordMeshFloor(id: UUID, heightSum: Float, samples: Int) {
        guard samples > 0, heightSum.isFinite else { return }
        meshFloors[id] = (heightSum, samples)
    }

    mutating func remove(_ id: UUID) {
        horizontal.removeValue(forKey: id)
        walls.remove(id)
        meshFloors.removeValue(forKey: id)
    }

    func floorHeight(cameraHeight: Float?) -> Float? {
        let mesh = meshFloors.values.reduce((sum: Float(0), count: 0)) {
            ($0.sum + $1.heightSum, $0.count + $1.samples)
        }
        if mesh.count >= 30 { return mesh.sum / Float(mesh.count) }

        if let classified = horizontal.values.filter(\.classifiedFloor).map(\.height).min() {
            return classified
        }

        // Before classification, prefer the lowest substantial plane below the user.
        // A shallow camera-to-plane gap is likely a desktop or counter.
        guard let cameraHeight else { return nil }
        return horizontal.values.lazy.filter { $0.area >= 0.20 && $0.height < cameraHeight - 0.45 }
            .map(\.height).min()
    }

    private static func measureFloor(_ anchor: ARMeshAnchor) -> (heightSum: Float, samples: Int)? {
        let geometry = anchor.geometry
        guard let classification = geometry.classification else { return nil }
        let faces = geometry.faces
        let vertices = geometry.vertices
        guard faces.indexCountPerPrimitive == 3, faces.bytesPerIndex == 2 || faces.bytesPerIndex == 4,
              classification.count >= faces.count else { return nil }
        let classBuffer = classification.buffer.contents()
        let faceBuffer = faces.buffer.contents()
        let vertexBuffer = vertices.buffer.contents()
        let stride = faces.bytesPerIndex

        var sum: Float = 0
        var samples = 0
        for face in 0..<faces.count {
            let classOffset = classification.offset + face * classification.stride
            guard classOffset < classification.buffer.length,
                  classBuffer.load(fromByteOffset: classOffset, as: UInt8.self) == UInt8(ARMeshClassification.floor.rawValue)
            else { continue }

            for corner in 0..<3 {
                let byteIndex = (face * 3 + corner) * stride
                guard byteIndex + stride <= faces.buffer.length else { continue }
                let index = stride == 2
                    ? Int(faceBuffer.loadUnaligned(fromByteOffset: byteIndex, as: UInt16.self))
                    : Int(faceBuffer.loadUnaligned(fromByteOffset: byteIndex, as: UInt32.self))
                guard index < vertices.count else { continue }
                let offset = vertices.offset + index * vertices.stride
                guard offset + 12 <= vertices.buffer.length else { continue }
                let x = vertexBuffer.loadUnaligned(fromByteOffset: offset, as: Float.self)
                let y = vertexBuffer.loadUnaligned(fromByteOffset: offset + 4, as: Float.self)
                let z = vertexBuffer.loadUnaligned(fromByteOffset: offset + 8, as: Float.self)
                let height = (anchor.transform * SIMD4(x, y, z, 1)).y
                guard height.isFinite else { continue }
                sum += height
                samples += 1
            }
        }
        return samples > 0 ? (sum, samples) : nil
    }
}
