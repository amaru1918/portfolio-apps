import SwiftUI
import UIKit

// Style: warm paper, a dark "receipt" summary card, tomato accent and monospaced amounts.

extension Color {
    static let tomato = Color(light: 0xC8402A, dark: 0xFF7A5C)
    static let paper = Color(light: 0xF6F3EE, dark: 0x121110)
    static let card = Color(light: 0xFFFFFF, dark: 0x1F1D1B)
    static let softText = Color(light: 0x6B645D, dark: 0xA8A099)
    static let trialAmber = Color(light: 0x95580A, dark: 0xF5B95B)
    /// Text on filled buttons.
    static let onAccent = Color(light: 0xFFFFFF, dark: 0x1A1210)
    /// The summary card stays dark in both themes, like a printed receipt turned over.
    static let receipt = Color(light: 0x24211E, dark: 0x2B2825)
    static let receiptText = Color(light: 0xFBF8F3, dark: 0xFBF8F3)
    static let receiptSoft = Color(light: 0xBDB5AC, dark: 0xBDB5AC)
    static let receiptAccent = Color(light: 0xFF8E70, dark: 0xFF8E70)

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

/// Colours a subscription can have. White text stays readable on each of them.
enum Palette {
    static let hex: [UInt32] = [0xC8402A, 0xA8620A, 0x0F857A, 0x2F64A0, 0x6F4FA0, 0xBF3567, 0x3D8530, 0x55626F]

    static func color(_ index: Int) -> Color {
        let value = hex[((index % hex.count) + hex.count) % hex.count]
        return Color(light: value, dark: value)
    }

    static func name(_ index: Int) -> LocalizedStringKey {
        switch ((index % hex.count) + hex.count) % hex.count {
        case 0: "Tomato"
        case 1: "Amber"
        case 2: "Teal"
        case 3: "Blue"
        case 4: "Violet"
        case 5: "Pink"
        case 6: "Green"
        default: "Slate"
        }
    }
}

extension Font {
    /// Amounts look like a receipt.
    static func money(_ style: Font.TextStyle, weight: Font.Weight = .semibold) -> Font {
        .system(style, design: .monospaced).weight(weight)
    }
}

enum Money {
    static func text(_ amount: Decimal, _ code: String) -> String {
        amount.formatted(.currency(code: code))
    }
}

extension BillingPeriod {
    var title: LocalizedStringKey {
        switch self {
        case .week: "Week"
        case .month: "Month"
        case .year: "Year"
        }
    }

    var adjective: LocalizedStringKey {
        switch self {
        case .week: "Weekly"
        case .month: "Monthly"
        case .year: "Yearly"
        }
    }

    var shortSuffix: LocalizedStringKey {
        switch self {
        case .week: "/ wk"
        case .month: "/ mo"
        case .year: "/ yr"
        }
    }

    /// For notification texts.
    var perText: String {
        switch self {
        case .week: String(localized: "per week")
        case .month: String(localized: "per month")
        case .year: String(localized: "per year")
        }
    }
}

enum DayText {
    static func relative(_ days: Int) -> Text {
        switch days {
        case ...0: Text("Today")
        case 1: Text("Tomorrow")
        default: Text("In \(days) days")
        }
    }

    static func long(_ date: Date) -> String {
        date.formatted(.dateTime.weekday(.wide).day().month(.wide))
    }

    static func short(_ date: Date) -> String {
        date.formatted(.dateTime.day().month(.abbreviated))
    }
}

extension UpcomingGroup {
    var title: LocalizedStringKey {
        switch self {
        case .nextWeek: "Next 7 Days"
        case .nextMonth: "Next 30 Days"
        case .later: "Later"
        }
    }
}

/// Day and month of the next payment, on the subscription's colour.
struct DateTile: View {
    let date: Date
    let colorIndex: Int
    @ScaledMetric(relativeTo: .title3) private var size: CGFloat = 54

    var body: some View {
        VStack(spacing: 0) {
            Text(date.formatted(.dateTime.day()))
                .font(.money(.title3, weight: .bold))
            Text(date.formatted(.dateTime.month(.abbreviated)).uppercased())
                .font(.caption2.weight(.bold))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .foregroundStyle(.white)
        .frame(width: size, height: size)
        .background(Palette.color(colorIndex), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .accessibilityHidden(true)
    }
}

struct TrialBadge: View {
    let end: Date

    var body: some View {
        Label {
            Text("Trial ends \(DayText.short(end))")
        } icon: {
            Image(systemName: "hourglass")
        }
        .font(.caption.weight(.semibold))
        .foregroundStyle(Color.trialAmber)
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .background(Color.trialAmber.opacity(0.14), in: Capsule())
    }
}

/// A dashed line like the tear-off edge of a receipt.
struct PerforatedLine: View {
    var color: Color = .receiptSoft

    var body: some View {
        GeometryReader { proxy in
            Path { path in
                path.move(to: CGPoint(x: 0, y: 0.5))
                path.addLine(to: CGPoint(x: proxy.size.width, y: 0.5))
            }
            .stroke(color.opacity(0.6), style: StrokeStyle(lineWidth: 1, dash: [5, 5]))
        }
        .frame(height: 1)
        .accessibilityHidden(true)
    }
}

/// A rounded white block for the detail screen.
struct InfoCard<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            content
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.card, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }
}

enum CurrencyCatalog {
    static let common = [
        "AED", "AUD", "BGN", "BRL", "CAD", "CHF", "CNY", "CZK", "DKK", "EUR", "GBP", "GEL", "HKD", "HUF",
        "ILS", "INR", "JPY", "KRW", "KZT", "MXN", "NOK", "NZD", "PLN", "RON", "RUB", "SEK", "SGD", "TRY",
        "UAH", "USD", "ZAR",
    ]

    static var defaultCode: String {
        Locale.current.currency?.identifier ?? "USD"
    }

    /// Your own currency first, then the rest by name.
    static func codes(including current: String) -> [String] {
        var codes = Set(common)
        codes.insert(current)
        codes.insert(defaultCode)
        let rest = codes.subtracting([defaultCode]).sorted { name($0) < name($1) }
        return [defaultCode] + rest
    }

    static func name(_ code: String) -> String {
        let name = Locale.current.localizedString(forCurrencyCode: code) ?? code
        return "\(name.prefix(1).uppercased())\(name.dropFirst()) (\(code))"
    }
}
