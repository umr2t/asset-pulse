import Foundation
import SwiftUI

enum AppFormat {
    static func currency(_ value: Double, code: String, signed: Bool = false) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = code
        formatter.minimumFractionDigits = 2
        formatter.maximumFractionDigits = 2
        formatter.usesGroupingSeparator = true
        let formatted = formatter.string(from: NSNumber(value: abs(value))) ?? String(format: "%.2f", abs(value))

        if value < 0 { return "-\(formatted)" }
        if signed && value > 0 { return "+\(formatted)" }
        return formatted
    }

    static func compactCurrency(_ value: Double, code: String) -> String {
        let symbol: String = switch code {
        case "USD": "$"
        case "EUR": "€"
        case "GBP": "£"
        case "JPY", "CNY": "¥"
        case "HKD": "HK$"
        default: ""
        }
        let absolute = abs(value)
        let sign = value < 0 ? "-" : ""
        if absolute >= 10_000 {
            return "\(sign)\(symbol)\(String(format: "%.1f", absolute / 10_000))万"
        }
        if absolute >= 1_000 {
            return "\(sign)\(symbol)\(String(format: "%.1f", absolute / 1_000))千"
        }
        return "\(sign)\(symbol)\(String(format: "%.0f", absolute))"
    }

    static func rateCurrency(_ value: Double, code: String, signed: Bool = false) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = code
        formatter.minimumFractionDigits = 6
        formatter.maximumFractionDigits = 6
        formatter.usesGroupingSeparator = true
        let formatted = formatter.string(from: NSNumber(value: abs(value))) ?? String(format: "%.6f", abs(value))

        if value < 0 { return "-\(formatted)" }
        if signed && value > 0 { return "+\(formatted)" }
        return formatted
    }

    static func liveCurrency(_ value: Double, code: String) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = code
        formatter.minimumFractionDigits = 4
        formatter.maximumFractionDigits = 4
        formatter.usesGroupingSeparator = true
        let formatted = formatter.string(from: NSNumber(value: abs(value))) ?? String(format: "%.4f", abs(value))
        return value < 0 ? "-\(formatted)" : formatted
    }

    static let shortDate: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "MM月dd日"
        return formatter
    }()

    static let fullDate: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "yyyy年MM月dd日 HH:mm"
        return formatter
    }()
}

extension Color {
    static let assetGreen = Color(red: 0.10, green: 0.61, blue: 0.42)
    static let expenseCoral = Color(red: 0.90, green: 0.31, blue: 0.30)
    static let signalBlue = Color(red: 0.16, green: 0.43, blue: 0.78)
    static let accentGold = Color(red: 0.86, green: 0.60, blue: 0.12)
}

struct PanelStyle: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(18)
            .background(Color(nsColor: .controlBackgroundColor))
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .stroke(Color.primary.opacity(0.08), lineWidth: 1)
            }
    }
}

extension View {
    func panelStyle() -> some View {
        modifier(PanelStyle())
    }
}
