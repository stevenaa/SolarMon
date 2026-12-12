import Foundation

public enum DashboardTab: String, CaseIterable, Identifiable, Sendable, Codable {
    case solarActivity = "Solar Activity"
    case imageryAurora = "Solar & Aurora"
    case radioPropagation = "Radio Propagation"

    public var id: String { rawValue }
}

public enum PropagationCondition: String, Sendable, Equatable, Codable {
    case good = "Good"
    case fair = "Fair"
    case poor = "Poor"
    case blackout = "Blackout"
}

public struct HFBandCondition: Sendable, Identifiable, Equatable {
    public var id: String { bandName }
    public let bandName: String
    public let frequencyRange: String
    public let dayCondition: PropagationCondition
    public let nightCondition: PropagationCondition
    public let notes: String

    public init(
        bandName: String,
        frequencyRange: String,
        dayCondition: PropagationCondition,
        nightCondition: PropagationCondition,
        notes: String
    ) {
        self.bandName = bandName
        self.frequencyRange = frequencyRange
        self.dayCondition = dayCondition
        self.nightCondition = nightCondition
        self.notes = notes
    }
}

public struct VLFTransmitter: Sendable, Identifiable, Equatable {
    public var id: String { callsign }
    public let callsign: String
    public let frequencyKHz: String
    public let location: String
    public let sidStatus: String

    public init(callsign: String, frequencyKHz: String, location: String, sidStatus: String) {
        self.callsign = callsign
        self.frequencyKHz = frequencyKHz
        self.location = location
        self.sidStatus = sidStatus
    }
}

public struct RadioPropagationReport: Sendable, Equatable {
    public static let drapGlobalURL = URL(string: "https://services.swpc.noaa.gov/images/d-rap/global.png")!

    public let f107: Double?
    public let kp: Double?
    public let rScale: Int
    public let sScale: Int
    public let dRegionAbsorption: String
    public let geomagneticNoise: String
    public let mufSummary: String
    public let bands: [HFBandCondition]
    public let vlfTransmitters: [VLFTransmitter]

