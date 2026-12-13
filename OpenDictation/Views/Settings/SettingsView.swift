import SwiftUI

/// The short top level of Settings. Everything with more than one control lives on its own screen.
struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss

    private let speechModels = SpeechModelStore.shared

    @State private var path: [SettingsRoute]
    @State private var maxMinutes = AppSettings.maxMinutes

    /// - Parameter provider: a provider whose own screen should be showing straight away.
    init(opening provider: SpeechModel? = nil) {
        _path = State(initialValue: provider.map { [.provider($0)] } ?? [])
    }

    var body: some View {
        NavigationStack(path: $path) {
            List {
                Section {
                    ForEach(SpeechModel.dictationModels) { model in
                        NavigationLink(value: SettingsRoute.provider(model)) {
                            ProviderRow(model: model, store: speechModels)
                        }
                    }
                } header: {
                    Text("Dictation language and model")
                } footer: {
                    Text("Choose a downloaded model for dictation. Both recognition and formatting run on this iPhone.")
                }

                Section {
                    Stepper(value: $maxMinutes, in: 1...30) {
                        SettingsRowLabel(title: "Stop after \(maxMinutes) min", symbol: "timer", tint: .gray)
                    }
                } header: {
                    Text("Dictation")
                } footer: {
                    Text("A recording you forget about stops by itself and is still turned into text.")
                }

                Section {
                    NavigationLink(value: SettingsRoute.setupGuide) {
                        SettingsRowLabel(title: "Ways to start", subtitle: "Every guide", symbol: "button.programmable", tint: .gray)
                    }
                    NavigationLink(value: SettingsRoute.stats) {
                        SettingsRowLabel(title: "Your stats", subtitle: "Only on this iPhone", symbol: "chart.bar.fill", tint: .green)
                    }
                }

                Section {
                    NavigationLink(value: SettingsRoute.advanced) {
                        SettingsRowLabel(title: "Advanced", symbol: "gearshape.fill", tint: .gray)
                    }
                    NavigationLink(value: SettingsRoute.about) {
                        SettingsRowLabel(title: "About", symbol: "info", tint: .gray)
                    }
                } footer: {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Recordings and recent texts are stored on this iPhone.")
                        Text(Self.version)
                    }
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .navigationDestination(for: SettingsRoute.self) { route in
                switch route {
                case .provider(let model): ProviderView(model: model, store: speechModels)
                case .setupGuide: SetupGuideView()
                case .tutorial(let tutorial): TutorialView(tutorial: tutorial)
                case .stats: YourStatsView()
                case .advanced: AdvancedSettingsView()
                case .about: AboutView()
                case .acknowledgements: AcknowledgementsView()
                }
            }
            .onChange(of: maxMinutes) { AppSettings.maxMinutes = maxMinutes }
        }
    }

    private static var version: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? ""
        let build = info?["CFBundleVersion"] as? String ?? ""
        return "GigaDictation \(version) (\(build))"
    }
}

#Preview {
    SettingsView()
}
