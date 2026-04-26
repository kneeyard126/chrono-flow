import SwiftUI
import ChronoFlowDomain

enum FlowTheme {
    static let background = Color(red: 244 / 255, green: 246 / 255, blue: 1.0)
    static let surface = Color.white
    static let surfaceLow = Color(red: 234 / 255, green: 241 / 255, blue: 1.0)
    static let surfaceHigh = Color(red: 210 / 255, green: 228 / 255, blue: 1.0)
    static let surfaceHighest = Color(red: 201 / 255, green: 222 / 255, blue: 1.0)
    static let text = Color(red: 32 / 255, green: 48 / 255, blue: 68 / 255)
    static let secondaryText = Color(red: 77 / 255, green: 93 / 255, blue: 115 / 255)
    static let outline = Color(red: 104 / 255, green: 120 / 255, blue: 143 / 255).opacity(0.18)
    static let primary = Color(red: 0 / 255, green: 80 / 255, blue: 212 / 255)
    static let primarySoft = Color(red: 123 / 255, green: 156 / 255, blue: 1.0)
    static let secondary = Color(red: 0 / 255, green: 105 / 255, blue: 71 / 255)
    static let tertiary = Color(red: 129 / 255, green: 81 / 255, blue: 0 / 255)
    static let neutral = Color(red: 110 / 255, green: 122 / 255, blue: 143 / 255)
    static let shadow = Color.black.opacity(0.06)
    static let gradient = LinearGradient(
        colors: [primary, primarySoft],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
}

extension ActivityPalette {
    var color: Color {
        switch self {
        case .primary: FlowTheme.primary
        case .secondary: FlowTheme.secondary
        case .tertiary: FlowTheme.tertiary
        case .neutral: FlowTheme.neutral
        }
    }

    var background: Color {
        color.opacity(0.12)
    }
}

extension ActivityGroup {
    var tintColor: Color {
        switch self {
        case .work: FlowTheme.primary
        case .health: FlowTheme.secondary
        case .personal: FlowTheme.tertiary
        case .entertainment: FlowTheme.tertiary
        case .admin: FlowTheme.neutral
        }
    }
}

extension RewardTier {
    var accentColor: Color {
        switch self {
        case .spark: FlowTheme.primary
        case .momentum: FlowTheme.secondary
        case .rare: FlowTheme.tertiary
        }
    }
}

extension Date {
    func flowTimeString() -> String {
        formatted(date: .omitted, time: .shortened)
    }

    func flowHourTitle(calendar: Calendar = .current) -> String {
        let start = calendar.dateInterval(of: .hour, for: self)?.start ?? self
        let end = calendar.date(byAdding: .hour, value: 1, to: start) ?? self
        return "\(start.formatted(date: .omitted, time: .shortened)) - \(end.formatted(date: .omitted, time: .shortened))"
    }
}

extension Int {
    var asHourMinute: String {
        let hours = self / 60
        let minutes = self % 60
        return String(format: "%02d:%02d", hours, minutes)
    }
}

struct FlowCard<Content: View>: View {
    let background: Color
    let content: Content

    init(
        background: Color = FlowTheme.surface,
        @ViewBuilder content: () -> Content
    ) {
        self.background = background
        self.content = content()
    }

    var body: some View {
        content
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(background)
            .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
            .shadow(color: FlowTheme.shadow, radius: 20, x: 0, y: 12)
    }
}

struct SectionLabel: View {
    let eyebrow: String
    let title: String
    let action: String?
    var actionHandler: (() -> Void)?

    var body: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 6) {
                Text(eyebrow.uppercased())
                    .font(.caption.weight(.semibold))
                    .tracking(1.2)
                    .foregroundStyle(FlowTheme.secondaryText)
                Text(title)
                    .font(.system(size: 28, weight: .heavy, design: .rounded))
                    .foregroundStyle(FlowTheme.text)
            }

            Spacer()

            if let action {
                Button(action, action: { actionHandler?() })
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(FlowTheme.primary)
            }
        }
    }
}

struct TagChip: View {
    let text: String
    let foreground: Color
    let background: Color

