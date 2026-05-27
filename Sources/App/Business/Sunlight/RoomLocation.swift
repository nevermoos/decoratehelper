import CoreLocation
import Foundation

/// One location request at a time. The permission dialog and the fix have separate lifecycles.
@MainActor
final class RoomLocation: NSObject {
    enum Outcome {
        case resolved(GeoLocation)
        case denied
        case unavailable
    }

    private let manager = CLLocationManager()
    private var request: CheckedContinuation<Outcome, Never>?
    private var timeout: Task<Void, Never>?
    private var requestedFix = false

    override init() {
        super.init()
        manager.desiredAccuracy = kCLLocationAccuracyKilometer
        manager.delegate = self
    }

    func resolve() async -> Outcome {
        guard request == nil, !Task.isCancelled else { return .unavailable }
        return await withTaskCancellationHandler {
            await withCheckedContinuation { continuation in
                request = continuation
                switch manager.authorizationStatus {
                case .notDetermined: manager.requestWhenInUseAuthorization()
                default: authorizationChanged()
                }
            }
        } onCancel: {
            Task { @MainActor in self.finish(.unavailable) }
        }
    }

    private func authorizationChanged() {
        guard request != nil else { return }
        switch manager.authorizationStatus {
        case .notDetermined: break
        case .authorizedAlways, .authorizedWhenInUse:
            guard !requestedFix else { return }
            requestedFix = true
            manager.requestLocation()
            timeout = Task { [weak self] in
                try? await Task.sleep(for: .seconds(12))
                guard !Task.isCancelled else { return }
                self?.finish(.unavailable)
            }
        default:
            finish(.denied)
        }
    }

    private func finish(_ outcome: Outcome) {
        guard let continuation = request else { return }
        request = nil
        timeout?.cancel()
        timeout = nil
        requestedFix = false
        manager.stopUpdatingLocation()
        continuation.resume(returning: outcome)
    }
}

extension RoomLocation: @preconcurrency CLLocationManagerDelegate {
    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) { authorizationChanged() }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let fix = locations.last(where: {
            $0.horizontalAccuracy >= 0 && CLLocationCoordinate2DIsValid($0.coordinate)
                && abs($0.timestamp.timeIntervalSinceNow) <= 120
        }) else {
            finish(.unavailable)
            return
        }
        finish(.resolved(.init(latitude: fix.coordinate.latitude, longitude: fix.coordinate.longitude,
                               timeZone: .autoupdatingCurrent)))
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) { finish(.unavailable) }
}
