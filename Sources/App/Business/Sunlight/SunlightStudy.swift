import Foundation
import Observation
import simd

/// The calibration and clock belong to the current room, not to its presentation mode.
@MainActor
@Observable
final class SunlightStudy {
    private(set) var location: GeoLocation?
    private(set) var window: WindowPolygon
    private(set) var result: SunlightResult?
    private(set) var floor: Plane3D?
    var windowLabel = ""
    var query: SolarQuery {
        didSet { if query != oldValue { refresh() } }
    }

    private let compute: ComputeSunlightUseCase
    private var calculation: Task<Void, Never>?
    private var sequence = 0
    private var hasChosenTime = false

    init(location: GeoLocation? = nil, floor: Plane3D? = nil, window: WindowPolygon = .init(),
         query: SolarQuery? = nil, compute: ComputeSunlightUseCase = .init()) {
        self.location = location
        self.floor = floor
        self.window = window
        self.query = query ?? .localNow(in: location?.timeZone ?? .current)
        self.compute = compute
        refresh()
    }

    var timeZone: TimeZone { location?.timeZone ?? .current }
    var year: Int { query.year ?? SolarQuery.localNow(in: timeZone).year ?? 2026 }
    var date: Date { query.toLocalDate(timeZone: timeZone) }

    func setLocation(_ location: GeoLocation) {
        self.location = location
        if !hasChosenTime { query = .localNow(in: location.timeZone) }
        refresh()
    }

    func setFloor(_ floor: Plane3D?) {
        guard self.floor != floor else { return }
        self.floor = floor
        refresh()
    }

    func addCorner(_ corner: SIMD3<Float>, wallID: String, camera: SIMD3<Float>) -> Bool {
        let previousCount = window.vertices.count
        window.add(corner, wallID: wallID, cameraPosition: camera)
        return window.vertices.count != previousCount
    }

    func confirm() {
        if window.confirm() { refresh() }
    }

    func undoCorner() {
        window.undo()
        refresh()
    }

    func clearWindow() {
        window.reset()
        windowLabel = ""
        refresh()
    }

    func setClock(day: Int? = nil, minutes: Int? = nil, year: Int? = nil) {
        hasChosenTime = true
        let resolvedYear = min(max(year ?? self.year, 1901), 2099)
        let minute = min(max(minutes ?? query.hour * 60 + query.minute, 0), 1439)
        query = SolarQuery(year: resolvedYear, dayOfYear: min(max(day ?? query.dayOfYear, 1), SolarQuery.days(in: resolvedYear)),
                           hour: minute / 60, minute: minute % 60)
    }

    func setToday() {
        hasChosenTime = true
        query = .localNow(in: timeZone)
    }

    private func refresh() {
        sequence += 1
        calculation?.cancel()
        calculation = nil
        guard let location, let floor, window.state == .confirmed else {
            result = nil
            return
        }
        let value = query
        let polygon = window
        let version = sequence
        let compute = compute
        calculation = Task { [weak self] in
            // Coalesce fast slider drags and floor refinements before regenerating RealityKit meshes.
            try? await Task.sleep(for: .milliseconds(32))
            guard !Task.isCancelled else { return }
            let computed = await compute.execute(window: polygon, query: value, location: location, floor: floor)
            guard !Task.isCancelled, let self, self.sequence == version else { return }
            self.result = computed
        }
    }
}
