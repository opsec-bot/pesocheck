import SwiftUI

struct ConvertView: View {
    @EnvironmentObject var store: RateStore
    @State private var pesos = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("Colombian pesos") {
                    PesoField(title: "50.000", text: $pesos)
                }
                Section("US dollars") {
                    if let rate = store.cop {
                        let usd = Pricing.usd(fromCOP: Pricing.parsePesos(pesos) ?? 0, copPerUSD: rate.value)
                        Text(usd, format: .currency(code: "USD"))
                            .font(.system(size: 44, weight: .bold, design: .rounded).monospacedDigit())
                            .minimumScaleFactor(0.5)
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
            .navigationTitle("COP to USD")
            .refreshable { await store.refresh() }
            .modifier(KeyboardDone())
        }
    }
}
