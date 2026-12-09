import SwiftUI
import Charts
import Observation
import SolarMonCore

@MainActor
@Observable
final class ChartHoverState {
    var selectedDate: Date?
}

struct XRayFluxChartCard: View {
    let series: [XRayDataPoint]
    private let hover = ChartHoverState()

    private var hoveredPoint: XRayDataPoint? {
        guard let target = hover.selectedDate else { return nil }
        return series.min(by: {
            abs($0.timestamp.timeIntervalSince(target)) < abs($1.timestamp.timeIntervalSince(target))
        })
    }

    var body: some View {
        @Bindable var hover = hover
        ChartCardContainer(
            title: "GOES X-Ray Flux (0.1–0.8 nm)",
            subtitle: hoveredPoint.map {
                let fc = FlareClassification(flux: $0.longFlux).formatted
                return "\($0.timestamp.formatted(date: .omitted, time: .shortened)) • \(fc)"
            } ?? "24-hour soft X-ray irradiance & flare thresholds"
        ) {
            if series.isEmpty {
                EmptyChartPlaceholder(message: "No X-ray telemetry available")
            } else {
                Chart {
                    RuleMark(y: .value("C-Class", -6.0))
                        .foregroundStyle(.yellow.opacity(0.45))
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                        .annotation(position: .top, alignment: .leading) {
                            Text("C1").font(.caption2).foregroundStyle(.yellow)
                        }

                    RuleMark(y: .value("M-Class", -5.0))
                        .foregroundStyle(.orange.opacity(0.55))
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                        .annotation(position: .top, alignment: .leading) {
                            Text("M1").font(.caption2).foregroundStyle(.orange)
                        }

                    RuleMark(y: .value("X-Class", -4.0))
                        .foregroundStyle(.red.opacity(0.6))
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                        .annotation(position: .top, alignment: .leading) {
                            Text("X1").font(.caption2).foregroundStyle(.red)
                        }

                    ForEach(series) { point in
                        AreaMark(
                            x: .value("Time", point.timestamp),
                            yStart: .value("Baseline", -9.0),
                            yEnd: .value("Log Flux", point.log10LongFlux)
                        )
                        .foregroundStyle(
                            LinearGradient(
                                colors: [.orange.opacity(0.35), .orange.opacity(0.02)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )

                        LineMark(
                            x: .value("Time", point.timestamp),
                            y: .value("Log Flux", point.log10LongFlux)
                        )
                        .foregroundStyle(.orange)
                        .lineStyle(StrokeStyle(lineWidth: 2))
                    }

                    if let hoveredPoint {
                        RuleMark(x: .value("Selected", hoveredPoint.timestamp))
                            .foregroundStyle(.primary.opacity(0.4))
                            .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 3]))
                    }
                }
                .chartXSelection(value: $hover.selectedDate)
                .chartYScale(domain: -9.0 ... -3.0)
                .chartYAxis {
                    AxisMarks(values: [-8.0, -7.0, -6.0, -5.0, -4.0, -3.0]) { value in
                        AxisGridLine()
                        AxisValueLabel {
                            if let v = value.as(Double.self) {
                                Text(Self.flareAxisLabel(for: v))
                                    .font(.caption2.monospaced())
                            }
                        }
                    }
                }
                .chartXAxis {
                    AxisMarks(values: .automatic(desiredCount: 5)) {
                        AxisGridLine()
                        AxisValueLabel(format: .dateTime.hour().minute())
                    }
                }
                .padding(.trailing, 8)
            }
        }
    }

    private static func flareAxisLabel(for logValue: Double) -> String {
        switch Int(logValue.rounded()) {
        case -8: return "A1"
        case -7: return "B1"
        case -6: return "C1"
        case -5: return "M1"
        case -4: return "X1"
        case -3: return "X10"
        default: return ""
        }
    }
}

struct KpIndexChartCard: View {
    let series: [KpDataPoint]
    private let hover = ChartHoverState()

