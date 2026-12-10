import SwiftUI
import SolarMonCore

struct DashboardView: View {
    @Bindable var store: SolarMonitorStore

    var body: some View {
        Group {
            switch store.selectedTab {
            case .solarActivity:
                solarActivityContent
            case .radioPropagation:
                RadioPropagationView(snapshot: store.snapshot)
            }
        }
        .frame(minWidth: 480, maxWidth: .infinity, minHeight: 440, maxHeight: .infinity)
        .background(Color(nsColor: .windowBackgroundColor))
        .preferredColorScheme(store.theme.colorScheme)
        .toolbar {
            ToolbarItem(placement: .principal) {
                Picker("View", selection: $store.selectedTab) {
                    ForEach(DashboardTab.allCases) { tab in
                        Text(tab.rawValue).tag(tab)
                    }
                }
                .pickerStyle(.segmented)
                .frame(width: 280)
            }

            ToolbarItemGroup(placement: .primaryAction) {
                Toggle(isOn: $store.alertsEnabled) {
                    Label(
                        store.alertsEnabled ? "Alerts On" : "Alerts Off",
                        systemImage: store.alertsEnabled ? "bell.badge.fill" : "bell"
                    )
                }
                .help("Notify on M/X flares, Kp ≥ 5 storms, or Bz ≤ -10 nT")

                Picker("Theme", selection: $store.theme) {
                    ForEach(AppTheme.allCases) { theme in
                        Label(theme.rawValue, systemImage: theme.systemImage)
                            .tag(theme)
                    }
                }
                .pickerStyle(.menu)
                .help("Appearance theme")

                Picker("Auto-Refresh", selection: $store.refreshInterval) {
                    ForEach(RefreshInterval.allCases) { interval in
                        Text(interval.label).tag(interval)
                    }
                }
                .pickerStyle(.segmented)
                .help("Auto-refresh interval")

                Button {
                    Task { await store.refreshNow() }
                } label: {
                    Label("Refresh", systemImage: "arrow.clockwise")
                }
                .disabled(store.isLoading)
                .keyboardShortcut("r", modifiers: .command)
            }
        }
    }

    private var solarActivityContent: some View {
        GeometryReader { proxy in
            let contentWidth = max(proxy.size.width - 40, 320)
            let isTwoColumn = contentWidth >= 780
            let chartCardHeight: CGFloat = isTwoColumn
                ? max(230, (proxy.size.height - 300) / 2)
                : 250

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    headerSection(width: contentWidth)
                    summaryBanner
                    kpiGrid(width: contentWidth)
                    chartsAndImageryGrid(width: contentWidth, cardHeight: chartCardHeight)
                    detailsGrid(width: contentWidth)
                }
                .frame(width: contentWidth, alignment: .leading)
                .padding(20)
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
    }

    @ViewBuilder
    private func headerSection(width: CGFloat) -> some View {
        if width >= 680 {
            HStack(alignment: .center, spacing: 12) {
                titleBlock
                Spacer(minLength: 12)
                scalesRow
            }
        } else {
            VStack(alignment: .leading, spacing: 10) {
                titleBlock
                scalesRow
            }
        }
    }

