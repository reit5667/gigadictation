import Foundation
import Testing
@testable import OpenDictation

/// Every dictation goes to the end of one file, as one line, and nothing already there is lost.
struct NoteInboxTests {
    private let utc = TimeZone(identifier: "UTC")!
    private let date = Date(timeIntervalSince1970: 1_800_000_000)

    private func tempFile() -> URL {
        FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString).appendingPathExtension("md")
    }

    @Test func aLineIsOneListItemWithTheTime() {
        let line = NoteInbox.line(for: "Call the bank", at: date, timeZone: utc)
        #expect(line == "- [2027-01-15 08:00] Call the bank")
    }

    @Test func lineBreaksInsideTheTextBecomeSpaces() {
        let line = NoteInbox.line(for: "One.\n\nTwo.  \n", at: date, timeZone: utc)
        #expect(line == "- [2027-01-15 08:00] One. Two.")
    }

    @Test func aMissingFileIsCreated() throws {
        let file = tempFile()
        defer { try? FileManager.default.removeItem(at: file) }
        try NoteInbox.append(line: "- first", to: file)
        #expect(try String(contentsOf: file, encoding: .utf8) == "- first\n")
    }

    @Test func newLinesGoToTheEnd() throws {
        let file = tempFile()
        defer { try? FileManager.default.removeItem(at: file) }
        try "# Inbox\n".write(to: file, atomically: true, encoding: .utf8)
        try NoteInbox.append(line: "- one", to: file)
        try NoteInbox.append(line: "- two", to: file)
        #expect(try String(contentsOf: file, encoding: .utf8) == "# Inbox\n- one\n- two\n")
    }

    @Test func aFileWithoutALastLineBreakKeepsItsLastLine() throws {
        let file = tempFile()
        defer { try? FileManager.default.removeItem(at: file) }
        try "old".write(to: file, atomically: true, encoding: .utf8)
        try NoteInbox.append(line: "- new", to: file)
        #expect(try String(contentsOf: file, encoding: .utf8) == "old\n- new\n")
    }

    @Test func fileNamesStayInTheFolderAndEndInMd() {
        #expect(NoteInbox.clean(fileName: nil) == "Inbox.md")
        #expect(NoteInbox.clean(fileName: "  ") == "Inbox.md")
        #expect(NoteInbox.clean(fileName: "Ideas") == "Ideas.md")
        #expect(NoteInbox.clean(fileName: "../x.md") == "..-x.md")
    }
}
