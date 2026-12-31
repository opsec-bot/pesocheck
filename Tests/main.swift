import Foundation

// Run: swiftc PesoCheck/Pricing.swift Tests/main.swift -o /tmp/t && /tmp/t
var failures = 0
func check(_ ok: Bool, _ name: String) {
    print(ok ? "ok    \(name)" : "FAIL  \(name)")
    if !ok { failures += 1 }
}
func near(_ a: Double?, _ b: Double, _ tolerance: Double = 0.01) -> Bool { a.map { abs($0 - b) <= tolerance } ?? false }

check(near(Pricing.usd(fromCOP: 341_700, copPerUSD: 3417), 100), "COP to USD")
check(near(Pricing.cop(fromUSD: 20.5, copPerUSD: 3400), 69_700), "USD to COP")
check(["20", "20,5", "20.555", "1.2.3", ".5", "abc", "20."].map(Pricing.cleanDollars) == ["20", "20.5", "20.55", "1.23", "0.5", "", "20."], "dollar typing")
check(Double("20.") == 20, "unfinished decimal still converts")
check(Pricing.usd(fromCOP: 1, copPerUSD: 0) == 0, "zero rate is safe")
check(Pricing.parsePesos("1.250.000") == 1_250_000 && Pricing.parsePesos("1,250,000") == 1_250_000, "peso separators")
check(Pricing.parsePesos("") == nil, "empty pesos")
check(["1", "999", "1000", "1250000", "0050000", ""].map(Pricing.groupPesos) == ["1", "999", "1.000", "1.250.000", "50.000", ""], "peso grouping")
check(Pricing.groupPesos("1.2500") == "12.500", "regroup while typing")
check(Pricing.formatCOP(0.4) == "$0 COP" && Pricing.formatCOP(3417.8) == "$3.418 COP", "COP format")
check(Pricing.parseWeight("4,6") == 4.6 && Pricing.parseWeight("4.6") == 4.6 && Pricing.parseWeight("abc") == nil, "weight decimals")

let oz = Pricing.appraise(usdPerOunce: 3000, copPerUSD: 4000, fineness: 0.75, grams: Pricing.gramsPerTroyOunce, askingCOP: 10_800_000)
check(near(oz?.metalValueUSD, 2250) && near(oz?.metalValueCOP, 9_000_000), "1 oz of 18K")
check(near(oz?.premium, 0.20, 1e-9), "20% premium")
check(Pricing.appraise(usdPerOunce: 3000, copPerUSD: 4000, fineness: 0.75, grams: 0, askingCOP: 1) == nil, "zero weight")
check(Pricing.appraise(usdPerOunce: 3000, copPerUSD: 4000, fineness: 0.75, grams: 1, askingCOP: nil)?.premium == nil, "no price, no premium")

check(Metal.allCases.map(\.defaultPurity.fineness) == [0.75, 0.925, 0.95], "default stamps")
let silver = Pricing.appraise(usdPerOunce: Pricing.gramsPerTroyOunce, copPerUSD: 4000, fineness: 0.925, grams: 8.9, askingCOP: nil)
check(near(silver?.metalValueCOP, 32_930), "8.9 g of 925 silver")

check(Pricing.pickCOPRate(live: 3420, daily: 3417)?.isLive == true, "live rate used")
check(Pricing.pickCOPRate(live: 5000, daily: 3417)?.rate == 3417, "bad live rate rejected")
check(Pricing.pickCOPRate(live: nil, daily: 3417)?.rate == 3417 && Pricing.pickCOPRate(live: nil, daily: nil) == nil, "fallbacks")

func decode<T: Decodable>(_ t: T.Type, _ s: String) -> T? { try? JSONDecoder().decode(t, from: Data(s.utf8)) }
check(near(decode(CoinbaseResponse.self, #"{"data":{"currency":"USD","rates":{"COP":"3417.5"}}}"#)?.cop, 3417.5), "Coinbase JSON")
check(near(decode(DailyFXResponse.self, #"{"result":"success","rates":{"USD":1,"COP":3417.823909}}"#)?.cop, 3417.82), "daily FX JSON")
let metal = decode(MetalResponse.self, #"{"currency":"USD","exchangeRate":1.0,"name":"Gold","price":3524.300049,"symbol":"XAU","updatedAt":"2026-12-31T00:46:26Z"}"#)
check(near(metal?.price, 3524.30) && metal?.date != nil, "metal JSON")

if failures > 0 { print("\(failures) failed"); exit(1) }
print("All passed")
