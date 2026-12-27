import Combine
import CoreLocation
import Foundation
import SwiftUI

/// 解析定位与天气，决定主界面背景氛围。
@MainActor
public final class WeatherBackdropController: NSObject, ObservableObject {
    public static let shared = WeatherBackdropController()

    @Published public private(set) var kind: WeatherBackdropKind = .clear
    @Published public private(set) var usingLiveWeather = false
    /// 定位拒绝或受限时为 true；UI 展示「未通天地气机，异象随缘」。
    @Published public private(set) var locationAccessDenied = false
    @Published public private(set) var omenCaption: String? = nil

    private let locationManager = CLLocationManager()
    private var locationContinuation: CheckedContinuation<CLLocation?, Never>?
    private var authContinuation: CheckedContinuation<Bool, Never>?
    private static let randomDayKey = "weather.backdrop.random.day"
    private static let randomKindKey = "weather.backdrop.random.kind"

    private override init() {
        super.init()
        locationManager.desiredAccuracy = kCLLocationAccuracyKilometer
        locationManager.delegate = self
        kind = Self.loadOrCreateRandomKind()
    }

    private var fetchedAt: Date?
    private var refreshing = false
    private var enabled: Bool { UserDefaults.standard.bool(forKey: "weather.live") }

    public func refresh() async {
        guard enabled else {
            fetchedAt = nil
            omenCaption = nil
            applyRandomFallback()
            return
        }
        guard !refreshing else { return }
        refreshing = true
        defer { refreshing = false }
        #if DEBUG
        if ProcessInfo.processInfo.environment["XCODE_RUNNING_FOR_PREVIEWS"] == "1" { return }
        #endif

        switch locationManager.authorizationStatus {
        case .notDetermined:
            let granted = await requestAuthorization()
            if granted {
                locationAccessDenied = false
                omenCaption = nil
                await fetchLiveWeather()
            } else {
                applyDeniedFallback()
            }
        case .authorizedAlways, .authorizedWhenInUse:
            locationAccessDenied = false
            omenCaption = nil
            if let fetchedAt, Date().timeIntervalSince(fetchedAt) < 1800 { return }
            await fetchLiveWeather()
        case .denied, .restricted:
            applyDeniedFallback()
        @unknown default:
            applyDeniedFallback()
        }
    }

    private func applyDeniedFallback() {
        fetchedAt = nil
        locationAccessDenied = true
        omenCaption = CultivationCopy.locationDeniedOmen
        applyRandomFallback()
    }

    private func requestAuthorization() async -> Bool {
        await withCheckedContinuation { cont in
            authContinuation?.resume(returning: false)
            authContinuation = cont
            locationManager.requestWhenInUseAuthorization()
        }
    }

    private func fetchLiveWeather() async {
        guard enabled, let location = await requestLocation(), enabled else {
            applyRandomFallback()
            return
        }
        do {
            let fetched = try await Self.fetchOpenMeteo(
                latitude: (location.coordinate.latitude * 10).rounded() / 10,
                longitude: (location.coordinate.longitude * 10).rounded() / 10
            )
            guard enabled else { return }
            fetchedAt = Date()
            withAnimation(.easeInOut(duration: 0.5)) {
                kind = fetched
                usingLiveWeather = true
            }
        } catch {
            applyRandomFallback()
        }
    }

    private func applyRandomFallback() {
        let next = Self.loadOrCreateRandomKind()
        withAnimation(.easeInOut(duration: 0.5)) {
            kind = next
            usingLiveWeather = false
        }
    }

    private func requestLocation() async -> CLLocation? {
        if let cached = locationManager.location,
           abs(cached.timestamp.timeIntervalSinceNow) < 600 {
            return cached
        }
        return await withCheckedContinuation { cont in
            locationContinuation?.resume(returning: nil)
            locationContinuation = cont
            locationManager.requestLocation()
        }
    }

    private static func loadOrCreateRandomKind() -> WeatherBackdropKind {
        let day = CultivationPersistence.dayKey()
        let defaults = UserDefaults.standard
        if defaults.string(forKey: randomDayKey) == day,
           let raw = defaults.string(forKey: randomKindKey),
           let kind = WeatherBackdropKind(rawValue: raw) {
            return kind
        }
        let kind = WeatherBackdropKind.random()
        defaults.set(day, forKey: randomDayKey)
        defaults.set(kind.rawValue, forKey: randomKindKey)
        return kind
    }

    private static func fetchOpenMeteo(latitude: Double, longitude: Double) async throws -> WeatherBackdropKind {
        var components = URLComponents(string: "https://api.open-meteo.com/v1/forecast")!
        components.queryItems = [
            URLQueryItem(name: "latitude", value: String(latitude)),
            URLQueryItem(name: "longitude", value: String(longitude)),
            URLQueryItem(name: "current", value: "weather_code,is_day"),
            URLQueryItem(name: "timezone", value: "auto")
        ]
        guard let url = components.url else { throw URLError(.badURL) }
        let (data, response) = try await URLSession.shared.data(for: URLRequest(url: url, timeoutInterval: 6))
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            throw URLError(.badServerResponse)
        }
        let decoded = try JSONDecoder().decode(OpenMeteoResponse.self, from: data)
        return WeatherBackdropKind.from(wmoCode: decoded.current.weather_code, isDay: decoded.current.is_day == 1)
    }
}

extension WeatherBackdropController: CLLocationManagerDelegate {
    nonisolated public func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        Task { @MainActor in
            guard let authContinuation else { return }
            switch manager.authorizationStatus {
            case .notDetermined:
                return
            case .authorizedAlways, .authorizedWhenInUse:
                authContinuation.resume(returning: true)
                self.authContinuation = nil
            case .denied, .restricted:
                authContinuation.resume(returning: false)
                self.authContinuation = nil
            @unknown default:
                authContinuation.resume(returning: false)
                self.authContinuation = nil
            }
        }
    }

    nonisolated public func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        Task { @MainActor in
            locationContinuation?.resume(returning: locations.last)
            locationContinuation = nil
        }
    }

    nonisolated public func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        Task { @MainActor in
            locationContinuation?.resume(returning: nil)
            locationContinuation = nil
        }
    }
}

private struct OpenMeteoResponse: Decodable {
    struct Current: Decodable {
        var weather_code: Int
        var is_day: Int
    }
    var current: Current
}
