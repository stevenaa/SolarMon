import Foundation
import Observation
import UserNotifications

public enum RefreshInterval: Int, CaseIterable, Identifiable, Sendable, Codable {
    case oneMinute = 60
    case fiveMinutes = 300
    case fifteenMinutes = 900

    public var id: Int { rawValue }

    public var label: String {
        switch self {
        case .oneMinute: return "1m"
        case .fiveMinutes: return "5m"
        case .fifteenMinutes: return "15m"
        }
    }
}

public struct PersistedAppState: @unchecked Sendable {
    public let defaults: UserDefaults
    public let snapshotURL: URL?

    public init(defaults: UserDefaults = .standard, snapshotURL: URL? = PersistedAppState.defaultSnapshotURL()) {
        self.defaults = defaults
        self.snapshotURL = snapshotURL
    }

    public static func defaultSnapshotURL() -> URL? {
        guard let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else {
            return nil
        }
        return appSupport
            .appendingPathComponent("SolarMon", isDirectory: true)
            .appendingPathComponent("last_snapshot.json")
    }
}

@MainActor
@Observable
public final class SolarMonitorStore {
    private enum Keys {
        static let theme = "solarmon.theme"
        static let refreshInterval = "solarmon.refreshInterval"
        static let imageryChannel = "solarmon.imageryChannel"
        static let auroraHemisphere = "solarmon.auroraHemisphere"
        static let selectedTab = "solarmon.selectedTab"
        static let alertsEnabled = "solarmon.alertsEnabled"
    }

    public private(set) var snapshot: SolarDashboardSnapshot?
    public private(set) var isLoading: Bool = false
    public private(set) var errorMessage: String?

    public var theme: AppTheme {
        didSet {
            persistence.defaults.set(theme.rawValue, forKey: Keys.theme)
        }
    }

    public var refreshInterval: RefreshInterval {
        didSet {
            persistence.defaults.set(refreshInterval.rawValue, forKey: Keys.refreshInterval)
            if refreshTask != nil {
                restartAutoRefresh()
            }
        }
    }

    public var selectedImageryChannel: SolarImageryChannel {
        didSet {
            persistence.defaults.set(selectedImageryChannel.rawValue, forKey: Keys.imageryChannel)
        }
    }

    public var selectedAuroraHemisphere: AuroraHemisphere {
        didSet {
            persistence.defaults.set(selectedAuroraHemisphere.rawValue, forKey: Keys.auroraHemisphere)
        }
    }

    public var selectedTab: DashboardTab {
        didSet {
            persistence.defaults.set(selectedTab.rawValue, forKey: Keys.selectedTab)
        }
    }

    public var alertsEnabled: Bool {
        didSet {
            persistence.defaults.set(alertsEnabled, forKey: Keys.alertsEnabled)
            if alertsEnabled {
                requestNotificationPermissionIfSupported()
            }
        }
    }

    private let fetcher: any SolarDataFetching
    private let persistence: PersistedAppState
    private var refreshTask: Task<Void, Never>?
    private var lastNotifiedEventKey: String?

    public init(
        fetcher: any SolarDataFetching = NOAASWPCClient(),
        persistence: PersistedAppState = PersistedAppState()
    ) {
        self.fetcher = fetcher
        self.persistence = persistence

        if let rawTheme = persistence.defaults.string(forKey: Keys.theme),
           let savedTheme = AppTheme(rawValue: rawTheme) {
            self.theme = savedTheme
        } else {
            self.theme = .system
        }

        let rawInterval = persistence.defaults.integer(forKey: Keys.refreshInterval)
        if let savedInterval = RefreshInterval(rawValue: rawInterval) {
            self.refreshInterval = savedInterval
        } else {
            self.refreshInterval = .fiveMinutes
        }

        if let rawChannel = persistence.defaults.string(forKey: Keys.imageryChannel),
           let savedChannel = SolarImageryChannel(rawValue: rawChannel) {
            self.selectedImageryChannel = savedChannel
        } else {
            self.selectedImageryChannel = .suvi195
        }

        if let rawAurora = persistence.defaults.string(forKey: Keys.auroraHemisphere),
           let savedAurora = AuroraHemisphere(rawValue: rawAurora) {
            self.selectedAuroraHemisphere = savedAurora
        } else {
            self.selectedAuroraHemisphere = .north
        }

        if let rawTab = persistence.defaults.string(forKey: Keys.selectedTab),
           let savedTab = DashboardTab(rawValue: rawTab) {
            self.selectedTab = savedTab
        } else {
            self.selectedTab = .solarActivity
        }

        self.alertsEnabled = persistence.defaults.bool(forKey: Keys.alertsEnabled)
        self.snapshot = Self.loadCachedSnapshot(from: persistence.snapshotURL)
    }

