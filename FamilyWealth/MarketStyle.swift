import SwiftUI

enum MarketPalette {
    static let gain = (red: 0.84, green: 0.16, blue: 0.16)
    static let loss = (red: 0.10, green: 0.52, blue: 0.32)
    static let ink = (red: 0.12, green: 0.11, blue: 0.10)
}

enum MarketDirection: Equatable {
    case gain
    case loss
    case flat

    /// 红涨绿跌. The sign uses the same two-decimal rounding as the displayed text.
    static func direction(of value: Double) -> MarketDirection {
        let rounded = MarketStyle.rounded(value, places: 2)
        if rounded > 0 { return .gain }
        if rounded < 0 { return .loss }
        return .flat
    }

    var color: Color {
        switch self {
        case .gain:
            return Color(red: MarketPalette.gain.red, green: MarketPalette.gain.green, blue: MarketPalette.gain.blue)
        case .loss:
            return Color(red: MarketPalette.loss.red, green: MarketPalette.loss.green, blue: MarketPalette.loss.blue)
        case .flat:
            return .secondary
        }
    }
}

enum MarketStyle {
    static let ink = Color(red: MarketPalette.ink.red, green: MarketPalette.ink.green, blue: MarketPalette.ink.blue)

    static func rounded(_ value: Double, places: Int) -> Double {
        let scale = pow(10, Double(places))
        return (value * scale).rounded() / scale
    }

    static func money(_ value: Double, currencyCode: String, signed: Bool = false) -> String {
        let rounded = rounded(value, places: 2)
        let number = decimal(abs(rounded), minimumFractionDigits: 2, maximumFractionDigits: 2)
        let prefix = currencyCode == "CNY" ? "¥" : "\(currencyCode) "
        if rounded < 0 { return "-" + prefix + number }
        if signed && rounded > 0 { return "+" + prefix + number }
        return prefix + number
    }

    /// `points` is already in percentage points, for example `1.25` means 1.25%.
    static func percentPoints(_ points: Double, signed: Bool) -> String {
        let rounded = rounded(points, places: 2)
        let number = decimal(abs(rounded), minimumFractionDigits: 2, maximumFractionDigits: 2)
        if rounded < 0 { return "-" + number + "%" }
        if signed && rounded > 0 { return "+" + number + "%" }
        return number + "%"
    }

    /// `ratio` is a fraction, for example `0.65` is shown as 65.00%.
    static func percentFromRatio(_ ratio: Double) -> String {
        percentPoints(ratio * 100, signed: false)
    }

    /// `rate` is a decimal rate, for example `0.042` is shown as 4.20%.
    static func percentFromDecimalRate(_ rate: Double) -> String {
        percentPoints(rate * 100, signed: false)
    }

    static func quantity(_ value: Double) -> String {
        decimal(value, minimumFractionDigits: 0, maximumFractionDigits: 4)
    }

    static func count(_ value: Int) -> String {
        decimal(Double(value), minimumFractionDigits: 0, maximumFractionDigits: 0)
    }

    /// Formats an ISO-8601 timestamp in Asia/Shanghai. Unparseable text is returned unchanged.
    static func beijingTimestamp(_ iso: String) -> String {
        let fractional = ISO8601DateFormatter()
        fractional.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let basic = ISO8601DateFormatter()
        basic.formatOptions = [.withInternetDateTime]
        guard let date = fractional.date(from: iso) ?? basic.date(from: iso) else { return iso }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.timeZone = TimeZone(identifier: "Asia/Shanghai")
        formatter.dateFormat = "yyyy-MM-dd HH:mm"
        return formatter.string(from: date)
    }

    private static func decimal(_ value: Double, minimumFractionDigits: Int, maximumFractionDigits: Int) -> String {
        let formatter = NumberFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.numberStyle = .decimal
        formatter.usesGroupingSeparator = true
        formatter.groupingSeparator = ","
        formatter.decimalSeparator = "."
        formatter.minimumFractionDigits = minimumFractionDigits
        formatter.maximumFractionDigits = maximumFractionDigits
        formatter.positivePrefix = ""
        formatter.negativePrefix = "-"
        return formatter.string(from: NSNumber(value: value)) ?? "0"
    }
}

enum ServerLabels {
    static func accountType(_ raw: String) -> String {
        switch raw {
        case "BROKERAGE": return "证券"
        case "BANK": return "银行"
        case "FUND": return "基金"
        case "PROPERTY": return "房产"
        case "OTHER": return "其他"
        default: return raw
        }
    }

    static func liabilityType(_ raw: String) -> String {
        switch raw {
        case "MORTGAGE": return "房贷"
        case "CAR_LOAN": return "车贷"
        case "CONSUMER": return "消费贷"
        case "OTHER": return "其他"
        default: return raw
        }
    }

    static func assetClass(_ raw: String) -> String {
        switch raw {
        case "STOCK": return "股票"
        case "FUND": return "基金"
        case "ETF": return "ETF"
        case "CASH": return "现金"
        case "GOLD": return "黄金"
        case "REAL_ESTATE": return "房产"
        case "HUAWEI_STOCK": return "华为员工持股"
        default: return raw
        }
    }

    static func goalMode(_ raw: String) -> String {
        switch raw {
        case "LUMP_SUM": return "目标金额"
        case "STREAM": return "支出流"
        default: return raw
        }
    }
}
