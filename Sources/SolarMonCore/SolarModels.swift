import Foundation

public enum AppTheme: String, CaseIterable, Identifiable, Sendable, Codable {
    case system = "System"
    case light = "Light"
    case dark = "Dark"

    public var id: String { rawValue }
}

/// Solar X-ray flare classification based on GOES 0.1–0.8 nm (XRS-B) flux in W/m².
public struct FlareClassification: Sendable, Equatable, Codable {
    public enum Letter: String, Sendable, CaseIterable, Comparable, Codable {
        case A, B, C, M, X

        public static func < (lhs: Letter, rhs: Letter) -> Bool {
            let order: [Letter] = [.A, .B, .C, .M, .X]
            return order.firstIndex(of: lhs)! < order.firstIndex(of: rhs)!
        }
    }

    public let letter: Letter
    public let value: Double

    public init(letter: Letter, value: Double) {
        self.letter = letter
        self.value = value
    }

    /// Computes flare class from flux in W/m² (e.g., 1.4e-6 -> C1.4).
    public init(flux: Double) {
        let clamped = max(flux, 1e-9)
        if clamped >= 1e-4 {
            self.letter = .X
            self.value = clamped / 1e-4
        } else if clamped >= 1e-5 {
            self.letter = .M
            self.value = clamped / 1e-5
        } else if clamped >= 1e-6 {
            self.letter = .C
            self.value = clamped / 1e-6
        } else if clamped >= 1e-7 {
            self.letter = .B
            self.value = clamped / 1e-7
        } else {
            self.letter = .A
            self.value = clamped / 1e-8
        }
    }

    public var formatted: String {
        String(format: "%@%.1f", letter.rawValue, value)
    }

    public var severityDescription: String {
        switch letter {
        case .A, .B: return "Quiet"
        case .C: return "Minor"
        case .M: return "Moderate (R1–R2)"
        case .X: return "Strong–Extreme (R3–R5)"
        }
    }
}

/// Geomagnetic storm classification derived from Planetary Kp index.
public enum GeomagneticLevel: String, Sendable, CaseIterable, Codable {
    case quiet = "Quiet"
    case unsettled = "Unsettled"
    case g1Minor = "G1 Minor"
    case g2Moderate = "G2 Moderate"
    case g3Strong = "G3 Strong"
    case g4Severe = "G4 Severe"
    case g5Extreme = "G5 Extreme"

    public init(kp: Double) {
        switch kp {
        case ..<4.0: self = .quiet
        case 4.0..<5.0: self = .unsettled
        case 5.0..<6.0: self = .g1Minor
        case 6.0..<7.0: self = .g2Moderate
        case 7.0..<8.0: self = .g3Strong
        case 8.0..<9.0: self = .g4Severe
        default: self = .g5Extreme
        }
    }

    public var isStorm: Bool {
        switch self {
        case .quiet, .unsettled: return false
        default: return true
        }
    }
}

public struct XRayDataPoint: Sendable, Identifiable, Equatable, Codable {
    public let id: Date
    public let timestamp: Date
    public let shortFlux: Double? // 0.05-0.4 nm
    public let longFlux: Double   // 0.1-0.8 nm (primary flare classification channel)

    public init(timestamp: Date, shortFlux: Double? = nil, longFlux: Double) {
        self.id = timestamp
        self.timestamp = timestamp
        self.shortFlux = shortFlux
        self.longFlux = longFlux
    }

    public var log10LongFlux: Double {
        log10(max(longFlux, 1e-9))
    }
}

public struct KpDataPoint: Sendable, Identifiable, Equatable, Codable {
    public let id: Date
    public let timestamp: Date
    public let kp: Double
    public let label: String?
    public let isForecast: Bool

    public init(timestamp: Date, kp: Double, label: String? = nil, isForecast: Bool = false) {
        self.id = timestamp
        self.timestamp = timestamp
        self.kp = kp
        self.label = label
        self.isForecast = isForecast
    }

    public var level: GeomagneticLevel {
        GeomagneticLevel(kp: kp)
    }
}

public struct ProtonFluxPoint: Sendable, Identifiable, Equatable, Codable {
    public let id: Date
    public let timestamp: Date
    public let flux10MeV: Double
    public let flux100MeV: Double?

    public init(timestamp: Date, flux10MeV: Double, flux100MeV: Double? = nil) {
        self.id = timestamp
        self.timestamp = timestamp
        self.flux10MeV = flux10MeV
        self.flux100MeV = flux100MeV
    }

    public var log10Flux10MeV: Double {
        log10(max(flux10MeV, 1e-2))
    }
}

public struct SolarFlareEvent: Sendable, Identifiable, Equatable, Codable {
    public let id: String
    public let beginTime: Date
    public let maxTime: Date?
    public let endTime: Date?
    public let maxClass: String
    public let beginClass: String?
    public let region: Int?

