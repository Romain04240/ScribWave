// SPDX-License-Identifier: GPL-3.0-only
import BetterWisprCore
import SwiftUI

enum ScribWavePalette {
    static let ink = Color(red: 0.045, green: 0.095, blue: 0.17)
    static let navy = Color(red: 0.08, green: 0.19, blue: 0.31)
    static let mint = Color(red: 0.48, green: 0.92, blue: 0.77)

    static func accent(for scheme: ColorScheme) -> Color {
        scheme == .dark ? mint : Color(red: 0.08, green: 0.38, blue: 0.32)
    }
}

struct ScribWaveWordmark: View {
    var size: CGFloat = 30

    var body: some View {
        HStack(spacing: 9) {
            BrandMark(size: size)
            Text(L10n.tr("ScribWave"))
                .font(.system(size: size * 0.54, weight: .semibold, design: .rounded))
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }
}

struct ScribWaveIcon: View {
    let symbol: String
    var size: CGFloat = 34
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let accent = ScribWavePalette.accent(for: scheme)
        Image(systemName: symbol)
            .font(.system(size: size * 0.49, weight: .semibold))
            .foregroundStyle(accent)
            .frame(width: size, height: size)
            .background(accent.opacity(0.12), in: .rect(cornerRadius: size * 0.28))
            .accessibilityHidden(true)
    }
}

struct ScribWavePanel: ViewModifier {
    var radius: CGFloat = 14
    var highlighted = false
    @Environment(\.colorScheme) private var scheme
    @Environment(\.colorSchemeContrast) private var contrast

    func body(content: Content) -> some View {
        let outline = RoundedRectangle(cornerRadius: radius, style: .continuous)
        let accent = ScribWavePalette.accent(for: scheme)
        content
            .background {
                outline.fill(.cardFill)
                if highlighted { outline.fill(accent.opacity(0.065)) }
            }
            .overlay {
                outline.strokeBorder(highlighted ? accent.opacity(0.35) : Color.primary.opacity(contrast == .increased ? 0.28 : 0.12))
                    .allowsHitTesting(false)
            }
    }
}

struct ScribWaveActionLabel: View {
    let title: String
    let detail: String
    let symbol: String

    var body: some View {
        HStack(alignment: .center, spacing: 9) {
            ScribWaveIcon(symbol: symbol, size: 28)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.body.weight(.semibold))
                Text(detail).font(.callout).foregroundStyle(.secondary)
            }
            .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 6)
            Image(systemName: "chevron.right")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .frame(maxWidth: .infinity, minHeight: 38, alignment: .leading)
        .contentShape(.rect(cornerRadius: 10))
        .accessibilityElement(children: .combine)
    }
}

struct ScribWaveActionButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(Color.primary.opacity(configuration.isPressed ? 0.10 : 0.025), in: .rect(cornerRadius: 10))
    }
}

struct ScribWavePrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var enabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body.weight(.semibold))
            .foregroundStyle(enabled ? ScribWavePalette.ink : Color.secondary)
            .padding(.horizontal, 15)
            .padding(.vertical, 8)
            .background(enabled ? ScribWavePalette.mint : Color.primary.opacity(0.08), in: .rect(cornerRadius: 9))
            .opacity(configuration.isPressed ? 0.79 : 1)
    }
}

struct ScribWaveIntroPanel: View {
    let title: String
    let subtitle: String
    var symbol: String?

    var body: some View {
        HStack(alignment: .center, spacing: 16) {
            VStack(alignment: .leading, spacing: 10) {
                ScribWaveWordmark(size: 32)
                    .foregroundStyle(ScribWavePalette.mint)
                Text(title)
                    .font(.system(.largeTitle, design: .rounded).weight(.semibold))
                    .accessibilityAddTraits(.isHeader)
                Text(subtitle)
                    .font(.title3)
                    .foregroundStyle(.white.opacity(0.79))
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            if let symbol {
                Image(systemName: symbol)
                    .font(.system(size: 32, weight: .medium))
                    .foregroundStyle(ScribWavePalette.mint)
                    .frame(width: 58, height: 58)
                    .background(.white.opacity(0.10), in: .rect(cornerRadius: 16))
                    .accessibilityHidden(true)
            }
        }
        .foregroundStyle(.white)
        .padding(22)
        .background {
            let shape = RoundedRectangle(cornerRadius: 20, style: .continuous)
            shape.fill(LinearGradient(colors: [ScribWavePalette.navy, ScribWavePalette.ink],
                                      startPoint: .topLeading, endPoint: .bottomTrailing))
                .overlay(alignment: .trailing) {
                    BrandGlyph()
                        .stroke(ScribWavePalette.mint.opacity(0.14), style: StrokeStyle(lineWidth: 2, lineCap: .round))
                        .frame(width: 172, height: 150)
                        .offset(x: 28, y: 32)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
                .clipShape(shape)
        }
    }
}