    public static func evaluate(from snapshot: SolarDashboardSnapshot?) -> RadioPropagationReport {
        let f107 = snapshot?.f107Flux?.flux
        let kp = snapshot?.latestKp?.kp
        let rScale = snapshot?.scales.radioBlackout.scale ?? 0
        let sScale = snapshot?.scales.solarRadiation.scale ?? 0

        let flux = f107 ?? 110.0
        let kpVal = kp ?? 2.0

        let dRegion: String = switch rScale {
        case 0: "Normal (R0)"
        case 1: "Minor Day-Side (R1)"
        case 2: "Moderate Day-Side (R2)"
        case 3: "Strong Blackout (R3)"
        case 4: "Severe Blackout (R4)"
        default: "Extreme Blackout (R5)"
        }

        let geoNoise: String = switch kpVal {
        case ..<3.0: "Low (S0–S1)"
        case 3.0..<4.0: "Moderate (Unsettled)"
        case 4.0..<5.0: "Elevated (Active)"
        default: "High (Geomagnetic Storm)"
        }

        let mufSummary: String
        if rScale >= 3 {
            mufSummary = "Sunlit HF degraded by R\(rScale) blackout"
        } else if flux >= 160 && kpVal < 4 {
            mufSummary = "~28–32+ MHz (10m/12m wide open)"
        } else if flux >= 115 && kpVal < 4 {
            mufSummary = "~21–28 MHz (15m/12m favorable)"
        } else if flux >= 85 {
            mufSummary = "~14–21 MHz (20m/17m reliable)"
        } else {
            mufSummary = "~7–14 MHz (40m/20m primary)"
        }

        func degraded(_ base: PropagationCondition, steps: Int) -> PropagationCondition {
            let order: [PropagationCondition] = [.good, .fair, .poor, .blackout]
            let idx = order.firstIndex(of: base) ?? 0
            return order[min(idx + steps, order.count - 1)]
        }

        let stormPenalty = kpVal >= 6.0 ? 2 : (kpVal >= 4.5 ? 1 : 0)
        let blackoutPenalty = rScale >= 3 ? 2 : (rScale >= 1 ? 1 : 0)

        // 80m - 40m (D-layer absorption hurts daytime; night is usually strong unless storm)
        let b8040Day: PropagationCondition = rScale >= 2 ? .blackout : (rScale == 1 ? .poor : .fair)
        let b8040Night = degraded(.good, steps: stormPenalty)

        // 30m - 20m (workhorse DX bands)
        let b3020Day = degraded(flux >= 90 ? .good : .fair, steps: max(stormPenalty, blackoutPenalty))
        let b3020Night = degraded(flux >= 120 ? .good : .fair, steps: stormPenalty)

        // 17m - 15m (sensitive to F10.7)
        let b1715Base: PropagationCondition = flux >= 120 ? .good : (flux >= 90 ? .fair : .poor)
        let b1715Day = degraded(b1715Base, steps: max(stormPenalty, blackoutPenalty))
        let b1715Night = degraded(flux >= 150 ? .fair : .poor, steps: stormPenalty)

        // 12m - 10m (needs high F10.7 and low Kp)
        let b1210Base: PropagationCondition = flux >= 150 ? .good : (flux >= 110 ? .fair : .poor)
        let b1210Day = degraded(b1210Base, steps: max(stormPenalty, blackoutPenalty))
        let b1210Night: PropagationCondition = .poor

        // 6m (VHF: Sporadic-E / Aurora scatter during Kp >= 5)
        let b6Day: PropagationCondition = .poor
        let b6Night: PropagationCondition = kpVal >= 5.0 ? .fair : .poor

        let bands = [
            HFBandCondition(
                bandName: "80m – 40m",
                frequencyRange: "3.5 – 7.3 MHz",
                dayCondition: b8040Day,
                nightCondition: b8040Night,
                notes: rScale >= 1 ? "D-region absorption attenuates daytime signals" : "Strong NVIS & regional nighttime propagation"
            ),
            HFBandCondition(
                bandName: "30m – 20m",
                frequencyRange: "10.1 – 14.35 MHz",
                dayCondition: b3020Day,
                nightCondition: b3020Night,
                notes: "Primary daytime & greyline DX workhorse"
            ),
            HFBandCondition(
                bandName: "17m – 15m",
                frequencyRange: "18.0 – 21.45 MHz",
                dayCondition: b1715Day,
                nightCondition: b1715Night,
                notes: flux >= 115 ? "F10.7 supports reliable daytime F2 skip" : "Moderate F10.7 limits high-latitude openings"
            ),
            HFBandCondition(
                bandName: "12m – 10m",
                frequencyRange: "24.8 – 29.7 MHz",
                dayCondition: b1210Day,
                nightCondition: b1210Night,
                notes: flux >= 150 ? "High solar flux favors trans-equatorial & DX" : "Requires higher solar flux (F10.7 ≥ 150)"
            ),
            HFBandCondition(
                bandName: "6m (VHF)",
                frequencyRange: "50 – 54 MHz",
                dayCondition: b6Day,
                nightCondition: b6Night,
                notes: kpVal >= 5.0 ? "Auroral scatter possible at mid-to-high latitudes" : "Closed except seasonal Sporadic-E"
            )
        ]

        let flareLetter = snapshot?.currentFlareClass?.letter
        let sidStatus: String = switch flareLetter {
        case .X, .M: "Strong SID Surge"
        case .C: "Minor SID Spike"
        default: "Baseline"
        }

        let vlfTransmitters = [
            VLFTransmitter(callsign: "NAA", frequencyKHz: "24.0 kHz", location: "Cutler, ME", sidStatus: sidStatus),
            VLFTransmitter(callsign: "NLK", frequencyKHz: "24.8 kHz", location: "Jim Creek, WA", sidStatus: sidStatus),
            VLFTransmitter(callsign: "NML", frequencyKHz: "25.2 kHz", location: "LaMoure, ND", sidStatus: sidStatus),
            VLFTransmitter(callsign: "NPM", frequencyKHz: "21.4 kHz", location: "Lualualei, HI", sidStatus: sidStatus),
            VLFTransmitter(callsign: "GQD", frequencyKHz: "22.1 kHz", location: "Anthorn, UK", sidStatus: sidStatus),
            VLFTransmitter(callsign: "DHO38", frequencyKHz: "23.4 kHz", location: "Rhauderfehn, DE", sidStatus: sidStatus)
        ]

        return RadioPropagationReport(
            f107: f107,
            kp: kp,
            rScale: rScale,
            sScale: sScale,
            dRegionAbsorption: dRegion,
            geomagneticNoise: geoNoise,
            mufSummary: mufSummary,
            bands: bands,
            vlfTransmitters: vlfTransmitters
        )
    }
}