    public init(
        id: String,
        beginTime: Date,
        maxTime: Date? = nil,
        endTime: Date? = nil,
        maxClass: String,
        beginClass: String? = nil,
        region: Int? = nil
    ) {
        self.id = id
        self.beginTime = beginTime
        self.maxTime = maxTime
        self.endTime = endTime
        self.maxClass = maxClass
        self.beginClass = beginClass
        self.region = region
    }
}

public struct SolarRegionSummary: Sendable, Identifiable, Equatable, Codable {
    public var id: Int { region }
    public let region: Int
    public let observedDate: String
    public let location: String
    public let area: Int?
    public let numberOfSpots: Int?
    public let magClass: String?
    public let cEvents: Int
    public let mEvents: Int
    public let xEvents: Int

    public init(
        region: Int,
        observedDate: String,
        location: String,
        area: Int? = nil,
        numberOfSpots: Int? = nil,
        magClass: String? = nil,
        cEvents: Int = 0,
        mEvents: Int = 0,
        xEvents: Int = 0
    ) {
        self.region = region
        self.observedDate = observedDate
        self.location = location
        self.area = area
        self.numberOfSpots = numberOfSpots
        self.magClass = magClass
        self.cEvents = cEvents
        self.mEvents = mEvents
        self.xEvents = xEvents
    }
}

public struct SpaceWeatherAlert: Sendable, Identifiable, Equatable, Codable {
    public let id: String
    public let productId: String
    public let issueTime: Date?
    public let message: String

    public init(id: String, productId: String, issueTime: Date?, message: String) {
        self.id = id
        self.productId = productId
        self.issueTime = issueTime
        self.message = message
    }

    public var headline: String {
        let lines = message
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        if let alertLine = lines.first(where: {
            $0.hasPrefix("ALERT:") || $0.hasPrefix("WARNING:") || $0.hasPrefix("WATCH:") ||
            $0.hasPrefix("CONTINUED ALERT:") || $0.hasPrefix("SUMMARY:")
        }) {
            return alertLine
        }
        return lines.first ?? productId
    }
}

public struct F107FluxReading: Sendable, Equatable, Codable {
    public let timestamp: Date
    public let flux: Double
    public let ninetyDayMean: Double?

    public init(timestamp: Date, flux: Double, ninetyDayMean: Double? = nil) {
        self.timestamp = timestamp
        self.flux = flux
        self.ninetyDayMean = ninetyDayMean
    }
}

public struct SolarWindDataPoint: Sendable, Identifiable, Equatable, Codable {
    public let id: Date
    public let timestamp: Date
    public let speedKmS: Double?
    public let densityPCm3: Double?
    public let temperatureK: Double?
    public let btNT: Double?
    public let bzNT: Double?
    public let source: String?

    public init(
        timestamp: Date,
        speedKmS: Double? = nil,
        densityPCm3: Double? = nil,
        temperatureK: Double? = nil,
        btNT: Double? = nil,
        bzNT: Double? = nil,
        source: String? = nil
    ) {
        self.id = timestamp
        self.timestamp = timestamp
        self.speedKmS = speedKmS
        self.densityPCm3 = densityPCm3
        self.temperatureK = temperatureK
        self.btNT = btNT
        self.bzNT = bzNT
        self.source = source
    }
}

public struct NOAAScaleEntry: Sendable, Equatable, Codable {
    public let scale: Int
    public let text: String

    public init(scale: Int, text: String) {
        self.scale = scale
        self.text = text
    }
}

public struct NOAAScales: Sendable, Equatable, Codable {
    public let radioBlackout: NOAAScaleEntry // R-scale
    public let solarRadiation: NOAAScaleEntry // S-scale
    public let geomagneticStorm: NOAAScaleEntry // G-scale
    public let dateStamp: String?
    public let timeStamp: String?

    public init(
        radioBlackout: NOAAScaleEntry,
        solarRadiation: NOAAScaleEntry,
        geomagneticStorm: NOAAScaleEntry,
        dateStamp: String? = nil,
        timeStamp: String? = nil
    ) {
        self.radioBlackout = radioBlackout
        self.solarRadiation = solarRadiation
        self.geomagneticStorm = geomagneticStorm
        self.dateStamp = dateStamp
        self.timeStamp = timeStamp
    }

    public static let quiet = NOAAScales(
        radioBlackout: NOAAScaleEntry(scale: 0, text: "none"),
        solarRadiation: NOAAScaleEntry(scale: 0, text: "none"),
        geomagneticStorm: NOAAScaleEntry(scale: 0, text: "none")
    )
}

public struct SolarDashboardSnapshot: Sendable, Equatable, Codable {
    public let fetchedAt: Date
    public let xraySeries: [XRayDataPoint]
    public let kpSeries: [KpDataPoint]
    public let windSeries: [SolarWindDataPoint]
    public let protonSeries: [ProtonFluxPoint]
    public let flareEvents: [SolarFlareEvent]
    public let activeRegions: [SolarRegionSummary]
    public let alerts: [SpaceWeatherAlert]
    public let f107Flux: F107FluxReading?
    public let scales: NOAAScales
    public let isSampleData: Bool

