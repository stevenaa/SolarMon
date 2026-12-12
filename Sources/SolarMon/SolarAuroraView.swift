import SwiftUI
import SolarMonCore

struct SolarAuroraView: View {
    @Bindable var store: SolarMonitorStore

    var body: some View {
        GeometryReader { proxy in
            let contentWidth = max(proxy.size.width - 40, 320)
            let isTwoColumn = contentWidth >= 780
            let cardHeight: CGFloat = isTwoColumn
                ? max(280, proxy.size.height - 370)
                : 320

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    headerSection

                    LazyVGrid(
                        columns: Array(repeating: GridItem(.flexible(), spacing: 14), count: isTwoColumn ? 2 : 1),
                        spacing: 14
                    ) {
                        solarImageryCard
                            .frame(height: cardHeight)
                        auroraImageryCard
                            .frame(height: cardHeight)
                    }

                    detailsGrid(width: contentWidth)
                }
                .frame(width: contentWidth, alignment: .leading)
                .padding(20)
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
    }

    private var headerSection: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 8) {
                Image(systemName: "sun.max.fill")
                    .font(.title2)
                    .foregroundStyle(.orange)
                Text("GOES Solar Imagery & Aurora Forecast")
                    .font(.title2.bold())
            }
            Text("Live GOES SUVI, NASA SDO HMI, SOHO LASCO coronagraphs & NOAA OVATION aurora oval")
                .font(.caption)
                .foregroundStyle(.secondary)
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

            RemoteImageryBox(
                url: store.selectedImageryChannel.imageURL,
                loadingText: "Loading solar imagery...",
                offlineText: "Solar imagery unavailable offline",
                fallbackSymbol: "sun.max.trianglebadge.exclamationmark",
                accent: .orange
            )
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

            RemoteImageryBox(
                url: store.selectedAuroraHemisphere.imageURL,
                loadingText: "Loading aurora forecast...",
                offlineText: "Aurora imagery unavailable offline",
                fallbackSymbol: "sparkles",
                accent: .green
            )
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
}
