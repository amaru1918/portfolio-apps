import SwiftUI
import UIKit

extension Color {
    /// Main accent: deep ink indigo.
    static let ink = Color(light: 0x3E3BB8, dark: 0x9C99FF)
    /// Due cards and highlights: marigold.
    static let marigold = Color(light: 0xA9690A, dark: 0xFFC24D)
    static let knowGreen = Color(light: 0x1D7F55, dark: 0x4FD18F)
    static let againCoral = Color(light: 0xBF3B35, dark: 0xFF7A70)
    static let pageBackground = Color(light: 0xF1F0F8, dark: 0x0B0B15)
    static let cardBackground = Color(light: 0xFFFFFF, dark: 0x1A1A2B)
    static let softInk = Color(light: 0x585770, dark: 0xA6A5BD)
    /// Text on filled buttons: white on the light theme, near-black on the bright dark-theme colors.
    static let onAccent = Color(light: 0xFFFFFF, dark: 0x0B0B15)

    init(light: UInt32, dark: UInt32) {
        self.init(uiColor: UIColor { traits in
            UIColor(hex: traits.userInterfaceStyle == .dark ? dark : light)
        })
    }

    /// Colour of a Leitner box, from "just started" to "learned".
    static func box(_ box: Int) -> Color {
        switch Leitner.clamped(box) {
        case 1: againCoral
        case 2: Color(light: 0xC25A14, dark: 0xFF9F5A)
        case 3: Color(light: 0x9C7A00, dark: 0xF2CB3A)
        case 4: Color(light: 0x23807A, dark: 0x5ED3C9)
        default: knowGreen
        }
    }
}

extension UIColor {
    convenience init(hex: UInt32) {
        self.init(
            red: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: 1
        )
    }
}

extension Font {
    /// Words on cards: a dictionary-like serif.
    static func word(_ style: Font.TextStyle, weight: Font.Weight = .semibold) -> Font {
        .system(style, design: .serif).weight(weight)
    }
}

/// A bar split into the five boxes, in proportion to the number of cards.
struct BoxBar: View {
    let counts: [Int]
    var height: CGFloat = 10

    var body: some View {
        GeometryReader { proxy in
            let total = counts.reduce(0, +)
            let filled = counts.filter { $0 > 0 }.count
            let width = proxy.size.width - CGFloat(max(filled - 1, 0)) * 2
            HStack(spacing: 2) {
                if total > 0 {
                    ForEach(counts.indices, id: \.self) { index in
                        if counts[index] > 0 {
                            Rectangle()
                                .fill(Color.box(index + 1))
                                .frame(width: width * CGFloat(counts[index]) / CGFloat(total))
                        }
                    }
                }
            }
        }
        .frame(height: height)
        .background(Color.softInk.opacity(0.15))
        .clipShape(Capsule())
        .accessibilityHidden(true)
    }
}

/// Small coloured square with the box number.
struct BoxChip: View {
    let box: Int

    var body: some View {
        Text(verbatim: "\(Leitner.clamped(box))")
            .font(.caption.weight(.bold))
            .monospacedDigit()
            .foregroundStyle(.white)
            .frame(minWidth: 24, minHeight: 24)
            .background(Color.box(box), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
            .accessibilityLabel(Text("Box \(Leitner.clamped(box))"))
    }
}

struct LanguageBadge: View {
    let code: String

    var body: some View {
        Text(verbatim: LanguageCatalog.shortCode(code))
            .font(.caption2.weight(.heavy))
            .monospaced()
            .foregroundStyle(Color.ink)
            .padding(.horizontal, 6)
            .padding(.vertical, 3)
            .background(Color.ink.opacity(0.12), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
            .accessibilityHidden(true)
    }
}

struct DueBadge: View {
    let count: Int

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: "clock.fill")
            Text(count, format: .number)
                .monospacedDigit()
        }
        .font(.caption.weight(.bold))
        .foregroundStyle(Color.marigold)
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(Color.marigold.opacity(0.16), in: Capsule())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Due: \(count)"))
    }
}

enum ReviewDate {
    /// "Monday 14 December" in the user's language.
    static func text(_ date: Date) -> String {
        date.formatted(.dateTime.weekday(.wide).day().month(.wide))
    }
}
