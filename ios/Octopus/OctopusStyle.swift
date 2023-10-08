import SwiftUI

enum OctopusPalette {
    static let canvas = adaptive(light: 0xFAF6EF, dark: 0x191823)
    static let surface = adaptive(light: 0xFFFCF7, dark: 0x242231)
    static let accent = adaptive(light: 0x564493, dark: 0xC5B6FF)
    static let lavender = adaptive(light: 0xEDE6FA, dark: 0x34294C)
    static let cool = adaptive(light: 0x266468, dark: 0x8BD8D6)
    static let mist = adaptive(light: 0xDDEFEA, dark: 0x233D44)
    static let muted = adaptive(light: 0x615B70, dark: 0xC0B9CD)
    static let border = adaptive(light: 0xE7DFED, dark: 0x3B354A)
    static let onAccent = adaptive(light: 0xFFFFFF, dark: 0x191823)

    private static func adaptive(light: UInt32, dark: UInt32) -> Color {
        Color(uiColor: UIColor { traits in
            let value = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: Double((value >> 16) & 255) / 255,
                           green: Double((value >> 8) & 255) / 255,
                           blue: Double(value & 255) / 255, alpha: 1)
        })
    }
}

struct OctopusCard<Content: View>: View {
    let content: Content

    init(@ViewBuilder content: () -> Content) { self.content = content() }

    var body: some View {
        content
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(18)
            .background(OctopusPalette.surface, in: RoundedRectangle(cornerRadius: 22))
            .overlay {
                RoundedRectangle(cornerRadius: 22).strokeBorder(OctopusPalette.border)
            }
    }
}

struct OctopusStatus: View {
    let title: String
    let icon: String
    var attention = false

    var body: some View {
        Label(title, systemImage: icon)
            .font(.caption.weight(.semibold))
            .foregroundStyle(attention ? OctopusPalette.accent : OctopusPalette.cool)
            .padding(.vertical, 7)
            .padding(.horizontal, 10)
            .background(attention ? OctopusPalette.lavender : OctopusPalette.mist,
                        in: RoundedRectangle(cornerRadius: 10))
    }
}

struct OctopusHero: View {
    let title: String
    let detail: String
    let artwork: String
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if typeSize.isAccessibilitySize {
                text
            } else {
                HStack(spacing: 8) {
                    text
                    Spacer(minLength: 0)
                    mascot(size: typeSize > .large ? 76 : 104)
                }
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            RoundedRectangle(cornerRadius: 26)
                .fill(LinearGradient(colors: [OctopusPalette.lavender, OctopusPalette.surface],
                                     startPoint: .topTrailing, endPoint: .bottomLeading))
        }
        .overlay { RoundedRectangle(cornerRadius: 26).strokeBorder(OctopusPalette.border) }
    }

    private var text: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.system(typeSize.isAccessibilitySize ? .title2 : .title, design: .rounded, weight: .bold))
                .accessibilityAddTraits(.isHeader)
            Text(detail).font(.subheadline).foregroundStyle(OctopusPalette.muted)
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private func mascot(size: CGFloat) -> some View {
        Image(artwork)
            .resizable()
            .scaledToFit()
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}

/// A scrolling screen with one main action that stays in reach.
struct OctopusScreen<Content: View, Bar: View>: View {
    @ViewBuilder let content: Content
    @ViewBuilder let bar: Bar

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) { content }
                .frame(maxWidth: 620)
                .padding(.horizontal, 20)
                .padding(.vertical, 12)
                .frame(maxWidth: .infinity)
        }
        .scrollEdgeEffectStyle(.soft, for: .all)
        .background(OctopusPalette.canvas)
        .safeAreaBar(edge: .bottom) {
            VStack(spacing: 10) { bar }
                // Larger text would leave no room for the content above the action.
                .dynamicTypeSize(...DynamicTypeSize.accessibility2)
                .frame(maxWidth: 620)
                .padding(.horizontal, 20)
                .padding(.vertical, 10)
        }
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct OctopusPrimaryButton: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body.weight(.semibold))
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity, minHeight: 28)
            .padding(.vertical, 12)
            .padding(.horizontal, 16)
            .foregroundStyle(isEnabled ? OctopusPalette.onAccent : OctopusPalette.muted)
            .background(isEnabled ? OctopusPalette.accent : OctopusPalette.border, in: .rect(cornerRadius: 26))
            .opacity(configuration.isPressed ? 0.75 : 1)
            .contentShape(.rect(cornerRadius: 26))
    }
}

/// The whole path in one line: where the owner is and what is left.
struct SetupSteps: View {
    static let titles = ["Connect", "Metrics", "Export"]
    let current: Int
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        Group {
            if typeSize.isAccessibilitySize {
                Text("Step \(current) of \(Self.titles.count)")
                    .font(.subheadline.weight(.semibold)).foregroundStyle(OctopusPalette.muted)
            } else {
                HStack(spacing: 8) {
                    ForEach(1...Self.titles.count, id: \.self) { step in
                        if step > 1 {
                            Capsule().fill(step <= current ? OctopusPalette.accent : OctopusPalette.border)
                                .frame(height: 2)
                        }
                        HStack(spacing: 6) {
                            Image(systemName: step < current ? "checkmark.circle.fill" : "\(step).circle\(step == current ? ".fill" : "")")
                            Text(Self.titles[step - 1]).fixedSize()
                        }
                        .font(.footnote.weight(step == current ? .semibold : .regular))
                        .foregroundStyle(step <= current ? OctopusPalette.accent : OctopusPalette.muted)
                    }
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Step \(current) of \(Self.titles.count), \(Self.titles[current - 1])")
        .accessibilityIdentifier("setup-step")
    }
}

/// A card row that opens another screen.
struct OctopusLinkRow: View {
    let title: String
    let value: String
    let icon: String

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .foregroundStyle(OctopusPalette.accent)
                .frame(width: 26)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).foregroundStyle(.primary)
                Text(value).font(.subheadline).foregroundStyle(OctopusPalette.muted)
                    .multilineTextAlignment(.leading)
            }
            Spacer(minLength: 4)
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(OctopusPalette.muted)
                .accessibilityHidden(true)
        }
        .frame(minHeight: 44)
        .contentShape(.rect)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue(value)
    }
}
