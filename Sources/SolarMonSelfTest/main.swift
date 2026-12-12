import Foundation
import SolarMonCore

@main
struct SolarMonSelfTest {
    static func assertEqual<T: Equatable>(_ lhs: T, _ rhs: T, _ message: String = "", file: String = #file, line: Int = #line) {
        if lhs != rhs {
            fputs("FAIL [\(file):\(line)] \(message): \(lhs) != \(rhs)\n", stderr)
            exit(1)
        }
    }

    static func assertTrue(_ condition: Bool, _ message: String = "", file: String = #file, line: Int = #line) {
        if !condition {
            fputs("FAIL [\(file):\(line)] \(message)\n", stderr)
            exit(1)
        }
    }

    @MainActor
    static func main() async throws {
        if CommandLine.arguments.contains("--live") {
            let s = try await NOAASWPCClient().fetchDashboardSnapshot()
            print("LIVE: xray=\(s.xraySeries.count) kp=\(s.kpSeries.count) wind=\(s.windSeries.count)")
            print("  flare=\(s.currentFlareClass?.formatted ?? "nil") kp=\(s.latestKp?.kp ?? -1) wind=\(s.latestWindPlasma?.speedKmS ?? -1) bz=\(s.latestWindMag?.bzNT ?? 0)")
            return
        }

        // 1. Flare classification
        assertEqual(FlareClassification(flux: 1.4e-6).formatted, "C1.4", "C-class")
        assertEqual(FlareClassification(flux: 2.8e-5).formatted, "M2.8", "M-class")
        assertEqual(FlareClassification(flux: 5.2e-4).formatted, "X5.2", "X-class")
        assertEqual(FlareClassification(flux: 3.1e-7).formatted, "B3.1", "B-class")
        assertEqual(FlareClassification(flux: 4.0e-8).formatted, "A4.0", "A-class")

        // 2. Geomagnetic storm levels
        assertEqual(GeomagneticLevel(kp: 2.33), .quiet)
        assertEqual(GeomagneticLevel(kp: 4.33), .unsettled)
        assertEqual(GeomagneticLevel(kp: 5.0), .g1Minor)
        assertEqual(GeomagneticLevel(kp: 6.67), .g2Moderate)
        assertEqual(GeomagneticLevel(kp: 7.33), .g3Strong)
        assertEqual(GeomagneticLevel(kp: 8.33), .g4Severe)
        assertEqual(GeomagneticLevel(kp: 9.0), .g5Extreme)

        // 3. GOES X-ray 1-day JSON decoding
        let xrayJSON = """
        [
          {"time_tag": "2026-12-09T18:00:00Z", "satellite": 18, "flux": 2.1e-7, "energy": "0.05-0.4nm"},
          {"time_tag": "2026-12-09T18:00:00Z", "satellite": 18, "flux": 1.6e-6, "energy": "0.1-0.8nm"},
          {"time_tag": "2026-12-09T18:01:00Z", "satellite": 18, "flux": 2.4e-7, "energy": "0.05-0.4nm"},
          {"time_tag": "2026-12-09T18:01:00Z", "satellite": 18, "flux": 1.9e-6, "energy": "0.1-0.8nm"}
        ]
        """
        let xrays = try NOAASWPCClient.decodeXRaySeries(from: Data(xrayJSON.utf8))
        assertEqual(xrays.count, 2, "xray count")
        assertEqual(xrays[0].shortFlux, 2.1e-7)
        assertEqual(xrays[0].longFlux, 1.6e-6)
        assertEqual(xrays[1].longFlux, 1.9e-6)

        // 4. Planetary Kp summary (both object array and legacy 2D JSON)
        let kpObjectJSON = """
        [
          {"time_tag":"2026-12-09T15:00:00","Kp":2.67,"a_running":12,"station_count":8},
          {"time_tag":"2026-12-09T18:00:00","Kp":5.33,"a_running":48,"station_count":8}
        ]
        """
        let kpObjPoints = try NOAASWPCClient.decodeKpSummarySeries(from: Data(kpObjectJSON.utf8))
        assertEqual(kpObjPoints.count, 2, "kp object count")
        assertEqual(kpObjPoints[0].kp, 2.67)
        assertEqual(kpObjPoints[1].level, .g1Minor)

        let kpJSON = """
        [
          ["time_tag", "Kp", "a_running", "station_count"],
          ["2026-12-09 15:00:00.000", "2.67", "12", "8"],
          ["2026-12-09 18:00:00.000", "5.33", "48", "8"]
        ]
        """
        let kpPoints = try NOAASWPCClient.decodeKpSummarySeries(from: Data(kpJSON.utf8))
        assertEqual(kpPoints.count, 2, "kp count")
        assertEqual(kpPoints[0].kp, 2.67)
        assertEqual(kpPoints[1].kp, 5.33)
        assertEqual(kpPoints[1].level, .g1Minor)

        // 5. RTSW solar wind & mag merging (including no-Z timestamps & second offsets)
        let windJSON = """
        [
          {"time_tag": "2026-12-09T18:00:00", "active": true, "source": "DSCOVR", "proton_speed": 482.5, "proton_density": 7.4},
          {"time_tag": "2026-12-09T18:00:00", "active": false, "source": "ACE", "proton_speed": 999.0}
        ]
        """
        let magJSON = """
        [
          {"time_tag": "2026-12-09T18:00:01", "active": true, "source": "DSCOVR", "bt": 9.2, "bz_gsm": -6.4}
        ]
        """
        let merged = NOAASWPCClient.decodeAndMergeSolarWind(
            windData: Data(windJSON.utf8),
            magData: Data(magJSON.utf8)
        )
        assertEqual(merged.count, 1, "merged wind count")
        assertEqual(merged[0].speedKmS, 482.5)
        assertEqual(merged[0].densityPCm3, 7.4)
        assertEqual(merged[0].btNT, 9.2)
        assertEqual(merged[0].bzNT, -6.4)
        assertEqual(merged[0].source, "DSCOVR")

        // 6. NOAA R/S/G scales JSON decoding
        let scalesJSON = """
        {
          "0": {
            "DateStamp": "2026-12-09",
            "TimeStamp": "18:00:00",
            "R": {"Scale": "1", "Text": "minor"},
            "S": {"Scale": 0, "Text": "none"},
            "G": {"Scale": "2", "Text": "moderate"}
          }
        }
        """
        let scales = try NOAASWPCClient.decodeNOAAScales(from: Data(scalesJSON.utf8))
        assertEqual(scales.radioBlackout.scale, 1)
        assertEqual(scales.radioBlackout.text, "minor")
        assertEqual(scales.solarRadiation.scale, 0)
        assertEqual(scales.geomagneticStorm.scale, 2)
        assertEqual(scales.geomagneticStorm.text, "moderate")

        // 7. Store refresh, error handling, and sample fallback
        struct MockFetcher: SolarDataFetching {
            let result: Result<SolarDashboardSnapshot, Error>
            func fetchDashboardSnapshot() async throws -> SolarDashboardSnapshot {
                try result.get()
            }
        }

        let sample = SolarDashboardSnapshot(
            fetchedAt: Date(),
            xraySeries: [XRayDataPoint(timestamp: Date(), longFlux: 2.5e-6)],
            kpSeries: [KpDataPoint(timestamp: Date(), kp: 3.0)],
            windSeries: [SolarWindDataPoint(timestamp: Date(), speedKmS: 420, bzNT: -3.2)],
            scales: .quiet
        )

        let store = SolarMonitorStore(
            fetcher: MockFetcher(result: .success(sample)),
            persistence: PersistedAppState(defaults: UserDefaults(suiteName: "SolarMonSelfTest.\(UUID().uuidString)")!, snapshotURL: nil)
        )
        await store.refreshNow()
        assertTrue(store.errorMessage == nil, "no error on success")
        assertEqual(store.snapshot?.currentFlareClass?.formatted, "C2.5")
        assertEqual(store.snapshot?.latestKp?.kp, 3.0)

        let failingStore = SolarMonitorStore(
            fetcher: MockFetcher(result: .failure(SolarAPIError.allFeedsFailed(["offline"]))),
            persistence: PersistedAppState(defaults: UserDefaults(suiteName: "SolarMonSelfTest.\(UUID().uuidString)")!, snapshotURL: nil)
        )
        await failingStore.refreshNow()
        assertTrue(failingStore.snapshot == nil, "nil snapshot on failure")
        assertTrue(failingStore.errorMessage != nil, "error message set")

        failingStore.loadSampleData()
        assertEqual(failingStore.snapshot?.isSampleData, true)
        assertTrue(failingStore.errorMessage == nil, "sample data clears error")

        // 8. State persistence (theme, refreshInterval, imageryChannel, cached snapshot)
        let suiteName = "SolarMonSelfTest.Persistence.\(UUID().uuidString)"
        let testDefaults = UserDefaults(suiteName: suiteName)!
        let tempSnapshotURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("solarmon_test_\(UUID().uuidString).json")
        defer {
            testDefaults.removePersistentDomain(forName: suiteName)
            try? FileManager.default.removeItem(at: tempSnapshotURL)
        }

        let persistence = PersistedAppState(defaults: testDefaults, snapshotURL: tempSnapshotURL)
        let writerStore = SolarMonitorStore(fetcher: MockFetcher(result: .success(sample)), persistence: persistence)
        writerStore.theme = .dark
        writerStore.refreshInterval = .fifteenMinutes
        writerStore.selectedImageryChannel = .sdoHMI
        await writerStore.refreshNow()

        let readerStore = SolarMonitorStore(fetcher: MockFetcher(result: .success(sample)), persistence: persistence)
        assertEqual(readerStore.theme, .dark, "persisted theme")
        assertEqual(readerStore.refreshInterval, .fifteenMinutes, "persisted refresh interval")
        assertEqual(readerStore.selectedImageryChannel, .sdoHMI, "persisted imagery channel")
        assertEqual(readerStore.snapshot?.currentFlareClass?.formatted, "C2.5", "persisted snapshot")

        // 9. New decoders: Kp forecast, protons, flare events, regions, alerts, F10.7
        let forecastJSON = """
        [
          {"time_tag":"2026-12-09T12:00:00","kp":2.33,"observed":"observed"},
          {"time_tag":"2026-12-10T00:00:00","kp":5.00,"observed":"predicted"}
        ]
        """
        let forecastPoints = try NOAASWPCClient.decodeKpForecastSeries(from: Data(forecastJSON.utf8))
        assertEqual(forecastPoints.count, 2, "kp forecast count")
        assertEqual(forecastPoints[0].isForecast, false)
        assertEqual(forecastPoints[1].isForecast, true)

        let protonJSON = """
        [
          {"time_tag":"2026-12-09T12:00:00Z","flux":12.5,"energy":">=10 MeV"},
          {"time_tag":"2026-12-09T12:00:00Z","flux":0.4,"energy":">=100 MeV"}
        ]
        """
        let protons = try NOAASWPCClient.decodeProtonSeries(from: Data(protonJSON.utf8))
        assertEqual(protons.count, 1, "proton count")
        assertEqual(protons[0].flux10MeV, 12.5)

        let flaresJSON = """
        [
          {"begin_time":"2026-12-09T05:03:00Z","max_time":"2026-12-09T05:20:00Z","max_class":"M1.2","region":4589}
        ]
        """
        let flares = try NOAASWPCClient.decodeFlareEvents(from: Data(flaresJSON.utf8))
        assertEqual(flares.count, 1, "flare count")
        assertEqual(flares[0].maxClass, "M1.2")

        let regionsJSON = """
        [
          {"observed_date":"2026-12-09","region":4589,"location":"S15W45","area":220,"number_spots":9,"mag_class":"Beta-Gamma","c_xray_events":2,"m_xray_events":1,"x_xray_events":0}
        ]
        """
        let regions = try NOAASWPCClient.decodeSolarRegions(from: Data(regionsJSON.utf8))
        assertEqual(regions.count, 1, "regions count")
        assertEqual(regions[0].magClass, "Beta-Gamma")

        let alertsJSON = """
        [
          {"product_id":"ALTEF3","issue_datetime":"2026-12-09 05:08:31.180","message":"Space Weather Message\\r\\nALERT: Electron 2MeV Integral Flux exceeded 1,000pfu"}
        ]
        """
        let alerts = try NOAASWPCClient.decodeAlerts(from: Data(alertsJSON.utf8))
        assertEqual(alerts.count, 1, "alerts count")
        assertTrue(alerts[0].headline.hasPrefix("ALERT:"), "alert headline")

        let f107JSON = """
        [
          {"time_tag":"2026-12-09T20:00:00","flux":119.0,"ninety_day_mean":110.0}
        ]
        """
        let f107 = try NOAASWPCClient.decodeLatestF107(from: Data(f107JSON.utf8))
        assertEqual(f107?.flux, 119.0)

        // 10. Radio propagation evaluation
        let quietSnap = SolarDashboardSnapshot(
            fetchedAt: Date(),
            xraySeries: [],
            kpSeries: [KpDataPoint(timestamp: Date(), kp: 2.0)],
            windSeries: [],
            f107Flux: F107FluxReading(timestamp: Date(), flux: 165.0),
            scales: .quiet
        )
        let quietProp = RadioPropagationReport.evaluate(from: quietSnap)
        assertEqual(quietProp.bands.count, 5, "band count")
        assertEqual(quietProp.bands[3].dayCondition, .good, "12m-10m good at F10.7 165")

        let blackoutSnap = SolarDashboardSnapshot(
            fetchedAt: Date(),
            xraySeries: [],
            kpSeries: [KpDataPoint(timestamp: Date(), kp: 6.3)],
            windSeries: [],
            f107Flux: F107FluxReading(timestamp: Date(), flux: 120.0),
            scales: NOAAScales(
                radioBlackout: NOAAScaleEntry(scale: 3, text: "strong"),
                solarRadiation: NOAAScaleEntry(scale: 1, text: "minor"),
                geomagneticStorm: NOAAScaleEntry(scale: 2, text: "moderate")
            )
        )
        let blackoutProp = RadioPropagationReport.evaluate(from: blackoutSnap)
        assertEqual(blackoutProp.bands[0].dayCondition, .blackout, "80m-40m daytime blackout at R3")
        assertEqual(blackoutProp.bands[4].nightCondition, .fair, "6m aurora scatter at Kp 6.3")
        assertEqual(blackoutProp.vlfTransmitters.count, 6, "VLF transmitter count")

        print("All 10 SolarMonCore test suites passed!")
    }
}
