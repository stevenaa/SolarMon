import SwiftUI
import SolarMonCore

struct FlareLogCard: View {
    let flares: [SolarFlareEvent]

    var body: some View {
        DetailCardContainer(
            title: "Recent Solar Flares (7 Days)",
            subtitle: "GOES X-ray flare events"
        ) {
            if flares.isEmpty {
                Text("No recent flares reported")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 8) {
                        ForEach(flares.prefix(12)) { flare in
                            HStack(spacing: 10) {
                                Text(flare.maxClass)
                                    .font(.system(.caption, design: .monospaced, weight: .bold))
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 3)
                                    .background(color(forClass: flare.maxClass).opacity(0.2))
                                    .foregroundStyle(color(forClass: flare.maxClass))
                                    .clipShape(RoundedRectangle(cornerRadius: 5))

                                VStack(alignment: .leading, spacing: 1) {
                                    Text((flare.maxTime ?? flare.beginTime).formatted(date: .abbreviated, time: .shortened))
                                        .font(.caption.weight(.medium))
                                    if let region = flare.region, region > 0 {
                                        Text("AR \(region)")
                                            .font(.caption2)
                                            .foregroundStyle(.secondary)
                                    }
                                }

                                Spacer()
                            }
                            Divider().opacity(0.4)
                        }
                    }
                }
            }
        }
    }

    private func color(forClass cls: String) -> Color {
        switch cls.prefix(1).uppercased() {
        case "X": return .red
        case "M": return .orange
        case "C": return .yellow
        default: return .green
        }
    }
}

struct ActiveRegionsCard: View {
    let regions: [SolarRegionSummary]

    var body: some View {
        DetailCardContainer(
            title: "Active Sunspot Regions",
            subtitle: "NOAA SWPC region classifications"
        ) {
            if regions.isEmpty {
                Text("No active regions reported")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 8) {
                        ForEach(regions.prefix(10)) { region in
                            HStack(spacing: 10) {
                                Text("AR \(region.region)")
                                    .font(.system(.caption, design: .monospaced, weight: .bold))
                                    .frame(width: 62, alignment: .leading)

                                VStack(alignment: .leading, spacing: 1) {
                                    Text("\(region.location) • \(region.magClass ?? "Unclassified")")
                                        .font(.caption.weight(.medium))
                                        .lineLimit(1)
                                    if let spots = region.numberOfSpots {
                                        Text("\(spots) spots • Area \(region.area ?? 0)")
                                            .font(.caption2)
                                            .foregroundStyle(.secondary)
                                    }
                                }

                                Spacer()

                                if region.cEvents + region.mEvents + region.xEvents > 0 {
                                    Text("C:\(region.cEvents) M:\(region.mEvents) X:\(region.xEvents)")
                                        .font(.caption2.monospaced())
                                        .foregroundStyle(region.xEvents > 0 ? .red : (region.mEvents > 0 ? .orange : .secondary))
                                }
                            }
                            Divider().opacity(0.4)
                        }
                    }
                }
            }
        }
    }
}

struct AlertsFeedCard: View {
    let alerts: [SpaceWeatherAlert]

    var body: some View {
        DetailCardContainer(
            title: "NOAA SWPC Alerts & Watches",
            subtitle: "Official space weather bulletins"
        ) {
            if alerts.isEmpty {
                Text("No active SWPC alerts")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 8) {
                        ForEach(alerts.prefix(10)) { alert in
                            VStack(alignment: .leading, spacing: 3) {
                                HStack {
                                    Text(alert.productId)
                                        .font(.system(.caption2, design: .monospaced, weight: .bold))
                                        .padding(.horizontal, 5)
                                        .padding(.vertical, 1)
                                        .background(.orange.opacity(0.18))
                                        .foregroundStyle(.orange)
                                        .clipShape(RoundedRectangle(cornerRadius: 4))

                                    if let dt = alert.issueTime {
                                        Text(dt.formatted(date: .abbreviated, time: .shortened))
                                            .font(.caption2)
                                            .foregroundStyle(.secondary)
                                    }
                                }
                                Text(alert.headline)
                                    .font(.caption)
                                    .lineLimit(2)
                            }
                            Divider().opacity(0.4)
                        }
                    }
                }
            }
        }
    }
}

private struct DetailCardContainer<Content: View>: View {
    let title: String
    let subtitle: String
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.headline)
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            content()
                .frame(minHeight: 170, maxHeight: 220)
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
