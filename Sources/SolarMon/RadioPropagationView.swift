import SwiftUI
import SolarMonCore

struct RadioPropagationView: View {
    let snapshot: SolarDashboardSnapshot?

    var body: some View {
        let report = RadioPropagationReport.evaluate(from: snapshot)

        GeometryReader { proxy in
            let contentWidth = max(proxy.size.width - 40, 320)
            let isTwoColumn = contentWidth >= 780
            let panelHeight: CGFloat = isTwoColumn ? max(320, proxy.size.height - 260) : 340

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    headerSection(report: report)
                    kpiGrid(width: contentWidth, report: report)
                    mainGrid(width: contentWidth, panelHeight: panelHeight, report: report)
                    vlfSection(width: contentWidth, report: report)
                }
                .frame(width: contentWidth, alignment: .leading)
                .padding(20)
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
    }

    private func headerSection(report: RadioPropagationReport) -> some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 8) {
                    Image(systemName: "dot.radiowaves.left.and.right")
                        .font(.title2)
                        .foregroundStyle(.cyan)
                    Text("HF Radio Wave Propagation")
                        .font(.title2.bold())
                }
                Text("Ionospheric conditions derived from NOAA SWPC F10.7, Kp, R/S scales & D-RAP")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Text(report.mufSummary)
                .font(.caption.weight(.semibold))
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(.cyan.opacity(0.15))
                .foregroundStyle(.cyan)
                .clipShape(RoundedRectangle(cornerRadius: 8))
        }
    }

    private func kpiGrid(width: CGFloat, report: RadioPropagationReport) -> some View {
        let columnCount: Int = if width >= 760 { 4 } else if width >= 440 { 2 } else { 1 }
        return LazyVGrid(
            columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: columnCount),
            spacing: 12
        ) {
            MetricCard(
                title: "D-Region Absorption",
                value: "R\(report.rScale)",
                subtitle: report.dRegionAbsorption,
                accent: SolarTheme.color(forScale: report.rScale),
                systemImage: "sun.haze.fill"
            )

            MetricCard(
                title: "Polar Cap Absorption",
                value: "S\(report.sScale)",
                subtitle: report.sScale == 0 ? "Normal polar paths" : "High-latitude HF attenuated",
                accent: SolarTheme.color(forScale: report.sScale),
                systemImage: "snowflake"
            )

            MetricCard(
                title: "Geomagnetic Noise",
                value: report.kp.map { String(format: "Kp %.1f", $0) } ?? "--",
                subtitle: report.geomagneticNoise,
                accent: report.kp.map { SolarTheme.color(for: $0) } ?? .secondary,
                systemImage: "waveform.path.ecg"
            )

            MetricCard(
                title: "Solar Flux (F10.7)",
                value: report.f107.map { "\(Int($0.rounded())) sfu" } ?? "--",
                subtitle: (report.f107 ?? 0) >= 120 ? "Favorable upper-HF F2 ionization" : "Moderate F2 ionization",
                accent: .yellow,
                systemImage: "antenna.radiowaves.left.and.right"
            )
        }
    }

    private func mainGrid(width: CGFloat, panelHeight: CGFloat, report: RadioPropagationReport) -> some View {
        let columnCount = width >= 780 ? 2 : 1
        return LazyVGrid(
            columns: Array(repeating: GridItem(.flexible(), spacing: 14), count: columnCount),
            spacing: 14
        ) {
            bandConditionsCard(report: report)
                .frame(height: panelHeight)
            drapMapCard
                .frame(height: panelHeight)
        }
    }

    private func bandConditionsCard(report: RadioPropagationReport) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text("HF & 6m Band Conditions")
                    .font(.headline)
                Text("Estimated daytime vs. nighttime skip reliability")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            ScrollView {
                VStack(spacing: 10) {
                    HStack {
                        Text("Band")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(.secondary)
                            .frame(width: 110, alignment: .leading)
                        Spacer()
                        Text("Day")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(.secondary)
                            .frame(width: 74, alignment: .center)
                        Text("Night")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(.secondary)
                            .frame(width: 74, alignment: .center)
                    }
                    .padding(.horizontal, 4)

                    Divider()

                    ForEach(report.bands) { band in
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(spacing: 8) {
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(band.bandName)
                                        .font(.callout.weight(.semibold))
                                    Text(band.frequencyRange)
                                        .font(.caption2.monospaced())
                                        .foregroundStyle(.secondary)
                                }
                                .frame(width: 120, alignment: .leading)

                                Spacer()

                                conditionPill(band.dayCondition)
                                    .frame(width: 74)
                                conditionPill(band.nightCondition)
                                    .frame(width: 74)
                            }

                            Text(band.notes)
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                        .padding(.vertical, 2)
                        Divider().opacity(0.4)
                    }
                }
            }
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

    private var drapMapCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text("NOAA D-RAP Global Absorption Map")
                    .font(.headline)
                Text("Real-time HF attenuation (MHz affected by solar X-rays & protons)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            RemoteImageryBox(
                url: RadioPropagationReport.drapGlobalURL,
                loadingText: "Loading D-RAP global map...",
                offlineText: "D-RAP map unavailable offline",
                fallbackSymbol: "globe",
                accent: .cyan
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

    private func conditionPill(_ condition: PropagationCondition) -> some View {
        let color: Color = switch condition {
        case .good: .green
        case .fair: .yellow
        case .poor: .orange
        case .blackout: .red
        }

        return Text(condition.rawValue)
            .font(.caption.weight(.bold))
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .frame(maxWidth: .infinity)
            .background(color.opacity(0.2))
            .foregroundStyle(color)
            .clipShape(RoundedRectangle(cornerRadius: 6))
    }

    private func vlfSection(width: CGFloat, report: RadioPropagationReport) -> some View {
        let columnCount: Int = if width >= 880 { 3 } else if width >= 540 { 2 } else { 1 }

        return VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text("VLF / SuperSID Solar Flare Beacons")
                    .font(.headline)
                Text("D-region Sudden Ionospheric Disturbance (SID) reference transmitters")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            LazyVGrid(
                columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: columnCount),
                spacing: 10
            ) {
                ForEach(report.vlfTransmitters) { tx in
                    HStack(spacing: 10) {
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 6) {
                                Text(tx.callsign)
                                    .font(.system(.callout, design: .monospaced, weight: .bold))
                                Text(tx.frequencyKHz)
                                    .font(.caption.monospaced())
                                    .foregroundStyle(.cyan)
                            }
                            Text(tx.location)
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }

                        Spacer()

                        let isElevated = tx.sidStatus != "Baseline"
                        Text(tx.sidStatus)
                            .font(.caption2.weight(.semibold))
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background((isElevated ? Color.orange : Color.green).opacity(0.18))
                            .foregroundStyle(isElevated ? Color.orange : Color.green)
                            .clipShape(RoundedRectangle(cornerRadius: 5))
                    }
                    .padding(10)
                    .background(.quaternary.opacity(0.35))
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.background.secondary)
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(.separator.opacity(0.5), lineWidth: 1)
        )
    }
}