    private var hoveredPoint: KpDataPoint? {
        guard let target = hover.selectedDate else { return nil }
        return series.min(by: {
            abs($0.timestamp.timeIntervalSince(target)) < abs($1.timestamp.timeIntervalSince(target))
        })
    }

    var body: some View {
        @Bindable var hover = hover
        ChartCardContainer(
            title: "Planetary Kp Index & 3-Day Forecast",
            subtitle: hoveredPoint.map {
                let kind = $0.isForecast ? "Forecast" : "Observed"
                return "\($0.timestamp.formatted(date: .abbreviated, time: .shortened)) • Kp \(String(format: "%.1f", $0.kp)) (\(kind))"
            } ?? "Solid: Observed • Translucent: 3-day SWPC forecast (Kp ≥ 5 storm)"
        ) {
            if series.isEmpty {
                EmptyChartPlaceholder(message: "No Kp telemetry available")
            } else {
                Chart {
                    RuleMark(y: .value("Storm Threshold", 5.0))
                        .foregroundStyle(.orange.opacity(0.6))
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                        .annotation(position: .top, alignment: .leading) {
                            Text("G1 Storm (Kp 5)")
                                .font(.caption2)
                                .foregroundStyle(.orange)
                        }

                    ForEach(series) { point in
                        BarMark(
                            x: .value("Time", point.timestamp),
                            y: .value("Kp", point.kp)
                        )
                        .foregroundStyle(SolarTheme.color(for: point.kp).opacity(point.isForecast ? 0.45 : 1.0))
                        .cornerRadius(3)
                    }

                    if let hoveredPoint {
                        RuleMark(x: .value("Selected", hoveredPoint.timestamp))
                            .foregroundStyle(.primary.opacity(0.4))
                            .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 3]))
                    }
                }
                .chartXSelection(value: $hover.selectedDate)
                .chartYScale(domain: 0.0 ... 9.0)
                .chartYAxis {
                    AxisMarks(values: [0, 2, 4, 5, 7, 9])
                }
                .chartXAxis {
                    AxisMarks(values: .automatic(desiredCount: 5)) {
                        AxisGridLine()
                        AxisValueLabel(format: .dateTime.month(.abbreviated).day())
                    }
                }
                .padding(.trailing, 8)
            }
        }
    }
}

struct SolarWindChartCard: View {
    let series: [SolarWindDataPoint]

    private var windSpeedPoints: [SolarWindDataPoint] {
        series.filter { $0.speedKmS != nil }
    }

    private var bzPoints: [SolarWindDataPoint] {
        series.filter { $0.bzNT != nil }
    }

    var body: some View {
        ChartCardContainer(
            title: "Real-Time Solar Wind & IMF Bz",
            subtitle: "L1 upstream speed (km/s) and southward magnetic field (nT)"
        ) {
            if windSpeedPoints.isEmpty && bzPoints.isEmpty {
                EmptyChartPlaceholder(message: "No L1 solar wind telemetry available")
            } else {
                VStack(spacing: 10) {
                    if !windSpeedPoints.isEmpty {
                        Chart(windSpeedPoints) { point in
                            LineMark(
                                x: .value("Time", point.timestamp),
                                y: .value("Speed", point.speedKmS ?? 0)
                            )
                            .foregroundStyle(.cyan)
                            .lineStyle(StrokeStyle(lineWidth: 2))
                        }
                        .chartYAxisLabel("km/s")
                        .chartYScale(domain: .automatic(includesZero: false))
                        .chartXAxis(.hidden)
                        .frame(minHeight: 75, maxHeight: .infinity)
                    }

                    if !bzPoints.isEmpty {
                        Chart {
                            RuleMark(y: .value("Zero", 0.0))
                                .foregroundStyle(.secondary.opacity(0.4))
                            ForEach(bzPoints) { point in
                                LineMark(
                                    x: .value("Time", point.timestamp),
                                    y: .value("Bz", point.bzNT ?? 0)
                                )
                                .foregroundStyle(.purple)
                                .lineStyle(StrokeStyle(lineWidth: 2))
                            }
                        }
                        .chartYAxisLabel("Bz (nT)")
                        .chartXAxis {
                            AxisMarks(values: .automatic(desiredCount: 5)) {
                                AxisGridLine()
                                AxisValueLabel(format: .dateTime.hour().minute())
                            }
                        }
                        .frame(minHeight: 85, maxHeight: .infinity)
                    }
                }
            }
        }
    }
}

