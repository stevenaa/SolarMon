import Foundation

public protocol SolarDataFetching: Sendable {
    func fetchDashboardSnapshot() async throws -> SolarDashboardSnapshot
}

public enum SolarAPIError: Error, LocalizedError, Sendable {
    case invalidResponse(URL)
    case httpError(URL, Int)
    case allFeedsFailed([String])

    public var errorDescription: String? {
        switch self {
        case .invalidResponse(let url):
            return "Invalid response from \(url.lastPathComponent)."
        case .httpError(let url, let code):
            return "HTTP \(code) from \(url.lastPathComponent)."
        case .allFeedsFailed(let reasons):
            return "Unable to reach NOAA SWPC feeds: \(reasons.joined(separator: "; "))"
        }
    }
}

public struct NOAASWPCClient: SolarDataFetching {
    public enum Endpoint {
        public static let xrays1Day = URL(string: "https://services.swpc.noaa.gov/json/goes/primary/xrays-1-day.json")!
        public static let xrayFlares7Day = URL(string: "https://services.swpc.noaa.gov/json/goes/primary/xray-flares-7-day.json")!
        public static let integralProtons1Day = URL(string: "https://services.swpc.noaa.gov/json/goes/primary/integral-protons-1-day.json")!
        public static let planetaryKpForecast = URL(string: "https://services.swpc.noaa.gov/products/noaa-planetary-k-index-forecast.json")!
        public static let planetaryKp1m = URL(string: "https://services.swpc.noaa.gov/json/planetary_k_index_1m.json")!
        public static let planetaryKpSummary = URL(string: "https://services.swpc.noaa.gov/products/noaa-planetary-k-index.json")!
        public static let rtswWind1m = URL(string: "https://services.swpc.noaa.gov/json/rtsw/rtsw_wind_1m.json")!
        public static let rtswMag1m = URL(string: "https://services.swpc.noaa.gov/json/rtsw/rtsw_mag_1m.json")!
        public static let noaaScales = URL(string: "https://services.swpc.noaa.gov/products/noaa-scales.json")!
        public static let solarRegions = URL(string: "https://services.swpc.noaa.gov/json/solar_regions.json")!
        public static let alerts = URL(string: "https://services.swpc.noaa.gov/products/alerts.json")!
        public static let f107Flux = URL(string: "https://services.swpc.noaa.gov/json/f107_cm_flux.json")!
    }

    private let session: URLSession

    public init(session: URLSession = .shared) {
        self.session = session
    }

    public func fetchDashboardSnapshot() async throws -> SolarDashboardSnapshot {
        async let xrayData = fetchData(from: Endpoint.xrays1Day)
        async let flareData = fetchData(from: Endpoint.xrayFlares7Day)
        async let protonData = fetchData(from: Endpoint.integralProtons1Day)
        async let kpForecastData = fetchData(from: Endpoint.planetaryKpForecast)
        async let kpData = fetchData(from: Endpoint.planetaryKpSummary)
        async let kp1mData = fetchData(from: Endpoint.planetaryKp1m)
        async let windData = fetchData(from: Endpoint.rtswWind1m)
        async let magData = fetchData(from: Endpoint.rtswMag1m)
        async let scalesData = fetchData(from: Endpoint.noaaScales)
        async let regionsData = fetchData(from: Endpoint.solarRegions)
        async let alertsData = fetchData(from: Endpoint.alerts)
        async let f107Data = fetchData(from: Endpoint.f107Flux)

        var failures: [String] = []

        var xrays: [XRayDataPoint] = []
        do {
            xrays = try Self.decodeXRaySeries(from: try await xrayData)
        } catch {
            failures.append("X-ray: \(error.localizedDescription)")
        }

        var kpSeries: [KpDataPoint] = []
        do {
            kpSeries = try Self.decodeKpForecastSeries(from: try await kpForecastData)
        } catch {
            do {
                kpSeries = try Self.decodeKpSummarySeries(from: try await kpData)
            } catch {
                do {
                    kpSeries = try Self.decodeKp1mSeries(from: try await kp1mData)
                } catch let fallbackError {
                    failures.append("Kp: \(fallbackError.localizedDescription)")
                }
            }
        }

        var windRaw: Data?
        var magRaw: Data?
        do { windRaw = try await windData } catch { failures.append("Wind: \(error.localizedDescription)") }
        do { magRaw = try await magData } catch { failures.append("Mag: \(error.localizedDescription)") }
        let windSeries = Self.decodeAndMergeSolarWind(windData: windRaw, magData: magRaw)

        var scales = NOAAScales.quiet
        do {
            scales = try Self.decodeNOAAScales(from: try await scalesData)
        } catch {
            failures.append("Scales: \(error.localizedDescription)")
        }

        let protonSeries = (try? Self.decodeProtonSeries(from: try await protonData)) ?? []
        let flareEvents = (try? Self.decodeFlareEvents(from: try await flareData)) ?? []
        let activeRegions = (try? Self.decodeSolarRegions(from: try await regionsData)) ?? []
        let alerts = (try? Self.decodeAlerts(from: try await alertsData)) ?? []
        let f107Flux = try? Self.decodeLatestF107(from: try await f107Data)

        if xrays.isEmpty && kpSeries.isEmpty && windSeries.isEmpty {
            throw SolarAPIError.allFeedsFailed(failures)
        }

        return SolarDashboardSnapshot(
            fetchedAt: Date(),
            xraySeries: xrays,
            kpSeries: kpSeries,
            windSeries: windSeries,
            protonSeries: protonSeries,
            flareEvents: flareEvents,
            activeRegions: activeRegions,
            alerts: alerts,
            f107Flux: f107Flux,
            scales: scales,
            isSampleData: false
        )
    }

