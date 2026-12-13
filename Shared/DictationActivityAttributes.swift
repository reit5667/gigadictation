import ActivityKit
import Foundation

/// What the Live Activity (Dynamic Island + Lock Screen) shows while dictating.
struct DictationActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable, Sendable {
        enum Phase: String, Codable, Hashable, Sendable {
            case recording
            case transcribing
            case copied
            case failed
        }

        var phase: Phase
        var startedAt: Date
        /// A short preview of the text, or the error message.
        var detail: String?
        /// After a dictation that was meant for the notes file: true when it was added, false when not.
        var savedToNotes: Bool?
        /// While recording: the sentence that says which language to speak, such as "Speak English".
        var prompt: String?
        /// While recording: a short mark of that language for the small island, such as "EN".
        var languageMark: String?
    }
}
