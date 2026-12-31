import SwiftUI

@main
struct PesoCheckApp: App {
    @StateObject private var store = RateStore()
    @Environment(\.scenePhase) private var phase

    var body: some Scene {
        WindowGroup {
            TabView {
                ConvertView().tabItem { Label("Pesos", systemImage: "dollarsign.arrow.circlepath") }
                MetalView().tabItem { Label("Metals", systemImage: "scalemass") }
            }
            .environmentObject(store)
            // Refresh on open, then every minute while the app is on screen.
            .task(id: phase) {
                guard phase == .active else { return }
                while !Task.isCancelled {
                    await store.refresh()
                    try? await Task.sleep(nanoseconds: 60_000_000_000)
                }
            }
        }
    }
}

/// Large peso field that adds the thousands dots while you type.
struct PesoField: View {
    let title: String
    @Binding var text: String

    var body: some View {
        HStack {
            Text("$").foregroundStyle(.secondary)
            TextField(title, text: $text)
                .keyboardType(.numberPad)
                .onChange(of: text) { _, new in
                    let grouped = Pricing.groupPesos(new)
                    if grouped != new { text = grouped }
                }
            Text("COP").foregroundStyle(.secondary)
        }
        .font(.title2.monospacedDigit())
    }
}

struct DollarField: View {
    let title: String
    @Binding var text: String

    var body: some View {
        HStack {
            Text("$").foregroundStyle(.secondary)
            TextField(title, text: $text)
                .keyboardType(.decimalPad)
                .onChange(of: text) { _, new in
                    let clean = Pricing.cleanDollars(new)
                    if clean != new { text = clean }
                }
            Text("USD").foregroundStyle(.secondary)
        }
        .font(.title2.monospacedDigit())
    }
}

struct RefreshProblem: View {
    @EnvironmentObject var store: RateStore

    var body: some View {
        if !store.failed.isEmpty {
            Section {
                Label("Couldn't update: \(store.failed.joined(separator: ", ")). Any price shown is the last saved one, so check its time.",
                      systemImage: "wifi.exclamationmark")
                    .foregroundStyle(.orange)
            }
        }
    }
}

struct QuoteTime: View {
    let quote: Quote

    var body: some View {
        Text("\(quote.source) · \(quote.date.formatted(date: .abbreviated, time: .shortened))")
            .font(.footnote)
            .foregroundStyle(.secondary)
    }
}

struct KeyboardDone: ViewModifier {
    func body(content: Content) -> some View {
        content
            .scrollDismissesKeyboard(.interactively)
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Done") {
                        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
                    }
                }
            }
    }
}