    private var titleBlock: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 8) {
                Image(systemName: "sun.max.fill")
                    .font(.title2)
                    .foregroundStyle(.orange)
                Text("SolarMon")
                    .font(.title2.bold())
                if store.snapshot?.isSampleData == true {
                    Text("SAMPLE DATA")
                        .font(.caption2.bold())
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(.blue.opacity(0.2))
                        .foregroundStyle(.blue)
                        .clipShape(Capsule())
                }
            }

            if let fetchedAt = store.snapshot?.fetchedAt {
                Text("NOAA SWPC Telemetry • Updated \(fetchedAt.formatted(date: .omitted, time: .shortened))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                Text("NOAA Space Weather Prediction Center")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var scalesRow: some View {
        let scales = store.snapshot?.scales ?? .quiet
        return HStack(spacing: 8) {
            ScaleBadge(prefix: "R", title: "Radio", entry: scales.radioBlackout)
            ScaleBadge(prefix: "S", title: "Radiation", entry: scales.solarRadiation)
            ScaleBadge(prefix: "G", title: "Geomag", entry: scales.geomagneticStorm)
        }
    }

    @ViewBuilder
    private var summaryBanner: some View {
        if let error = store.errorMessage {
            HStack(spacing: 10) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
                Text(error)
                    .font(.callout)
                    .lineLimit(2)
                Spacer()
                Button("Load Sample Data") {
                    store.loadSampleData()
                }
                .buttonStyle(.bordered)
                Button("Retry") {
                    Task { await store.refreshNow() }
                }
                .buttonStyle(.borderedProminent)
            }
            .padding(12)
            .background(.orange.opacity(0.12))
            .clipShape(RoundedRectangle(cornerRadius: 10))
        } else {
            HStack(spacing: 10) {
                if store.isLoading {
                    ProgressView()
                        .controlSize(.small)
                } else {
                    Image(systemName: "waveform.path.ecg")
                        .foregroundStyle(.orange)
                }
                Text(store.summaryHeadline)
                    .font(.callout)
                    .foregroundStyle(.primary)
                Spacer()
            }
            .padding(12)
            .background(.quaternary.opacity(0.35))
            .clipShape(RoundedRectangle(cornerRadius: 10))
        }
    }

    private func kpiGrid(width: CGFloat) -> some View {
        let columnCount: Int = if width >= 920 { 5 } else if width >= 600 { 3 } else if width >= 400 { 2 } else { 1 }
        return LazyVGrid(
            columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: columnCount),
            spacing: 12
        ) {
            kpiCards
        }
    }

    @ViewBuilder
    private var kpiCards: some View {
        let flare = store.snapshot?.currentFlareClass
        let peakFlare = store.snapshot?.peak24hFlareClass
        let kp = store.snapshot?.latestKp
        let plasma = store.snapshot?.latestWindPlasma
        let mag = store.snapshot?.latestWindMag
        let f107 = store.snapshot?.f107Flux

        MetricCard(
            title: "X-Ray Flare Class",
            value: flare?.formatted ?? "--",
            subtitle: peakFlare.map { "24h Peak: \($0.formatted) • \(flare?.severityDescription ?? "")" } ?? "GOES 0.1–0.8 nm",
            accent: flare.map(SolarTheme.color(for:)) ?? .secondary,
            systemImage: "rays"
        )

        MetricCard(
            title: "Planetary Kp Index",
            value: kp.map { String(format: "%.1f", $0.kp) } ?? "--",
            subtitle: kp?.level.rawValue ?? "Geomagnetic activity",
            accent: kp.map { SolarTheme.color(for: $0.kp) } ?? .secondary,
            systemImage: "globe.americas.fill"
        )

        MetricCard(
            title: "Solar Wind Speed",
            value: plasma?.speedKmS.map { "\(Int($0.rounded())) km/s" } ?? "--",
            subtitle: plasma?.densityPCm3.map { String(format: "Density: %.1f p/cm³", $0) } ?? "L1 upstream plasma",
            accent: (plasma?.speedKmS ?? 0) >= 600 ? .orange : .cyan,
            systemImage: "wind"
        )

        MetricCard(
            title: "IMF Bz / Bt",
            value: mag?.bzNT.map { String(format: "%+.1f nT", $0) } ?? "--",
            subtitle: mag?.btNT.map { String(format: "Total Bt: %.1f nT", $0) } ?? "Interplanetary Mag Field",
            accent: mag?.bzNT.map(SolarTheme.color(forBz:)) ?? .secondary,
            systemImage: "dot.radiowaves.left.and.right"
        )

        MetricCard(
            title: "10.7 cm Radio Flux",
            value: f107.map { "\(Int($0.flux.rounded())) sfu" } ?? "--",
            subtitle: f107?.ninetyDayMean.map { "90-day mean: \(Int($0.rounded())) sfu" } ?? "Solar cycle index",
            accent: .yellow,
            systemImage: "antenna.radiowaves.left.and.right"
        )
    }

    private func chartsAndImageryGrid(width: CGFloat, cardHeight: CGFloat) -> some View {
        let columnCount = width >= 780 ? 2 : 1
        return LazyVGrid(
            columns: Array(repeating: GridItem(.flexible(), spacing: 14), count: columnCount),
            spacing: 14
        ) {
            XRayFluxChartCard(series: store.snapshot?.xraySeries ?? [])
                .frame(height: cardHeight)
            KpIndexChartCard(series: store.snapshot?.kpSeries ?? [])
                .frame(height: cardHeight)
            SolarWindChartCard(series: store.snapshot?.windSeries ?? [])
                .frame(height: cardHeight)
            ProtonFluxChartCard(series: store.snapshot?.protonSeries ?? [])
                .frame(height: cardHeight)
            solarImageryCard
                .frame(height: cardHeight)
            auroraImageryCard
                .frame(height: cardHeight)
        }
    }

    private func detailsGrid(width: CGFloat) -> some View {
        let columnCount: Int = if width >= 980 { 3 } else if width >= 660 { 2 } else { 1 }
        return LazyVGrid(
            columns: Array(repeating: GridItem(.flexible(), spacing: 14), count: columnCount),
            spacing: 14
        ) {
            FlareLogCard(flares: store.snapshot?.flareEvents ?? [])
            ActiveRegionsCard(regions: store.snapshot?.activeRegions ?? [])
            AlertsFeedCard(alerts: store.snapshot?.alerts ?? [])
        }
    }

    private var solarImageryCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Live Solar Disk & Coronagraph")
                        .font(.headline)
                    Text(store.selectedImageryChannel.caption)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer()
                Picker("Channel", selection: $store.selectedImageryChannel) {
                    ForEach(SolarImageryChannel.allCases) { channel in
                        Text(channel.rawValue).tag(channel)
                    }
                }
                .labelsHidden()
                .frame(maxWidth: 195)
            }

            ZStack {
                RoundedRectangle(cornerRadius: 10)
                    .fill(Color.black)

                AsyncImage(url: store.selectedImageryChannel.imageURL) { phase in
                    switch phase {
                    case .empty:
                        ProgressView("Loading solar imagery...")
                            .tint(.orange)
                    case .success(let image):
                        image
                            .resizable()
                            .scaledToFit()
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                    case .failure:
                        VStack(spacing: 6) {
                            Image(systemName: "sun.max.trianglebadge.exclamationmark")
                                .font(.title2)
                                .foregroundStyle(.orange)
                            Text("Solar imagery unavailable offline")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    @unknown default:
                        EmptyView()
                    }
                }
                .padding(6)
            }
            .frame(minHeight: 160, maxHeight: .infinity)
        }
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(.background.secondary)
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(.separator.opacity(0.5), lineWidth: 1)
        )
    }

    private var auroraImageryCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("OVATION Aurora Forecast")
                        .font(.headline)
                    Text(store.selectedAuroraHemisphere.caption)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer()
                Picker("Hemisphere", selection: $store.selectedAuroraHemisphere) {
                    ForEach(AuroraHemisphere.allCases) { hemisphere in
                        Text(hemisphere.rawValue).tag(hemisphere)
                    }
                }
                .labelsHidden()
                .frame(maxWidth: 185)
            }

            ZStack {
                RoundedRectangle(cornerRadius: 10)
                    .fill(Color.black)

                AsyncImage(url: store.selectedAuroraHemisphere.imageURL) { phase in
                    switch phase {
                    case .empty:
                        ProgressView("Loading aurora forecast...")
                            .tint(.green)
                    case .success(let image):
                        image
                            .resizable()
                            .scaledToFit()
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                    case .failure:
                        VStack(spacing: 6) {
                            Image(systemName: "sparkles")
                                .font(.title2)
                                .foregroundStyle(.green)
                            Text("Aurora imagery unavailable offline")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    @unknown default:
                        EmptyView()
                    }
                }
                .padding(6)
            }
            .frame(minHeight: 160, maxHeight: .infinity)
        }
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(.background.secondary)
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(.separator.opacity(0.5), lineWidth: 1)
        )
    }
}
