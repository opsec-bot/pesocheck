import SwiftUI

struct MetalView: View {
    @EnvironmentObject var store: RateStore
    @State private var metal = Metal.gold
    @State private var purity = Metal.gold.defaultPurity
    @State private var unit = WeightUnit.gram
    @State private var weight = ""
    @State private var asking = ""

    private var spot: Quote? { store.metals[metal.rawValue] }

    private func appraisal(grams: Double) -> Appraisal? {
        guard let spot, let cop = store.cop else { return nil }
        return Pricing.appraise(usdPerOunce: spot.value, copPerUSD: cop.value, fineness: purity.fineness,
                                grams: grams, askingCOP: Pricing.parsePesos(asking))
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("What you're buying") {
                    Picker("Metal", selection: $metal) {
                        ForEach(Metal.allCases) { Text($0.name).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .onChange(of: metal) { _, new in purity = new.defaultPurity }

                    Picker("Stamp", selection: $purity) {
                        ForEach(metal.purities) { Text($0.label).tag($0) }
                    }
                    HStack {
                        TextField("Weight", text: $weight)
                            .keyboardType(.decimalPad)
                            .font(.title2.monospacedDigit())
                        Picker("Unit", selection: $unit) {
                            ForEach(WeightUnit.allCases) { Text($0.rawValue).tag($0) }
                        }
                        .labelsHidden()
                    }
                }
                Section("Seller's price") {
                    PesoField(title: "Total price", text: $asking)
                }
                result
                if let spot, let gram = appraisal(grams: 1) {
                    Section("Market price now") {
                        LabeledContent("\(purity.label), 1 gram", value: Pricing.formatCOP(gram.fairPerGramCOP))
                        LabeledContent("Pure, 1 troy oz") { Text(spot.value, format: .currency(code: "USD")) }
                        QuoteTime(quote: spot)
                    }
                }
                RefreshProblem()
            }
            .navigationTitle("Metal check")
            .refreshable { await store.refresh() }
            .modifier(KeyboardDone())
        }
    }

    @ViewBuilder private var result: some View {
        if let typed = Pricing.parseWeight(weight), let a = appraisal(grams: typed * unit.grams) {
            Section {
                VStack(alignment: .leading, spacing: 4) {
                    Text(Pricing.formatCOP(a.metalValueCOP)).font(.title.bold().monospacedDigit())
                    Text(a.metalValueUSD, format: .currency(code: "USD")).foregroundStyle(.secondary)
                }
                if let premium = a.premium, let perGram = a.askingPerGramCOP {
                    LabeledContent("Seller charges per gram", value: Pricing.formatCOP(perGram))
                    LabeledContent("Metal is worth per gram", value: Pricing.formatCOP(a.fairPerGramCOP))
                    verdict(premium)
                }
            } header: {
                Text("Metal value")
            } footer: {
                Text("Assumes the stamp and weight are real. Weigh it yourself and leave out stones. Jewelry also costs extra for the work and the shop's margin.")
            }
        } else if !weight.isEmpty {
            Section {
                Text(spot == nil || store.cop == nil ? "Waiting for prices." : "Enter a weight like 4.5")
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func verdict(_ premium: Double) -> some View {
        let percent = Int((abs(premium) * 100).rounded())
        let text: String
        let color: Color
        let icon: String
        switch premium {
        case ..<(-0.05):
            text = "\(percent)% below metal value. Too cheap: it may be plated, fake or underweight."
            color = .red
            icon = "exclamationmark.triangle.fill"
        case ..<0.25:
            text = premium < 0 ? "About metal value (\(percent)% below)." : "\(percent)% above metal value. Close to the metal price."
            color = .green
            icon = "checkmark.circle.fill"
        case ..<0.75:
            text = "\(percent)% above metal value. Negotiate, or be sure the work is worth it."
            color = .orange
            icon = "exclamationmark.circle.fill"
        default:
            text = "\(percent)% above metal value. You are paying far more than the metal is worth."
            color = .red
            icon = "xmark.octagon.fill"
        }
        return Label(text, systemImage: icon).foregroundStyle(color).font(.headline)
    }
}