    init(text: String, foreground: Color = FlowTheme.primary, background: Color = FlowTheme.surfaceHigh) {
        self.text = text
        self.foreground = foreground
        self.background = background
    }

    var body: some View {
        Text(text)
            .font(.footnote.weight(.semibold))
            .foregroundStyle(foreground)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(background)
            .clipShape(Capsule())
    }
}

struct MetricTile: View {
    let title: String
    let value: String
    let subtitle: String
    let accent: Color

    var body: some View {
        FlowCard(background: FlowTheme.surface) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text(title.uppercased())
                        .font(.caption.weight(.bold))
                        .tracking(1.1)
                        .foregroundStyle(FlowTheme.secondaryText)
                    Spacer()
                    Image(systemName: "sparkle")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(accent)
                }

                Text(value)
                    .font(.system(size: 34, weight: .black, design: .rounded))
                    .foregroundStyle(FlowTheme.text)

                Text(subtitle)
                    .font(.footnote)
                    .foregroundStyle(FlowTheme.secondaryText)
            }
        }
    }
}

struct ProgressRing: View {
    let progress: Double
    let label: String
    let title: String

    var body: some View {
        ZStack {
            Circle()
                .stroke(FlowTheme.surfaceHigh, lineWidth: 12)
            Circle()
                .trim(from: 0, to: min(max(progress, 0.02), 1))
                .stroke(FlowTheme.gradient, style: StrokeStyle(lineWidth: 12, lineCap: .round))
                .rotationEffect(.degrees(-90))
            VStack(spacing: 4) {
                Text(label)
                    .font(.system(size: 34, weight: .black, design: .rounded))
                    .foregroundStyle(FlowTheme.text)
                Text(title.uppercased())
                    .font(.caption2.weight(.bold))
                    .tracking(1.6)
                    .foregroundStyle(FlowTheme.secondaryText)
            }
        }
    }
}

struct PrimaryCapsuleButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(.white)
            .padding(.horizontal, 18)
            .padding(.vertical, 14)
            .frame(maxWidth: .infinity)
            .background(FlowTheme.gradient)
            .clipShape(Capsule())
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .shadow(color: FlowTheme.primary.opacity(0.22), radius: 18, x: 0, y: 10)
    }
}

struct SecondaryCapsuleButtonStyle: ButtonStyle {
    let tint: Color

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(tint)
            .padding(.horizontal, 18)
            .padding(.vertical, 14)
            .frame(maxWidth: .infinity)
            .background(tint.opacity(0.12))
            .clipShape(Capsule())
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
    }
}

struct FloatingCapturePanel<Badge: View, Content: View>: View {
    let heightRatio: CGFloat
    let minHeight: CGFloat
    let maxHeight: CGFloat
    let badge: Badge
    let content: Content

    init(
        heightRatio: CGFloat = 0.5,
        minHeight: CGFloat = 360,
        maxHeight: CGFloat = 460,
        @ViewBuilder badge: () -> Badge,
        @ViewBuilder content: () -> Content
    ) {
        self.heightRatio = heightRatio
        self.minHeight = minHeight
        self.maxHeight = maxHeight
        self.badge = badge()
        self.content = content()
    }

    var body: some View {
        GeometryReader { proxy in
            let panelHeight = min(max(proxy.size.height * heightRatio, minHeight), maxHeight)

            ZStack(alignment: .top) {
                RoundedRectangle(cornerRadius: 34, style: .continuous)
                    .fill(FlowTheme.surface)
                    .shadow(color: FlowTheme.shadow.opacity(1.2), radius: 28, x: 0, y: 18)

                content
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                    .padding(.horizontal, 20)
                    .padding(.top, 84)
                    .padding(.bottom, 22)

                badge
                    .offset(y: -42)
            }
            .frame(maxWidth: .infinity)
            .frame(height: panelHeight, alignment: .top)
            .frame(maxHeight: .infinity, alignment: .bottom)
            .padding(.top, 42)
        }
        .frame(minHeight: minHeight + 42)
    }
}
