import BrilliantKit
import BrilliantKitGemini
import CoreLocation
import UIKit

/// Finds roughly where the iPhone is, during a conversation, if the user allows it.
@MainActor
final class Whereabouts: NSObject, CLLocationManagerDelegate {
    static let tool = GeminiRealtimeClient.functionDeclaration(
        name: "find_location",
        description: "Find roughly where the user is. Call this when the answer depends on where they are, "
            + "such as the weather here or places near them, and they have not said where."
    )

    enum Problem: LocalizedError {
        case notAllowed, notFound
        var errorDescription: String? {
            switch self {
            case .notAllowed: return "The user has not allowed location."
            case .notFound: return "The iPhone could not tell where it is."
            }
        }
    }

    private let manager = CLLocationManager()
    private var fix: CLLocation?
    private var failed = false
    private var place: (name: String, found: Date)?

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyReduced
    }

    private var isAllowed: Bool {
        manager.authorizationStatus == .authorizedWhenInUse || manager.authorizationStatus == .authorizedAlways
    }

    /// iOS gives no location once the phone is in a pocket, so this looks while it can. Never asks.
    func prepare() async {
        guard isAllowed, UIApplication.shared.applicationState == .active else { return }
        _ = try? await find()
    }

    /// The neighborhood and city. Asks for permission the first time.
    func find() async throws -> String {
        if let place, place.found.timeIntervalSinceNow > -900 { return place.name }
        if manager.authorizationStatus == .notDetermined {
            // iOS cannot ask while the phone is locked.
            guard UIApplication.shared.applicationState == .active else { throw Problem.notAllowed }
            manager.requestWhenInUseAuthorization()
            try await wait(20) { self.manager.authorizationStatus != .notDetermined }
        }
        guard isAllowed else { throw Problem.notAllowed }

        fix = nil
        failed = false
        manager.requestLocation()
        try await wait(8) { self.fix != nil || self.failed }
        guard let fix else { throw Problem.notFound }
        let found = try? await CLGeocoder().reverseGeocodeLocation(fix).first
        try Task.checkCancellation()
        let parts = [found?.subLocality, found?.locality, found?.administrativeArea, found?.country].compactMap { $0 }
        let name = parts.isEmpty
            ? String(format: "latitude %.2f, longitude %.2f", fix.coordinate.latitude, fix.coordinate.longitude)
            : parts.joined(separator: ", ")
        place = (name, Date())
        return name
    }

    func forget() {
        fix = nil
        place = nil
    }

    private func wait(_ seconds: Double, until done: () -> Bool) async throws {
        let limit = Date().addingTimeInterval(seconds)
        while !done(), Date() < limit { try await Task.sleep(for: .milliseconds(100)) }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        MainActor.assumeIsolated { fix = locations.last }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        MainActor.assumeIsolated { failed = true }
    }
}
