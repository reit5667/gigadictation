import AppIntents

/// The one action behind the user's shortcut and the Live Activity's Done button.
/// The first run starts listening and hands back nothing; the next run stops and hands back the text,
/// which a Shortcut can pass to "Copy to Clipboard".
///
/// `AudioRecordingIntent` lets the microphone start while another app is in front, and
/// `LiveActivityIntent` lets the Live Activity start from there too. iOS needs both.
///
/// The type lives in `Shared` because the Live Activity's button needs it, but it always runs
/// inside the app, never inside the widget extension.
/// Which language this run dictates in. `appSetting` keeps the model chosen in the app.
enum DictationLanguageChoice: String, AppEnum {
    case appSetting, russian, english

    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Language"
    static let caseDisplayRepresentations: [DictationLanguageChoice: DisplayRepresentation] = [
        .appSetting: "App setting",
        .russian: "Russian (GigaAM)",
        .english: "English (Parakeet)",
    ]
}

struct ToggleDictationIntent: AudioRecordingIntent, LiveActivityIntent {
    static let title: LocalizedStringResource = "Toggle GigaDictation"
    static let description = IntentDescription(
        "Starts listening. Run it again to stop and get the text of what you said.")

    /// Runs without opening the app, but may bring the app forward when it has to
    /// (first-time microphone permission, model setup, or iOS refusing the microphone in the background).
    static let supportedModes: IntentModes = [.background, .foreground(.dynamic)]

    /// Decided by the run that stops the recording. Off, the text only goes back to the Shortcut.
    @Parameter(title: "Add to Notes File", description: "Also adds the text to the notes file chosen in the app.", default: false)
    var addToNotes: Bool

    /// Decided by the run that starts the recording. Not set, the model chosen in the app is used.
    @Parameter(title: "Language", description: "Which speech model listens, picked when the recording starts.", default: .appSetting)
    var language: DictationLanguageChoice

    @available(iOS 27.0, *)
    static var allowedExecutionTargets: IntentExecutionTargets { .main }

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<String?> {
        #if APP_TARGET
        let controller = DictationController.shared
        // Only a failed start is worth coming to the front for. A failed stop keeps the recording available for retry.
        let wasStarting = controller.phase == .idle
        do {
            switch try await controller.toggleFromIntent(addToNotes: addToNotes, model: speechModel) {
            case .started: return .result(value: nil)
            case .finished(let text): return .result(value: text)
            }
        } catch {
            guard wasStarting, controller.phase == .idle, Self.foregroundCanHelp(error),
                  systemContext.currentMode.canContinueInForeground
            else { throw error }

            try await continueInForeground(alwaysConfirm: false)
            // The app shows how to finish setup or recover the selected model.
            switch error {
            case is LocalSpeechError, DictationController.DictationError.needsFirstSteps:
                return .result(value: nil)
            default: break
            }
            try await controller.startAfterComingToFront(model: speechModel)
            return .result(value: nil)
        }
        #else
        return .result(value: nil)
        #endif
    }

    #if APP_TARGET
    private var speechModel: SpeechModel? {
        switch language {
        case .appSetting: nil
        case .russian: .gigaAMV3
        case .english: .parakeetV3
        }
    }

    /// Only problems from before the microphone started that having the app in front can sort out.
    private static func foregroundCanHelp(_ error: any Error) -> Bool {
        switch error {
        case DictationController.DictationError.needsMicrophonePermission,
             DictationController.DictationError.needsFirstSteps: true
        case is DictationController.DictationError: false
        case is LocalSpeechError: true
        // Anything else is the audio system refusing to start in the background.
        default: true
        }
    }
    #endif
}