    public func start() {
        guard refreshTask == nil else { return }
        restartAutoRefresh()
    }

    public func stop() {
        refreshTask?.cancel()
        refreshTask = nil
    }

    public func refreshNow() async {
        guard !isLoading else { return }
        isLoading = true
        errorMessage = nil

        do {
            let newSnapshot = try await fetcher.fetchDashboardSnapshot()
            self.snapshot = newSnapshot
            Self.saveCachedSnapshot(newSnapshot, to: persistence.snapshotURL)
            evaluateAlerts(for: newSnapshot)
        } catch {
            self.errorMessage = error.localizedDescription
        }

        isLoading = false
    }

    public func loadSampleData() {
        let now = Date()
        let xrays: [XRayDataPoint] = (0..<72).map { i in
            let date = now.addingTimeInterval(Double(i - 71) * 1200)
            let base = 4.5e-7
            let flare = (i >= 45 && i <= 54) ? exp(-pow(Double(i - 49), 2) / 6.0) * 1.6e-5 : 0
            return XRayDataPoint(
                timestamp: date,
                shortFlux: (base + flare) * 0.15,
                longFlux: base + flare
            )
        }

        let kpPoints: [KpDataPoint] = (0..<16).map { i in
            let date = now.addingTimeInterval(Double(i - 15) * 10800)
            let kpValues: [Double] = [1.33, 1.67, 2.0, 2.33, 3.0, 3.67, 4.33, 5.0, 4.67, 4.0, 3.33, 2.67, 2.33, 2.0, 2.33, 2.67]
            let kp = kpValues[i % kpValues.count]
            return KpDataPoint(timestamp: date, kp: kp, label: String(format: "%.2f", kp))
        }

        let windPoints: [SolarWindDataPoint] = (0..<60).map { i in
            let date = now.addingTimeInterval(Double(i - 59) * 180)
            let speed = 440.0 + sin(Double(i) / 7.0) * 35.0
            let density = 6.2 + cos(Double(i) / 5.0) * 1.8
            let bt = 7.5 + sin(Double(i) / 6.0) * 1.5
            let bz = -2.5 + cos(Double(i) / 4.0) * 3.5
            return SolarWindDataPoint(
                timestamp: date,
                speedKmS: speed,
                densityPCm3: density,
                temperatureK: 110_000,
                btNT: bt,
                bzNT: bz,
                source: "DSCOVR (Sample)"
            )
        }

        let sample = SolarDashboardSnapshot(
            fetchedAt: now,
            xraySeries: xrays,
            kpSeries: kpPoints,
            windSeries: windPoints,
            protonSeries: (0..<24).map { i in
                ProtonFluxPoint(
                    timestamp: now.addingTimeInterval(Double(i - 23) * 3600),
                    flux10MeV: 0.4 + sin(Double(i) / 4.0) * 0.2,
                    flux100MeV: 0.2
                )
            },
            flareEvents: [
                SolarFlareEvent(id: "s1", beginTime: now.addingTimeInterval(-3600 * 5), maxTime: now.addingTimeInterval(-3600 * 4.7), maxClass: "M1.6", region: 4589),
                SolarFlareEvent(id: "s2", beginTime: now.addingTimeInterval(-3600 * 14), maxTime: now.addingTimeInterval(-3600 * 13.5), maxClass: "C4.2", region: 4588)
            ],
            activeRegions: [
                SolarRegionSummary(region: 4589, observedDate: "2026-12-09", location: "S15W45", area: 320, numberOfSpots: 14, magClass: "Beta-Gamma", cEvents: 3, mEvents: 1),
                SolarRegionSummary(region: 4588, observedDate: "2026-12-09", location: "N12E22", area: 140, numberOfSpots: 6, magClass: "Beta", cEvents: 1)
            ],
            alerts: [
                SpaceWeatherAlert(id: "a1", productId: "ALTEF3", issueTime: now.addingTimeInterval(-3600 * 2), message: "ALERT: Electron 2MeV Integral Flux exceeded 1,000 pfu")
            ],
            f107Flux: F107FluxReading(timestamp: now, flux: 148.0, ninetyDayMean: 132.0),
            scales: NOAAScales(
                radioBlackout: NOAAScaleEntry(scale: 1, text: "minor"),
                solarRadiation: NOAAScaleEntry(scale: 0, text: "none"),
                geomagneticStorm: NOAAScaleEntry(scale: 0, text: "none")
            ),
            isSampleData: true
        )
        self.snapshot = sample
        self.errorMessage = nil
        Self.saveCachedSnapshot(sample, to: persistence.snapshotURL)
    }

