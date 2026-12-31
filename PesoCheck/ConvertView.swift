import SwiftUI

struct ConvertView: View {
    private enum Direction: String, CaseIterable, Identifiable {
        case toUSD = "COP → USD"
        case toCOP = "USD → COP"
        var id: String { rawValue }
    }

    @EnvironmentObject var store: RateStore
    @State private var direction = Direction.toUSD
    @State private var pesos = ""
    @State private var dollars = ""

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Direction", selection: $direction) {
                        ForEach(Direction.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)
                }
                Section(direction == .toUSD ? "Colombian pesos" : "US dollars") {
                    if direction == .toUSD {
                        PesoField(title: "50.000", text: $pesos)
                    } else {
                        DollarField(title: "20", text: $dollars)
                    }
                }
                Section(direction == .toUSD ? "US dollars" : "Colombian pesos") {
                    if let rate = store.cop {
                        result(rate.value)
                            .font(.system(size: 44, weight: .bold, design: .rounded).monospacedDigit())
                            .minimumScaleFactor(0.4)
                            .lineLimit(1)
                            .textSelection(.enabled)
                    } else if store.isLoading {
                        ProgressView()
                    } else {
                        Text("No rate yet. Connect to the internet and pull down.")
                    }
                }
                if let rate = store.cop {
                    Section {
                        LabeledContent("1 USD", value: Pricing.formatCOP(rate.value))
                        QuoteTime(quote: rate)
                    } footer: {
                        Text("Market rate. ATMs, cards and exchange booths add their own margin.")
                    }
                }
                RefreshProblem()
            }
            .navigationTitle("Convert")
            .refreshable { await store.refresh() }
            .modifier(KeyboardDone())
        }
    }

    private func result(_ copPerUSD: Double) -> Text {
        switch direction {
        case .toUSD:
            let usd = Pricing.usd(fromCOP: Pricing.parsePesos(pesos) ?? 0, copPerUSD: copPerUSD)
            return Text(usd, format: .currency(code: "USD"))
        case .toCOP:
            let cop = Pricing.cop(fromUSD: Double(dollars) ?? 0, copPerUSD: copPerUSD)
            return Text(Pricing.formatCOP(cop))
        }
    }
}
