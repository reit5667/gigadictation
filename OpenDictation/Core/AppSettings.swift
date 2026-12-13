import Foundation

/// Local dictation settings. Legacy cloud provider values are mapped to a local model.
enum AppSettings {
    static let defaultMaxMinutes = 10
    private static var defaults: UserDefaults { .standard }

    static var speechModel: SpeechModel {
        get {
            SpeechModel.selection(saved: defaults.string(forKey: "speechModel"),
                                  languageCode: defaults.string(forKey: "languageCode"))
        }
        set { defaults.set(newValue.rawValue, forKey: "speechModel") }
    }

    static var maxMinutes: Int {
        get {
            let value = defaults.integer(forKey: "maxMinutes")
            return value > 0 ? value : defaultMaxMinutes
        }
        set { defaults.set(newValue, forKey: "maxMinutes") }
    }

    static var keepsRecordings: Bool {
        get { defaults.bool(forKey: "keepsRecordings") }
        set { defaults.set(newValue, forKey: "keepsRecordings") }
    }
}
