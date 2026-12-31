import Foundation

// All the math and parsing lives here, with no UI, so Tests/main.swift can check it.

enum Metal: String, CaseIterable, Codable, Identifiable {
    case gold = "XAU"
    case silver = "XAG"
    case platinum = "XPT"

    var id: String { rawValue }
    var name: String {
        switch self {
        case .gold: return "Gold"
        case .silver: return "Silver"
        case .platinum: return "Platinum"
        }
    }

    var purities: [Purity] {
        switch self {
        case .gold:
            return [
                Purity(label: "24K · 999", fineness: 0.999),
                Purity(label: "22K · 916", fineness: 0.916),
                Purity(label: "18K · 750", fineness: 0.750),
                Purity(label: "14K · 585", fineness: 0.585),
                Purity(label: "10K · 417", fineness: 0.417),
            ]
        case .silver:
            return [
                Purity(label: "999", fineness: 0.999),
                Purity(label: "950", fineness: 0.950),
                Purity(label: "925", fineness: 0.925),
                Purity(label: "900", fineness: 0.900),
                Purity(label: "800", fineness: 0.800),
            ]
        case .platinum:
            return [
                Purity(label: "999", fineness: 0.999),
                Purity(label: "950", fineness: 0.950),
                Purity(label: "900", fineness: 0.900),
                Purity(label: "850", fineness: 0.850),
            ]
        }
    }

    /// The usual jewelry stamp for each metal.
    var defaultPurity: Purity {
        switch self {
        case .gold: return purities[2]      // 18K
        case .silver: return purities[2]    // 925 sterling
        case .platinum: return purities[1]  // 950
        }
    }
}

struct Purity: Hashable, Identifiable {
    let label: String
    let fineness: Double
    var id: String { label }
}

enum WeightUnit: String, CaseIterable, Identifiable {
    case gram = "Grams"
    case castellano = "Castellanos"
    case troyOunce = "Troy oz"

    var id: String { rawValue }
    var grams: Double {
        switch self {
        case .gram: return 1
        case .castellano: return 4.6
        case .troyOunce: return Pricing.gramsPerTroyOunce
        }
    }
}

struct Appraisal {
    let metalValueCOP: Double
    let metalValueUSD: Double
    /// Metal value of one gram at this purity.
    let fairPerGramCOP: Double
    /// What the seller charges per gram. Nil until a price is entered.
    let askingPerGramCOP: Double?
    /// 0.20 means the asking price is 20% above the metal value.
    let premium: Double?
}

enum Pricing {
    static let gramsPerTroyOunce = 31.1034768

    static func usd(fromCOP cop: Double, copPerUSD: Double) -> Double {
        copPerUSD > 0 ? cop / copPerUSD : 0
    }

    static func cop(fromUSD usd: Double, copPerUSD: Double) -> Double {
        usd * copPerUSD
    }

    static func appraise(usdPerOunce: Double, copPerUSD: Double, fineness: Double,
                         grams: Double, askingCOP: Double?) -> Appraisal? {
        guard usdPerOunce > 0, copPerUSD > 0, fineness > 0, grams > 0 else { return nil }
        let perGramUSD = usdPerOunce / gramsPerTroyOunce * fineness
        let valueUSD = perGramUSD * grams
        let valueCOP = valueUSD * copPerUSD
        let asking = askingCOP.flatMap { $0 > 0 ? $0 : nil }
        return Appraisal(
            metalValueCOP: valueCOP,
            metalValueUSD: valueUSD,
            fairPerGramCOP: perGramUSD * copPerUSD,
            askingPerGramCOP: asking.map { $0 / grams },
            premium: asking.map { $0 / valueCOP - 1 }
        )
    }

    /// Uses the live rate unless it is more than 5% away from the daily reference,
    /// which would mean the live feed is wrong.
    static func pickCOPRate(live: Double?, daily: Double?) -> (rate: Double, isLive: Bool)? {
        let live = live.flatMap { $0 > 0 ? $0 : nil }
        let daily = daily.flatMap { $0 > 0 ? $0 : nil }
        switch (live, daily) {
        case let (l?, d?): return abs(l / d - 1) <= 0.05 ? (l, true) : (d, false)
        case let (l?, nil): return (l, true)
        case let (nil, d?): return (d, false)
        default: return nil
        }
    }

    /// Pesos are typed as whole numbers, so "1.250.000" and "1,250,000" both mean 1250000.
    static func parsePesos(_ text: String) -> Double? {
        Double(text.filter { ("0"..."9").contains($0) })
    }

    /// Groups pesos the Colombian way: 1250000 becomes "1.250.000".
    static func groupPesos(_ text: String) -> String {
        let digits = text.filter { ("0"..."9").contains($0) }.drop { $0 == "0" }.prefix(12)
        var out = ""
        for (i, c) in digits.enumerated() {
            if i > 0, (digits.count - i) % 3 == 0 { out.append(".") }
            out.append(c)
        }
        return out
    }

    /// Keeps a typed dollar amount to digits, one decimal dot and two cents digits.
    static func cleanDollars(_ text: String) -> String {
        var out = ""
        var cents: Int?
        for c in text {
            if c == "." || c == "," {
                guard cents == nil else { continue }
                cents = 0
                out.append(out.isEmpty ? "0." : ".")
            } else if ("0"..."9").contains(c) {
                if let n = cents {
                    guard n < 2 else { continue }
                    cents = n + 1
                } else if out.count >= 9 {
                    continue
                }
                out.append(c)
            }
        }
        return out
    }

    /// Weights accept a comma or a dot as the decimal mark.
    static func parseWeight(_ text: String) -> Double? {
        Double(text.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: "."))
    }

    static func formatCOP(_ value: Double) -> String {
        let grouped = groupPesos(String(format: "%.0f", abs(value)))
        return (value < 0 ? "-" : "") + "$" + (grouped.isEmpty ? "0" : grouped) + " COP"
    }
}

// MARK: - API responses

struct CoinbaseResponse: Decodable {
    struct Body: Decodable { let rates: [String: String] }
    let data: Body
    var cop: Double? { data.rates["COP"].flatMap(Double.init) }
}

struct DailyFXResponse: Decodable {
    let rates: [String: Double]
    var cop: Double? { rates["COP"] }
}

struct MetalResponse: Decodable {
    let price: Double
    let symbol: String
    let updatedAt: String
    var date: Date? { ISO8601DateFormatter().date(from: updatedAt) }
}
