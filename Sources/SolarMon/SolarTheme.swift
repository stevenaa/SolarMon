import SwiftUI
import SolarMonCore

extension AppTheme {
    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }

    var systemImage: String {
        switch self {
        case .system: return "circle.lefthalf.filled"
        case .light: return "sun.max"
        case .dark: return "moon.stars"
        }
    }
}

enum SolarTheme {
    static func color(for flare: FlareClassification) -> Color {
        switch flare.letter {
        case .A, .B: return .green
        case .C: return .yellow
        case .M: return .orange
        case .X: return .red
        }
    }

    static func color(for kp: Double) -> Color {
        switch kp {
        case ..<4.0: return .green
        case 4.0..<5.0: return .yellow
        case 5.0..<6.0: return .orange
        case 6.0..<7.0: return Color(red: 1.0, green: 0.35, blue: 0.1)
        default: return .red
        }
    }

    static func color(forScale level: Int) -> Color {
        switch level {
        case 0: return .green
        case 1: return .yellow
        case 2: return .orange
        case 3: return Color(red: 1.0, green: 0.35, blue: 0.1)
        default: return .red
        }
    }

    static func color(forBz bz: Double) -> Color {
        if bz <= -10 { return .red }
        if bz <= -5 { return .orange }
        if bz < 0 { return .yellow }
        return .cyan
    }
}

struct ScaleBadge: View {
    let prefix: String
    let title: String
    let entry: NOAAScaleEntry

    var body: some View {
        HStack(spacing: 6) {
            Text("\(prefix)\(entry.scale)")
                .font(.system(.caption, design: .monospaced, weight: .bold))
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(SolarTheme.color(forScale: entry.scale).opacity(0.22))
                .foregroundStyle(SolarTheme.color(forScale: entry.scale))
                .clipShape(RoundedRectangle(cornerRadius: 5))

            VStack(alignment: .leading, spacing: 0) {
                Text(title)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                Text(entry.text.capitalized)
                    .font(.caption2.weight(.medium))
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(.quaternary.opacity(0.4))
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }
}

struct MetricCard: View {
    let title: String
    let value: String
    let subtitle: String
    let accent: Color
    let systemImage: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label(title, systemImage: systemImage)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                Circle()
                    .fill(accent)
                    .frame(width: 8, height: 8)
            }

            Text(value)
                .font(.system(size: 28, weight: .bold, design: .rounded))
                .foregroundStyle(accent)
                .lineLimit(1)
                .minimumScaleFactor(0.7)

            Text(subtitle)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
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

struct RemoteImageryBox: View {
    let url: URL
    let loadingText: String
    let offlineText: String
    let fallbackSymbol: String
    let accent: Color

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 10)
                .fill(Color.black)

            AsyncImage(url: url) { phase in
                switch phase {
                case .empty:
                    ProgressView(loadingText)
                        .tint(accent)
                case .success(let image):
                    image
                        .resizable()
                        .scaledToFit()
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                case .failure:
                    VStack(spacing: 6) {
                        Image(systemName: fallbackSymbol)
                            .font(.title2)
                            .foregroundStyle(accent)
                        Text(offlineText)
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
}
