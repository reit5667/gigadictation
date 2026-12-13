import SwiftUI

/// The "Ways to start" row in Settings: every guide, for people who want another way than the
/// one the main screen walks through.
struct SetupGuideView: View {
    var hasActionButton = DeviceModel.hasActionButton

    var body: some View {
        List {
            Section {
                ForEach(Tutorial.triggers(hasActionButton: hasActionButton)) { tutorial in
                    NavigationLink(value: SettingsRoute.tutorial(tutorial)) {
                        Label {
                            Text(tutorial.title)
                        } icon: {
                            if let glyph = tutorial.glyph { TutorialGlyphView(glyph: glyph) }
                        }
                    }
                }
            } footer: {
                Text("Each one runs the \(Tutorial.shortcutName) shortcut.")
            }

            Section {
                NavigationLink(value: SettingsRoute.tutorial(.makeShortcut)) {
                    Text(Tutorial.makeShortcut.title)
                }
            } footer: {
                Text("Keep your usual keyboard. Hold the Action Button to start, hold it again to stop and copy, then paste in the active field.")
            }

            #if DICTATION_KEYBOARD
            Section("Optional GigaDictation keyboard") {
                Text("Add GigaDictation under Settings → General → Keyboard → Keyboards. After you stop dictating, switch keyboards using the globe and tap Insert dictation.")
            }
            #endif
        }
        .navigationTitle("Ways to start")
        .navigationBarTitleDisplayMode(.inline)
    }
}

#Preview {
    NavigationStack {
        SetupGuideView()
            .navigationDestination(for: SettingsRoute.self) { route in
                if case .tutorial(let tutorial) = route { TutorialView(tutorial: tutorial) }
            }
    }
}