struct ProtonFluxChartCard: View {
    let series: [ProtonFluxPoint]
    private let hover = ChartHoverState()

    private var hoveredPoint: ProtonFluxPoint? {
        guard let target = hover.selectedDate else { return nil }
        return series.min(by: {
            abs($0.timestamp.timeIntervalSince(target)) < abs($1.timestamp.timeIntervalSince(target))
        })
    }

    var body: some View {
        @Bindable var hover = hover
        ChartCardContainer(
            title: "GOES Proton Flux (≥10 MeV)",
            subtitle: hoveredPoint.map {
                "\($0.timestamp.formatted(date: .omitted, time: .shortened)) • \(String(format: "%.2f", $0.flux10MeV)) pfu"
            } ?? "Solar radiation storm monitor (S1 threshold = 10 pfu)"
        ) {
            if series.isEmpty {
                EmptyChartPlaceholder(message: "No proton flux telemetry available")
            } else {
                Chart {
                    RuleMark(y: .value("S1", 1.0))
                        .foregroundStyle(.yellow.opacity(0.6))
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                        .annotation(position: .top, alignment: .leading) {
                            Text("S1 (10 pfu)").font(.caption2).foregroundStyle(.yellow)
                        }

                    RuleMark(y: .value("S2", 2.0))
                        .foregroundStyle(.orange.opacity(0.6))
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                        .annotation(position: .top, alignment: .leading) {
                            Text("S2 (100 pfu)").font(.caption2).foregroundStyle(.orange)
                        }

                    ForEach(series) { point in
                        LineMark(
                            x: .value("Time", point.timestamp),
                            y: .value("Log Flux", point.log10Flux10MeV)
                        )
                        .foregroundStyle(.mint)
                        .lineStyle(StrokeStyle(lineWidth: 2))
                    }

                    if let hoveredPoint {
                        RuleMark(x: .value("Selected", hoveredPoint.timestamp))
                            .foregroundStyle(.primary.opacity(0.4))
                            .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 3]))
                    }
                }
                .chartXSelection(value: $hover.selectedDate)
                .chartYScale(domain: -2.0 ... 4.0)
                .chartYAxis {
                    AxisMarks(values: [-2.0, -1.0, 0.0, 1.0, 2.0, 3.0, 4.0]) { value in
                        AxisGridLine()
                        AxisValueLabel {
                            if let v = value.as(Double.self) {
                                Text(Self.pfuLabel(for: v))
                                    .font(.caption2.monospaced())
                            }
                        }
                    }
                }
                .chartXAxis {
                    AxisMarks(values: .automatic(desiredCount: 5)) {
                        AxisGridLine()
                        AxisValueLabel(format: .dateTime.hour().minute())
                    }
                }
                .padding(.trailing, 8)
            }
        }
    }

    private static func pfuLabel(for logValue: Double) -> String {
        switch Int(logValue.rounded()) {
        case -2: return "0.01"
        case -1: return "0.1"
        case 0: return "1"
        case 1: return "10"
        case 2: return "100"
        case 3: return "1k"
        case 4: return "10k"
        default: return ""
        }
    }
}

private struct ChartCardContainer<Content: View>: View {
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
                    .lineLimit(1)
            }

            content()
                .frame(minHeight: 190, maxHeight: .infinity)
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

private struct EmptyChartPlaceholder: View {
    let message: String

    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: "waveform.path.ecg")
                .font(.title2)
                .foregroundStyle(.secondary)
            Text(message)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