    public init(
        fetchedAt: Date,
        xraySeries: [XRayDataPoint],
        kpSeries: [KpDataPoint],
        windSeries: [SolarWindDataPoint],
        protonSeries: [ProtonFluxPoint] = [],
        flareEvents: [SolarFlareEvent] = [],
        activeRegions: [SolarRegionSummary] = [],
        alerts: [SpaceWeatherAlert] = [],
        f107Flux: F107FluxReading? = nil,
        scales: NOAAScales,
        isSampleData: Bool = false
    ) {
        self.fetchedAt = fetchedAt
        self.xraySeries = xraySeries
        self.kpSeries = kpSeries
        self.windSeries = windSeries
        self.protonSeries = protonSeries
        self.flareEvents = flareEvents
        self.activeRegions = activeRegions
        self.alerts = alerts
        self.f107Flux = f107Flux
        self.scales = scales
        self.isSampleData = isSampleData
    }

    public var latestXRay: XRayDataPoint? { xraySeries.last }
    public var latestKp: KpDataPoint? {
        kpSeries.last(where: { !$0.isForecast }) ?? kpSeries.last
    }
    public var latestProton: ProtonFluxPoint? { protonSeries.last }
    public var latestWind: SolarWindDataPoint? {
        windSeries.last(where: { $0.speedKmS != nil || $0.bzNT != nil })
    }
    public var latestWindPlasma: SolarWindDataPoint? {
        windSeries.last(where: { $0.speedKmS != nil })
    }
    public var latestWindMag: SolarWindDataPoint? {
        windSeries.last(where: { $0.bzNT != nil || $0.btNT != nil })
    }

    public var currentFlareClass: FlareClassification? {
        guard let flux = latestXRay?.longFlux else { return nil }
        return FlareClassification(flux: flux)
    }

    public var peak24hFlareClass: FlareClassification? {
        guard let maxFlux = xraySeries.map(\.longFlux).max() else { return nil }
        return FlareClassification(flux: maxFlux)
    }

    public var currentGeomagneticLevel: GeomagneticLevel? {
        guard let kp = latestKp?.kp else { return nil }
        return GeomagneticLevel(kp: kp)
    }
}

public enum SolarImageryChannel: String, CaseIterable, Identifiable, Sendable, Codable {
    case suvi195 = "SUVI 195 Å (Corona)"
    case suvi131 = "SUVI 131 Å (Flares)"
    case suvi304 = "SUVI 304 Å (Filaments)"
    case sdoHMI = "SDO HMI (Sunspots)"
    case lascoC2 = "LASCO C2 (CME Inner)"
    case lascoC3 = "LASCO C3 (CME Outer)"

    public var id: String { rawValue }

    public var imageURL: URL {
        switch self {
        case .suvi195:
            return URL(string: "https://services.swpc.noaa.gov/images/animations/suvi/primary/195/latest.png")!
        case .suvi131:
            return URL(string: "https://services.swpc.noaa.gov/images/animations/suvi/primary/131/latest.png")!
        case .suvi304:
            return URL(string: "https://services.swpc.noaa.gov/images/animations/suvi/primary/304/latest.png")!
        case .sdoHMI:
            return URL(string: "https://sdo.gsfc.nasa.gov/assets/img/latest/latest_512_HMIB.jpg")!
        case .lascoC2:
            return URL(string: "https://soho.nascom.nasa.gov/data/realtime/c2/512/latest.jpg")!
        case .lascoC3:
            return URL(string: "https://soho.nascom.nasa.gov/data/realtime/c3/512/latest.jpg")!
        }
    }

    public var caption: String {
        switch self {
        case .suvi195:
            return "GOES SUVI 195 Å highlights coronal holes and active regions."
        case .suvi131:
            return "GOES SUVI 131 Å isolates hot flare plasma (~10 MK)."
        case .suvi304:
            return "GOES SUVI 304 Å shows chromosphere, prominences, and filaments."
        case .sdoHMI:
            return "NASA SDO HMI continuum/magnetogram reveals sunspot groups."
        case .lascoC2:
            return "SOHO LASCO C2 coronagraph (1.5–6 solar radii) for CMEs."
        case .lascoC3:
            return "SOHO LASCO C3 wide-field coronagraph (3.7–30 solar radii)."
        }
    }
}

public enum AuroraHemisphere: String, CaseIterable, Identifiable, Sendable, Codable {
    case north = "Northern Hemisphere"
    case south = "Southern Hemisphere"

    public var id: String { rawValue }

    public var imageURL: URL {
        switch self {
        case .north:
            return URL(string: "https://services.swpc.noaa.gov/images/aurora-forecast-northern-hemisphere.jpg")!
        case .south:
            return URL(string: "https://services.swpc.noaa.gov/images/aurora-forecast-southern-hemisphere.jpg")!
        }
    }

    public var caption: String {
        switch self {
        case .north:
            return "NOAA OVATION Aurora Oval — North America, Europe & Asia."
        case .south:
            return "NOAA OVATION Aurora Oval — Antarctica, Australia & NZ."
        }
    }
}
