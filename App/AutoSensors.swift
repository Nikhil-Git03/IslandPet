import CoreLocation
import Foundation
import UIKit

/// Battery glance for the automatic charger / low-battery / wake-up senses.
@MainActor
enum BatteryReader {
    static func read() -> (level: Float, charging: Bool)? {
        let device = UIDevice.current
        device.isBatteryMonitoringEnabled = true
        guard device.batteryState != .unknown else { return nil }
        return (device.batteryLevel, device.batteryState == .charging || device.batteryState == .full)
    }
}

/// Where "home" is. Only this one spot is stored, on the phone.
struct HomeSpot: Codable {
    var latitude: Double
    var longitude: Double
}

/// Automatic leave/arrive-home sense using iOS geofencing (region
/// monitoring). iOS wakes IslandPet when you cross the boundary, even if the
/// app is closed. No location history is kept and nothing leaves the phone.
final class HomeSensor: NSObject, CLLocationManagerDelegate {
    static let shared = HomeSensor()

    private let manager = CLLocationManager()
    private let regionID = "islandpet.home"
    private let radius: CLLocationDistance = 150
    private var settingHome = false

    /// Called on the main thread when the home spot or permission changes.
    var onChange: (() -> Void)?
    var onError: ((String) -> Void)?

    private override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyNearestTenMeters
    }

    var home: HomeSpot? { PetStore.read(HomeSpot.self, "home.json") }

    var hasAlways: Bool { manager.authorizationStatus == .authorizedAlways }

    var statusText: String {
        guard home != nil else { return "Not set" }
        switch manager.authorizationStatus {
        case .authorizedAlways: return "On: senses leaving and arriving automatically"
        case .authorizedWhenInUse: return "Needs \"Always\" location to work in the background"
        default: return "Location is off for IslandPet"
        }
    }

    /// One tap: use the current spot as home.
    func setHomeHere() {
        settingHome = true
        switch manager.authorizationStatus {
        case .notDetermined:
            manager.requestWhenInUseAuthorization()
        case .authorizedWhenInUse:
            manager.requestAlwaysAuthorization()
            manager.requestLocation()
        case .authorizedAlways:
            manager.requestLocation()
        default:
            settingHome = false
            onError?("Location is off for IslandPet. Turn it on in Settings › Apps › IslandPet › Location › Always.")
        }
    }

    func forgetHome() {
        for region in manager.monitoredRegions where region.identifier == regionID {
            manager.stopMonitoring(for: region)
        }
        try? FileManager.default.removeItem(at: PetStore.folder.appendingPathComponent("home.json"))
        onChange?()
    }

    private func monitor(_ spot: HomeSpot) {
        for region in manager.monitoredRegions where region.identifier == regionID {
            manager.stopMonitoring(for: region)
        }
        let region = CLCircularRegion(center: CLLocationCoordinate2D(latitude: spot.latitude, longitude: spot.longitude),
                                      radius: radius, identifier: regionID)
        region.notifyOnEntry = true
        region.notifyOnExit = true
        manager.startMonitoring(for: region)
    }

    // MARK: CLLocationManagerDelegate

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        if settingHome {
            if status == .authorizedWhenInUse {
                manager.requestAlwaysAuthorization()
                manager.requestLocation()
            } else if status == .authorizedAlways {
                manager.requestLocation()
            }
        }
        DispatchQueue.main.async { self.onChange?() }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard settingHome, let location = locations.last else { return }
        settingHome = false
        let spot = HomeSpot(latitude: location.coordinate.latitude, longitude: location.coordinate.longitude)
        PetStore.write(spot, "home.json")
        monitor(spot)
        Task { await PetEngine.senseHome(arriving: true) }   // you're home right now
        DispatchQueue.main.async { self.onChange?() }
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        guard settingHome else { return }
        settingHome = false
        DispatchQueue.main.async {
            self.onError?("Couldn't get your location. Try again in a moment.")
        }
    }

    func locationManager(_ manager: CLLocationManager, didEnterRegion region: CLRegion) {
        guard region.identifier == regionID else { return }
        Task { await PetEngine.senseHome(arriving: true) }
    }

    func locationManager(_ manager: CLLocationManager, didExitRegion region: CLRegion) {
        guard region.identifier == regionID else { return }
        Task { await PetEngine.senseHome(arriving: false) }
    }
}
