import ARKit
import Observation
import RealityKit
import UIKit

enum RoomTool: String, CaseIterable, Identifiable {
    case furniture
    case sunlight

    var id: Self { self }
    var title: String { self == .furniture ? "家具" : "日照" }
    var symbol: String { self == .furniture ? "chair" : "sun.max" }
}

@MainActor
@Observable
final class ScanCoordinator {
    enum LocationState: Equatable {
        case idle
        case locating
        case ready
        case denied
        case unavailable
    }

    let ar = ARSessionManager()
    let store = FurnitureStore()
    let placement: PlacementViewModel
    let panel = FurniturePanelViewModel()
    let study = SunlightStudy()
    private let location = RoomLocation()
    private var sunlightScene: SunlightScene
    private var dragOffset: SIMD3<Float>?
    private var dragStarted = false
    private var captureInProgress = false

    private(set) var tool: RoomTool
    private(set) var locationState: LocationState = .idle
    var notice: String?
    var showsGuides = true
    var includesSunlightInFurniture = true

    init(tool: RoomTool) {
        self.tool = tool
        placement = PlacementViewModel(store: store)
        sunlightScene = SunlightScene(arView: ar.arView)
        store.renderer = ar
        placement.onShowSelectionBox = { [weak ar] entity in ar?.showSelectionBox(for: entity) }
        placement.onHideSelectionBox = { [weak ar] in ar?.hideSelectionBox() }
    }

    var hasLayout: Bool { !store.items.isEmpty || !study.window.vertices.isEmpty }
    var needsNorthReset: Bool { !ar.northAligned && hasLayout }
    var canPickWindow: Bool {
        ar.northAligned && ar.isTracking && ar.floorPlane != nil && ar.wallCount > 0 && study.location != nil
    }

    func selectTool(_ tool: RoomTool) {
        guard self.tool != tool else { return }
        finishDrag()
        if tool == .sunlight { placement.deselect() }
        self.tool = tool
        notice = nil
        refreshVisibility()
    }

    func resume() {
        if tool == .sunlight, study.location == nil, !hasLayout { return }
        ar.start(northAligned: ar.northAligned || (study.location != nil && !hasLayout))
    }

    func pause() {
        finishDrag()
        ar.pause()
        refreshVisibility()
    }

    func prepareSunlight(allowNewRoom: Bool = false) async {
        guard tool == .sunlight, locationState != .locating, allowNewRoom || !needsNorthReset else { return }
        if study.location != nil, ar.northAligned {
            locationState = .ready
            resume()
            return
        }
        locationState = .locating
        let outcome = await location.resolve()
        guard !Task.isCancelled else {
            locationState = study.location == nil ? .idle : .ready
            return
        }
        guard tool == .sunlight else { locationState = .idle; return }
        switch outcome {
        case .resolved(let position):
            study.setLocation(position)
            locationState = .ready
            if ar.isScanning { resetRoom(northAligned: true) }
            else { ar.start(northAligned: true) }
        case .denied:
            locationState = .denied
        case .unavailable:
            locationState = .unavailable
        }
        refreshVisibility()
    }

    func nextRoom() {
        resetRoom(northAligned: ar.northAligned)
    }

    private func resetRoom(northAligned: Bool) {
        clearFurniture()
        study.clearWindow()
        study.setFloor(nil)
        sunlightScene.detach(from: ar.arView)
        ar.resetRoom(northAligned: northAligned)
        sunlightScene = SunlightScene(arView: ar.arView)
        refreshVisibility()
        notice = nil
    }

    func chooseFurniture(_ item: FurnitureItem) {
        selectTool(.furniture)
        placement.deselect()
        placement.select(item)
        notice = nil
    }

    func cancelFurniturePlacement() {
        panel.selectedType = nil
        placement.reset()
        notice = nil
    }

    func clearFurniture() {
        store.clearAll()
        cancelFurniturePlacement()
    }

    func removeSelectedFurniture() {
        store.deleteSelected()
        cancelFurniturePlacement()
    }

    func tapScene(at point: CGPoint) {
        if tool == .sunlight {
            pickCorner(at: point)
        } else if let furniture = ar.furnitureEntity(at: point) {
            let wasSelected = placement.selectedEntity === furniture
            cancelFurniturePlacement()
            if !wasSelected { placement.selectEntity(furniture) }
            UISelectionFeedbackGenerator().selectionChanged()
        } else if placement.selectedItem != nil {
            guard let position = ar.furnitureFloorPoint(at: point) else {
                notice = "将设备对准已识别的地面，再点按放置。"
                return
            }
            var matrix = matrix_identity_float4x4
            matrix.columns.3 = SIMD4(position, 1)
            guard let entity = store.placeActive(at: matrix) else { return }
            placement.didPlace(entity)
            panel.selectedType = nil
            placement.clearPendingItem()
            notice = nil
            UIImpactFeedbackGenerator(style: .soft).impactOccurred()
        } else {
            placement.deselect()
        }
    }

    func dragFurniture(from start: CGPoint, to point: CGPoint) {
        guard tool == .furniture, ar.isTracking else { return }
        if !dragStarted {
            dragStarted = true
            guard let entity = ar.furnitureEntity(at: start),
                  let floor = ar.furnitureFloorPoint(at: start) else { return }
            cancelFurniturePlacement()
            placement.selectEntity(entity)
            dragOffset = entity.position(relativeTo: nil) - floor
        }
        guard let offset = dragOffset, let floor = ar.furnitureFloorPoint(at: point) else { return }
        store.moveSelected(to: SIMD3(floor.x + offset.x, floor.y, floor.z + offset.z))
    }

    func finishDrag() {
        dragOffset = nil
        dragStarted = false
    }

    private func pickCorner(at point: CGPoint) {
        guard canPickWindow, study.window.vertices.count < WindowPolygon.requiredVertexCount else { return }
        guard let hit = ar.wallHit(at: point, on: study.window.wallAnchorID) else {
            notice = "请沿同一面已扫描的墙，按窗框顺序点选四角。"
            return
        }
        guard study.addCorner(hit.point, wallID: hit.anchorID.uuidString, camera: hit.camera) else {
            notice = "两个角太近。请选择窗框上不同的点。"
            return
        }
        notice = nil
        windowChanged()
        UISelectionFeedbackGenerator().selectionChanged()
    }

    func windowChanged() {
        sunlightScene.updateWindow(study.window)
        renderResult()
    }

    func floorChanged() {
        study.setFloor(ar.floorPlane)
        sunlightScene.updateFloor(ar.floorPlane)
        refreshVisibility()
    }

    func renderResult() {
        sunlightScene.updateResult(study.result, corners: study.window.vertices)
        refreshVisibility()
    }

    func refreshVisibility() {
        let showSun = study.result?.hasSunlight == true && (tool == .sunlight || includesSunlightInFurniture)
        ar.setSelectionHidden(captureInProgress)
        ar.setPlanesHidden(captureInProgress || !showsGuides ||
                           (tool == .sunlight && study.window.state == .confirmed))
        sunlightScene.setVisibility(
            showGuides: !captureInProgress && ar.isTracking && tool == .sunlight && ar.northAligned,
            showProjection: ar.isTracking && showSun
        )
    }

    func setCaptureInProgress(_ capturing: Bool) {
        captureInProgress = capturing
        refreshVisibility()
    }
}
