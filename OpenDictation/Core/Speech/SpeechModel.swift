import Foundation

/// Dictation models and the legacy provider IDs used in saved statistics.
enum SpeechModel: String, CaseIterable, Identifiable, Sendable {
    case openAI
    case elevenLabs
    case gigaAMV3
    case parakeetV3
    case whisperLargeTurbo

    static let dictationModels: [Self] = [.gigaAMV3, .parakeetV3, .whisperLargeTurbo]

    static func selection(saved: String?, languageCode: String?) -> Self {
        if let saved, let model = Self(rawValue: saved), model.isOnDevice { return model }
        return languageCode == "en" ? .parakeetV3 : .gigaAMV3
    }

    var languageCode: String {
        switch self {
        case .gigaAMV3: "ru"
        case .parakeetV3: "en"
        case .whisperLargeTurbo, .openAI, .elevenLabs: ""
        }
    }

    var id: String { rawValue }

    var name: String {
        switch self {
        case .openAI: "OpenAI"
        case .elevenLabs: "ElevenLabs"
        case .gigaAMV3: "GigaAM v3"
        case .parakeetV3: "Parakeet V3"
        case .whisperLargeTurbo: "Whisper Large Turbo"
        }
    }

    var isOnDevice: Bool {
        switch self {
        case .openAI, .elevenLabs: false
        case .gigaAMV3, .parakeetV3, .whisperLargeTurbo: true
        }
    }

    /// How much there is to download, or nil for a cloud model.
    var sizeLabel: String? {
        switch self {
        case .openAI, .elevenLabs: nil
        case .gigaAMV3: "224 MB"
        case .parakeetV3: "494 MB"
        case .whisperLargeTurbo: "632 MB"
        }
    }

    /// The engine that runs this model on the phone. A cloud model has none. Every engine made
    /// here waits its turn, so preparing a model and dictating never load two at once.
    func makeEngine() -> (any LocalSpeechEngine)? {
        switch self {
        case .openAI, .elevenLabs: nil
        case .gigaAMV3: OneAtATime(GigaAMV3Engine(folder: folder))
        case .parakeetV3: OneAtATime(ParakeetEngine(folder: folder, bundledFolder: ParakeetEngine.bundledAssetFolder))
        case .whisperLargeTurbo: OneAtATime(WhisperEngine(folder: folder))
        }
    }

    private var folder: URL {
        Self.modelsFolder.appendingPathComponent(rawValue)
    }

    private static var modelsFolder: URL {
        URL.applicationSupportDirectory.appendingPathComponent("Models")
    }

    /// Application Support goes into the iCloud backup, and a model is big and can be downloaded
    /// again. Marking the folder that holds them all covers every engine.
    static func keepModelsOutOfBackup() {
        var folder = modelsFolder
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try? folder.setResourceValues(values)
    }
}