    private func fetchData(from url: URL) async throws -> Data {
        var request = URLRequest(url: url)
        request.timeoutInterval = 15
        request.cachePolicy = .reloadIgnoringLocalCacheData
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw SolarAPIError.invalidResponse(url)
        }
        guard (200...299).contains(http.statusCode) else {
            throw SolarAPIError.httpError(url, http.statusCode)
        }
        return data
    }

    // MARK: - Decoders (internal/public for unit testing)

    public static func decodeXRaySeries(from data: Data) throws -> [XRayDataPoint] {
        struct RawXRay: Decodable {
            let time_tag: String
            let flux: Double?
            let observed_flux: Double?
            let energy: String?
        }

        let raw = try JSONDecoder().decode([RawXRay].self, from: data)
        var byTimestamp: [Date: (short: Double?, long: Double?)] = [:]

        for entry in raw {
            guard let date = parseNOAADate(entry.time_tag) else { continue }
            let fluxValue = entry.flux ?? entry.observed_flux
            guard let flux = fluxValue, flux > 0 else { continue }

            var current = byTimestamp[date] ?? (nil, nil)
            if entry.energy == "0.05-0.4nm" {
                current.short = flux
            } else if entry.energy == "0.1-0.8nm" {
                current.long = flux
            }
            byTimestamp[date] = current
        }

        let sorted = byTimestamp
            .compactMap { date, pair -> XRayDataPoint? in
                guard let long = pair.long else { return nil }
                return XRayDataPoint(timestamp: date, shortFlux: pair.short, longFlux: long)
            }
            .sorted { $0.timestamp < $1.timestamp }

        // Keep up to ~288 points (5-min resolution over 24h) if dense, preserving local peaks
        return downsamplePreservingPeaks(sorted, maxPoints: 288)
    }

    public static func decodeKpSummarySeries(from data: Data) throws -> [KpDataPoint] {
        struct RawKpObject: Decodable {
            let time_tag: String
            let Kp: Double?
            let kp: Double?
        }

        if let objects = try? JSONDecoder().decode([RawKpObject].self, from: data) {
            let points = objects.compactMap { obj -> KpDataPoint? in
                guard let date = parseNOAADate(obj.time_tag),
                      let kp = obj.Kp ?? obj.kp else {
                    return nil
                }
                return KpDataPoint(timestamp: date, kp: kp, label: String(format: "%.2f", kp))
            }
            .sorted { $0.timestamp < $1.timestamp }
            if !points.isEmpty {
                return points
            }
        }

        let rows = try JSONDecoder().decode([[String]].self, from: data)
        guard rows.count > 1 else { return [] }

        return rows.dropFirst().compactMap { row -> KpDataPoint? in
            guard row.count >= 2,
                  let date = parseNOAADate(row[0]),
                  let kp = Double(row[1]) else {
                return nil
            }
            return KpDataPoint(timestamp: date, kp: kp, label: row[1])
        }
        .sorted { $0.timestamp < $1.timestamp }
    }

    public static func decodeKp1mSeries(from data: Data) throws -> [KpDataPoint] {
        struct RawKp: Decodable {
            let time_tag: String
            let estimated_kp: Double?
            let kp_index: Double?
            let kp: String?
        }

        let raw = try JSONDecoder().decode([RawKp].self, from: data)
        let points = raw.compactMap { entry -> KpDataPoint? in
            guard let date = parseNOAADate(entry.time_tag),
                  let kp = entry.estimated_kp ?? entry.kp_index else {
                return nil
            }
            return KpDataPoint(timestamp: date, kp: kp, label: entry.kp)
        }
        .sorted { $0.timestamp < $1.timestamp }

        return Array(points.suffix(60))
    }

    public static func decodeAndMergeSolarWind(windData: Data?, magData: Data?) -> [SolarWindDataPoint] {
        struct RawWind: Decodable {
            let time_tag: String
            let active: Bool?
            let source: String?
            let proton_speed: Double?
            let speed: Double?
            let proton_density: Double?
            let density: Double?
            let proton_temperature: Double?
            let temperature: Double?
        }

        struct RawMag: Decodable {
            let time_tag: String
            let active: Bool?
            let source: String?
            let bt: Double?
            let bz_gsm: Double?
        }

        var merged: [Date: SolarWindDataPoint] = [:]

        if let windData, let winds = try? JSONDecoder().decode([RawWind].self, from: windData) {
            let hasActiveWind = winds.contains { $0.active == true }
            for entry in winds {
                if hasActiveWind && entry.active == false { continue }
                guard let rawDate = parseNOAADate(entry.time_tag) else { continue }
                let date = Date(timeIntervalSince1970: floor(rawDate.timeIntervalSince1970 / 60.0) * 60.0)
                let existing = merged[date]
                merged[date] = SolarWindDataPoint(
                    timestamp: date,
                    speedKmS: entry.proton_speed ?? entry.speed ?? existing?.speedKmS,
                    densityPCm3: entry.proton_density ?? entry.density ?? existing?.densityPCm3,
                    temperatureK: entry.proton_temperature ?? entry.temperature ?? existing?.temperatureK,
                    btNT: existing?.btNT,
                    bzNT: existing?.bzNT,
                    source: entry.source ?? existing?.source
                )
            }
        }

        if let magData, let mags = try? JSONDecoder().decode([RawMag].self, from: magData) {
            let hasActiveMag = mags.contains { $0.active == true }
            for entry in mags {
                if hasActiveMag && entry.active == false { continue }
                guard let rawDate = parseNOAADate(entry.time_tag) else { continue }
                let date = Date(timeIntervalSince1970: floor(rawDate.timeIntervalSince1970 / 60.0) * 60.0)
                let existing = merged[date]
                merged[date] = SolarWindDataPoint(
                    timestamp: date,
                    speedKmS: existing?.speedKmS,
                    densityPCm3: existing?.densityPCm3,
                    temperatureK: existing?.temperatureK,
                    btNT: entry.bt ?? existing?.btNT,
                    bzNT: entry.bz_gsm ?? existing?.bzNT,
                    source: entry.source ?? existing?.source
                )
            }
        }

        let sorted = merged.values.sorted { $0.timestamp < $1.timestamp }
        return Array(sorted.suffix(180)) // Last ~3 hours at 1-min resolution
    }

    public static func decodeNOAAScales(from data: Data) throws -> NOAAScales {
        struct RawScaleDetail: Decodable {
            let Scale: FlexibleInt?
            let Text: String?
        }

        struct RawDayScale: Decodable {
            let DateStamp: String?
            let TimeStamp: String?
            let R: RawScaleDetail?
            let S: RawScaleDetail?
            let G: RawScaleDetail?
        }

        let dict = try JSONDecoder().decode([String: RawDayScale].self, from: data)
        guard let current = dict["0"] ?? dict.values.first else {
            return .quiet
        }

        return NOAAScales(
            radioBlackout: NOAAScaleEntry(
                scale: current.R?.Scale?.value ?? 0,
                text: current.R?.Text ?? "none"
            ),
            solarRadiation: NOAAScaleEntry(
                scale: current.S?.Scale?.value ?? 0,
                text: current.S?.Text ?? "none"
            ),
            geomagneticStorm: NOAAScaleEntry(
                scale: current.G?.Scale?.value ?? 0,
                text: current.G?.Text ?? "none"
            ),
            dateStamp: current.DateStamp,
            timeStamp: current.TimeStamp
        )
    }

    public static func decodeKpForecastSeries(from data: Data) throws -> [KpDataPoint] {
        struct RawKpForecast: Decodable {
            let time_tag: String
            let kp: Double?
            let Kp: Double?
            let observed: String?
        }

        let raw = try JSONDecoder().decode([RawKpForecast].self, from: data)
        let points = raw.compactMap { entry -> KpDataPoint? in
            guard let date = parseNOAADate(entry.time_tag),
                  let kp = entry.kp ?? entry.Kp else {
                return nil
            }
            let isForecast = (entry.observed ?? "observed").lowercased() != "observed"
            return KpDataPoint(
                timestamp: date,
                kp: kp,
                label: String(format: "%.2f", kp),
                isForecast: isForecast
            )
        }
        .sorted { $0.timestamp < $1.timestamp }

        // Keep recent ~3 days observed + 3 days forecast (~48 bars)
        return Array(points.suffix(48))
    }

    public static func decodeProtonSeries(from data: Data) throws -> [ProtonFluxPoint] {
        struct RawProton: Decodable {
            let time_tag: String
            let flux: Double?
            let energy: String?
        }

        let raw = try JSONDecoder().decode([RawProton].self, from: data)
        var byTimestamp: [Date: (p10: Double?, p100: Double?)] = [:]

        for entry in raw {
            guard let date = parseNOAADate(entry.time_tag),
                  let flux = entry.flux, flux > 0 else { continue }
            var pair = byTimestamp[date] ?? (nil, nil)
            if entry.energy == ">=10 MeV" {
                pair.p10 = flux
            } else if entry.energy == ">=100 MeV" {
                pair.p100 = flux
            }
            byTimestamp[date] = pair
        }

        let sorted = byTimestamp.compactMap { date, pair -> ProtonFluxPoint? in
            guard let p10 = pair.p10 else { return nil }
            return ProtonFluxPoint(timestamp: date, flux10MeV: p10, flux100MeV: pair.p100)
        }
        .sorted { $0.timestamp < $1.timestamp }

        if sorted.count <= 144 { return sorted }
        let step = max(1, sorted.count / 144)
        return stride(from: 0, to: sorted.count, by: step).map { sorted[$0] }
    }

    public static func decodeFlareEvents(from data: Data) throws -> [SolarFlareEvent] {
        struct RawFlare: Decodable {
            let time_tag: String?
            let begin_time: String?
            let max_time: String?
            let end_time: String?
            let max_class: String?
            let begin_class: String?
            let region: Int?
        }

        let raw = try JSONDecoder().decode([RawFlare].self, from: data)
        return raw.compactMap { entry -> SolarFlareEvent? in
            guard let beginStr = entry.begin_time ?? entry.time_tag,
                  let beginDate = parseNOAADate(beginStr),
                  let maxClass = entry.max_class, !maxClass.isEmpty else {
                return nil
            }
            let maxDate = entry.max_time.flatMap(parseNOAADate)
            let endDate = entry.end_time.flatMap(parseNOAADate)
            return SolarFlareEvent(
                id: "\(beginStr)-\(maxClass)",
                beginTime: beginDate,
                maxTime: maxDate,
                endTime: endDate,
                maxClass: maxClass,
                beginClass: entry.begin_class,
                region: entry.region
            )
        }
        .sorted { $0.beginTime > $1.beginTime }
    }

    public static func decodeSolarRegions(from data: Data) throws -> [SolarRegionSummary] {
        struct RawRegion: Decodable {
            let observed_date: String?
            let region: Int?
            let location: String?
            let area: Int?
            let number_spots: Int?
            let mag_class: String?
            let c_xray_events: Int?
            let m_xray_events: Int?
            let x_xray_events: Int?
        }

        let raw = try JSONDecoder().decode([RawRegion].self, from: data)
        var byRegion: [Int: SolarRegionSummary] = [:]
        for entry in raw {
            guard let region = entry.region else { continue }
            byRegion[region] = SolarRegionSummary(
                region: region,
                observedDate: entry.observed_date ?? "",
                location: entry.location ?? "--",
                area: entry.area,
                numberOfSpots: entry.number_spots,
                magClass: entry.mag_class,
                cEvents: entry.c_xray_events ?? 0,
                mEvents: entry.m_xray_events ?? 0,
                xEvents: entry.x_xray_events ?? 0
            )
        }
        return byRegion.values.sorted { ($0.area ?? 0, $0.region) > ($1.area ?? 0, $1.region) }
    }

    public static func decodeAlerts(from data: Data) throws -> [SpaceWeatherAlert] {
        struct RawAlert: Decodable {
            let product_id: String?
            let issue_datetime: String?
            let message: String?
        }

        let raw = try JSONDecoder().decode([RawAlert].self, from: data)
        return raw.enumerated().compactMap { idx, entry -> SpaceWeatherAlert? in
            guard let msg = entry.message, !msg.isEmpty else { return nil }
            let pid = entry.product_id ?? "SWPC"
            let dt = entry.issue_datetime.flatMap(parseNOAADate)
            return SpaceWeatherAlert(
                id: "\(pid)-\(entry.issue_datetime ?? "\(idx)")",
                productId: pid,
                issueTime: dt,
                message: msg
            )
        }
        .prefix(25)
        .map { $0 }
    }

    public static func decodeLatestF107(from data: Data) throws -> F107FluxReading? {
        struct RawF107: Decodable {
            let time_tag: String
            let flux: Double?
            let ninety_day_mean: Double?
        }

        let raw = try JSONDecoder().decode([RawF107].self, from: data)
        let sorted = raw.compactMap { entry -> F107FluxReading? in
            guard let date = parseNOAADate(entry.time_tag),
                  let flux = entry.flux else { return nil }
            return F107FluxReading(timestamp: date, flux: flux, ninetyDayMean: entry.ninety_day_mean)
        }
        .sorted { $0.timestamp < $1.timestamp }

        return sorted.last
    }

    // MARK: - Helpers

    public static func parseNOAADate(_ string: String) -> Date? {
        let isoFrac = ISO8601DateFormatter()
        isoFrac.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let d = isoFrac.date(from: string) { return d }

        let iso = ISO8601DateFormatter()
        iso.formatOptions = [.withInternetDateTime]
        if let d = iso.date(from: string) { return d }

        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        for format in [
            "yyyy-MM-dd'T'HH:mm:ss.SSS",
            "yyyy-MM-dd'T'HH:mm:ss",
            "yyyy-MM-dd HH:mm:ss.SSS",
            "yyyy-MM-dd HH:mm:ss"
        ] {
            formatter.dateFormat = format
            if let d = formatter.date(from: string) { return d }
        }
        return nil
    }

    private static func downsamplePreservingPeaks(_ points: [XRayDataPoint], maxPoints: Int) -> [XRayDataPoint] {
        guard points.count > maxPoints, maxPoints > 0 else { return points }
        let bucketSize = max(1, points.count / maxPoints)
        var result: [XRayDataPoint] = []
        result.reserveCapacity(maxPoints + 1)

        var index = 0
        while index < points.count {
            let end = min(index + bucketSize, points.count)
            let slice = points[index..<end]
            if let peak = slice.max(by: { $0.longFlux < $1.longFlux }) {
                result.append(peak)
            }
            index = end
        }
        if let last = points.last, result.last?.id != last.id {
            result.append(last)
        }
        return result
    }
}

private struct FlexibleInt: Decodable {
    let value: Int

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let intVal = try? container.decode(Int.self) {
            self.value = intVal
        } else if let strVal = try? container.decode(String.self), let parsed = Int(strVal) {
            self.value = parsed
        } else {
            self.value = 0
        }
    }
}
