import Combine
import Foundation

struct Quote: Codable {
    let value: Double
    let date: Date
    let source: String
}

@MainActor
final class RateStore: ObservableObject {
    @Published private(set) var cop: Quote?
    @Published private(set) var metals: [String: Quote] = [:]
    @Published private(set) var isLoading = false
    /// Names of prices the last refresh could not update.
    @Published private(set) var failed: [String] = []

    private let defaults = UserDefaults.standard
    private var current: Task<Void, Never>?

    init() {
        cop = load("cop")
        metals = load("metals") ?? [:]
    }

    /// Runs in its own task, so a view update or leaving the app can't cancel it halfway.
    func refresh() async {
        if let current {
            await current.value
            return
        }
        let task = Task { await update() }
        current = task
        await task.value
        current = nil
    }

    private func update() async {
        isLoading = true
        defer { isLoading = false }

        async let live = Self.fetch(CoinbaseResponse.self, "https://api.coinbase.com/v2/exchange-rates?currency=USD")
        async let daily = Self.fetch(DailyFXResponse.self, "https://open.er-api.com/v6/latest/USD")
        async let gold = Self.fetch(MetalResponse.self, "https://api.gold-api.com/price/XAU")
        async let silver = Self.fetch(MetalResponse.self, "https://api.gold-api.com/price/XAG")
        async let platinum = Self.fetch(MetalResponse.self, "https://api.gold-api.com/price/XPT")

        var misses: [String] = []

        if let pick = Pricing.pickCOPRate(live: await live?.cop, daily: await daily?.cop) {
            cop = Quote(value: pick.rate, date: Date(),
                        source: pick.isLive ? "Coinbase, live" : "ExchangeRate-API, daily")
            save(cop, "cop")
        } else {
            misses.append("peso rate")
        }

        for (metal, response) in [(Metal.gold, await gold), (Metal.silver, await silver), (Metal.platinum, await platinum)] {
            if let r = response, r.symbol == metal.rawValue, r.price > 0 {
                metals[metal.rawValue] = Quote(value: r.price, date: r.date ?? Date(), source: "gold-api.com")
            } else {
                misses.append(metal.name.lowercased())
            }
        }
        save(metals, "metals")
        failed = misses
    }

    private nonisolated static func fetch<T: Decodable>(_ type: T.Type, _ address: String) async -> T? {
        guard let url = URL(string: address) else { return nil }
        let request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 12)
        guard let (data, response) = try? await URLSession.shared.data(for: request),
              (response as? HTTPURLResponse)?.statusCode == 200 else { return nil }
        return try? JSONDecoder().decode(type, from: data)
    }

    private func save<T: Encodable>(_ value: T, _ key: String) {
        defaults.set(try? JSONEncoder().encode(value), forKey: key)
    }

    private func load<T: Decodable>(_ key: String) -> T? {
        defaults.data(forKey: key).flatMap { try? JSONDecoder().decode(T.self, from: $0) }
    }
}