    public var summaryHeadline: String {
        guard let snapshot else {
            return "Waiting for NOAA Space Weather telemetry..."
        }
        var parts: [String] = []
        if let flare = snapshot.currentFlareClass {
            parts.append("X-ray flux at \(flare.formatted) (\(flare.severityDescription))")
        }
        if let kp = snapshot.latestKp {
            parts.append("Geomagnetic Kp \(String(format: "%.1f", kp.kp)) (\(kp.level.rawValue))")
        }
        if let speed = snapshot.latestWindPlasma?.speedKmS {
            var windText = "Solar wind \(Int(speed.rounded())) km/s"
            if let bz = snapshot.latestWindMag?.bzNT {
                windText += String(format: ", Bz %+.1f nT", bz)
                if bz <= -5 {
                    windText += " (southward — aurora/storm favorable)"
                }
            }
            parts.append(windText)
        }
        return parts.isEmpty ? "Telemetry loaded." : parts.joined(separator: " • ")
    }

    private func restartAutoRefresh() {
        refreshTask?.cancel()
        let intervalSeconds = refreshInterval.rawValue
        refreshTask = Task { [weak self] in
            while !Task.isCancelled {
                await self?.refreshNow()
                try? await Task.sleep(for: .seconds(intervalSeconds))
            }
        }
    }

    private static func saveCachedSnapshot(_ snapshot: SolarDashboardSnapshot, to url: URL?) {
        guard let url else { return }
        do {
            try FileManager.default.createDirectory(
                at: url.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            let data = try JSONEncoder().encode(snapshot)
            try data.write(to: url, options: .atomic)
        } catch {
            // Best-effort cache write
        }
    }

    private static func loadCachedSnapshot(from url: URL?) -> SolarDashboardSnapshot? {
        guard let url, let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(SolarDashboardSnapshot.self, from: data)
    }

    private func requestNotificationPermissionIfSupported() {
        guard Bundle.main.bundleIdentifier != nil else { return }
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }

    private func evaluateAlerts(for snapshot: SolarDashboardSnapshot) {
        guard alertsEnabled, Bundle.main.bundleIdentifier != nil else { return }

        var reasons: [String] = []
        if let flare = snapshot.currentFlareClass, flare.letter >= .M {
            reasons.append("Solar Flare \(flare.formatted)")
        }
        if let kp = snapshot.latestKp, kp.kp >= 5.0 {
            reasons.append(String(format: "Geomagnetic Storm Kp %.1f", kp.kp))
        }
        if let bz = snapshot.latestWindMag?.bzNT, bz <= -10.0 {
            reasons.append(String(format: "Strong Southward IMF Bz %+.1f nT", bz))
        }

        guard !reasons.isEmpty else { return }
        let key = reasons.joined(separator: "|")
        guard key != lastNotifiedEventKey else { return }
        lastNotifiedEventKey = key

        let content = UNMutableNotificationContent()
        content.title = "SolarMon Space Weather Alert"
        content.body = reasons.joined(separator: " • ")
        content.sound = .default

        let request = UNNotificationRequest(
            identifier: "solarmon.alert.\(Int(Date().timeIntervalSince1970))",
            content: content,
            trigger: nil
        )
        UNUserNotificationCenter.current().add(request)
    }
}
