import CoreLocation
import Foundation
import UserNotifications

/// Sunset time from date and position (the standard "sunrise equation").
enum SunCalculator {
    static func sunset(on date: Date, latitude: Double, longitude: Double) -> Date? {
        func rad(_ degrees: Double) -> Double { degrees * .pi / 180 }

        let julianDate = date.timeIntervalSince1970 / 86_400 + 2_440_587.5
        // Solar noon nearest to `date` at this longitude.
        let n = (julianDate - 2_451_545.0 + longitude / 360).rounded()
        let meanSolarTime = n - longitude / 360
        let anomaly = (357.5291 + 0.98560028 * meanSolarTime).truncatingRemainder(dividingBy: 360)
        let center = 1.9148 * sin(rad(anomaly)) + 0.02 * sin(rad(2 * anomaly)) + 0.0003 * sin(rad(3 * anomaly))
        let eclipticLongitude = (anomaly + center + 180 + 102.9372).truncatingRemainder(dividingBy: 360)
        let transit = 2_451_545.0 + meanSolarTime
            + 0.0053 * sin(rad(anomaly))
            - 0.0069 * sin(rad(2 * eclipticLongitude))
        let sinDeclination = sin(rad(eclipticLongitude)) * sin(rad(23.4397))
        let cosDeclination = cos(asin(sinDeclination))
        let cosHourAngle = (sin(rad(-0.833)) - sin(rad(latitude)) * sinDeclination)
            / (cos(rad(latitude)) * cosDeclination)
        // Midnight sun or polar night: no sunset today.
        guard cosHourAngle >= -1, cosHourAngle <= 1 else { return nil }
        let hourAngle = acos(cosHourAngle) * 180 / .pi
        let sunsetJulian = transit + hourAngle / 360
        return Date(timeIntervalSince1970: (sunsetJulian - 2_440_587.5) * 86_400)
    }
}

/// Schedules a local notification an hour before sunset for the coming week.
/// Location is read once, on the phone, and is never sent anywhere.
final class GoldenHourAlerts: NSObject, ObservableObject, CLLocationManagerDelegate {
    @Published private(set) var isEnabled: Bool
    @Published private(set) var nextGoldenHour: Date?
    @Published private(set) var problem: String?

    private let manager = CLLocationManager()
    private let defaults: UserDefaults
    private let key = "goldenHourAlerts"
    private let dayCount = 7

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        isEnabled = defaults.bool(forKey: key)
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyKilometer
    }

    func setEnabled(_ enabled: Bool) {
        isEnabled = enabled
        defaults.set(enabled, forKey: key)
        problem = nil
        if enabled {
            UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { [weak self] granted, _ in
                DispatchQueue.main.async {
                    if !granted { self?.problem = "Notifications are off for Atelier. Turn them on in Settings." }
                    self?.refresh()
                }
            }
        } else {
            nextGoldenHour = nil
            UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: identifiers)
        }
    }

    /// Re-plans the week's alerts from the current location. Call on launch.
    func refresh() {
        guard isEnabled else { return }
        switch manager.authorizationStatus {
        case .notDetermined:
            manager.requestWhenInUseAuthorization()
        case .authorizedWhenInUse, .authorizedAlways:
            manager.requestLocation()
        default:
            problem = "Location is off for Atelier, so sunset times cannot be worked out."
        }
    }

    private var identifiers: [String] {
        (0..<dayCount).map { "golden-hour-\($0)" }
    }

    // MARK: CLLocationManagerDelegate

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        guard isEnabled else { return }
        switch manager.authorizationStatus {
        case .authorizedWhenInUse, .authorizedAlways:
            manager.requestLocation()
        case .denied, .restricted:
            problem = "Location is off for Atelier, so sunset times cannot be worked out."
        default:
            break
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.last else { return }
        schedule(latitude: location.coordinate.latitude, longitude: location.coordinate.longitude)
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        problem = "Your location could not be found. Alerts will be planned next time you open Atelier."
    }

    private func schedule(latitude: Double, longitude: Double) {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: identifiers)

        let calendar = Calendar.current
        let now = Date()
        var upcoming: [Date] = []

        for day in 0..<dayCount {
            guard let dayDate = calendar.date(byAdding: .day, value: day, to: now),
                  let noon = calendar.date(bySettingHour: 12, minute: 0, second: 0, of: dayDate),
                  let sunset = SunCalculator.sunset(on: noon, latitude: latitude, longitude: longitude) else {
                continue
            }
            // Golden hour is roughly the last hour of sun; alert as it begins.
            let start = sunset.addingTimeInterval(-3_600)
            guard start > now else { continue }
            upcoming.append(start)

            let content = UNMutableNotificationContent()
            content.title = "Golden hour is starting"
            content.body = "The sun sets at \(sunset.formatted(date: .omitted, time: .shortened)). Warm, low light for the next hour."
            content.sound = .default
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: start.timeIntervalSince(now), repeats: false)
            center.add(UNNotificationRequest(identifier: identifiers[day], content: content, trigger: trigger))
        }

        nextGoldenHour = upcoming.first
        problem = nil
    }
}
