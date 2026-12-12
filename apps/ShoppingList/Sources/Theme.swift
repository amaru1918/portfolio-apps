import SwiftUI
import UIKit

extension Color {
    /// Main accent: fresh basil green.
    static let basil = Color(light: 0x1E7A4C, dark: 0x4CC98A)
    /// Second accent for the cart: tangerine.
    static let tangerine = Color(light: 0xC8561A, dark: 0xFF9A52)
    static let pageBackground = Color(light: 0xF5F1E6, dark: 0x0E1310)
    static let cardBackground = Color(light: 0xFFFFFF, dark: 0x1A211D)
    static let softInk = Color(light: 0x56605A, dark: 0xA0ABA4)

    init(light: UInt32, dark: UInt32) {
        self.init(uiColor: UIColor { traits in
            UIColor(hex: traits.userInterfaceStyle == .dark ? dark : light)
        })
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

struct SectionHeader: View {
    let title: LocalizedStringKey
    let count: Int
    let color: Color

    var body: some View {
        HStack {
            Text(title)
            Spacer()
            Text(count, format: .number)
                .monospacedDigit()
                .padding(.horizontal, 9)
                .padding(.vertical, 2)
                .background(color.opacity(0.15), in: Capsule())
        }
        .font(.subheadline.weight(.semibold))
        .foregroundStyle(color)
        .textCase(nil)
        .accessibilityElement(children: .combine)
    }
}
