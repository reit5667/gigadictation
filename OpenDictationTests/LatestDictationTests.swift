#if DICTATION_KEYBOARD
import Foundation
import Testing
@testable import OpenDictation

struct LatestDictationTests {
    @Test func aReaderSeesOnlyTheLatestTextAndClearingRemovesIt() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let app = LatestDictation(container: folder)
        let keyboard = LatestDictation(container: folder)

        #expect(keyboard.read() == nil)
        try app.publish("Meeting at three.")
        #expect(keyboard.read() == "Meeting at three.")
        try app.publish("Встречаемся в 3:00.")
        #expect(keyboard.read() == "Встречаемся в 3:00.")
        try app.clear()
        #expect(keyboard.read() == nil)
    }
}
#endif
