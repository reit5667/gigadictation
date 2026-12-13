import Foundation

/// One note file, such as an Obsidian `Inbox.md`, that every dictation is added to the end of.
/// The user picks the folder once; the app keeps access to it and creates the file when it is missing.
enum NoteInbox {
    static let defaultFileName = "Inbox.md"
    private static let bookmarkKey = "noteInboxFolderBookmark"
    private static let fileNameKey = "noteInboxFileName"
    private static var defaults: UserDefaults { .standard }

    // MARK: - Settings

    static var folderName: String? {
        guard let folder = try? resolveFolder() else { return nil }
        return folder.lastPathComponent
    }

    static var isOn: Bool { defaults.data(forKey: bookmarkKey) != nil }

    static var fileName: String {
        get { clean(fileName: defaults.string(forKey: fileNameKey)) }
        set { defaults.set(clean(fileName: newValue), forKey: fileNameKey) }
    }

    /// Remembers the folder the user picked. The URL must come straight from the document picker.
    static func setFolder(_ url: URL) throws {
        let opened = url.startAccessingSecurityScopedResource()
        defer { if opened { url.stopAccessingSecurityScopedResource() } }
        defaults.set(try url.bookmarkData(), forKey: bookmarkKey)
    }

    static func turnOff() {
        defaults.removeObject(forKey: bookmarkKey)
    }

    // MARK: - Writing

    /// Adds `text` to the end of the note file. Throws when the folder is gone or not writable.
    static func append(_ text: String, at date: Date = Date()) throws {
        let folder = try resolveFolder()
        let opened = folder.startAccessingSecurityScopedResource()
        defer { if opened { folder.stopAccessingSecurityScopedResource() } }
        try append(line: line(for: text, at: date), to: folder.appendingPathComponent(fileName))
    }

    /// `- [2026-12-13 14:05] the text`, always a single line so the thought stays one list item.
    static func line(for text: String, at date: Date, timeZone: TimeZone = .current) -> String {
        let day = dayFormatter(timeZone).string(from: date)
        let single = text.components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
            .joined(separator: " ")
        return "- [\(day)] \(single)"
    }

    static func append(line: String, to file: URL) throws {
        var failure: (any Error)?
        var coordination: NSError?
        NSFileCoordinator().coordinate(writingItemAt: file, options: .forMerging, error: &coordination) { url in
            do {
                let fileManager = FileManager.default
                if !fileManager.fileExists(atPath: url.path) {
                    try Data((line + "\n").utf8).write(to: url, options: .atomic)
                    return
                }
                let handle = try FileHandle(forUpdating: url)
                defer { try? handle.close() }
                let end = try handle.seekToEnd()
                var data = Data()
                // A file that does not end with a line break would glue the entry to its last line.
                if end > 0 {
                    try handle.seek(toOffset: end - 1)
                    if try handle.read(upToCount: 1) != Data("\n".utf8) { data.append(Data("\n".utf8)) }
                }
                data.append(Data((line + "\n").utf8))
                try handle.seekToEnd()
                try handle.write(contentsOf: data)
            } catch {
                failure = error
            }
        }
        if let failure { throw failure }
        if let coordination { throw coordination }
    }

    // MARK: - Private

    private static func resolveFolder() throws -> URL {
        guard let data = defaults.data(forKey: bookmarkKey) else { throw NoteInboxError.noFolder }
        var stale = false
        let url = try URL(resolvingBookmarkData: data, bookmarkDataIsStale: &stale)
        if stale, let fresh = try? url.bookmarkData() { defaults.set(fresh, forKey: bookmarkKey) }
        return url
    }

    private static func dayFormatter(_ timeZone: TimeZone) -> DateFormatter {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = timeZone
        formatter.dateFormat = "yyyy-MM-dd HH:mm"
        return formatter
    }

    /// A file name without folders, ending in `.md`.
    static func clean(fileName: String?) -> String {
        var name = (fileName ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        name = name.replacingOccurrences(of: "/", with: "-").replacingOccurrences(of: ":", with: "-")
        if name.isEmpty || name == "." || name == ".." { return defaultFileName }
        if !name.lowercased().hasSuffix(".md") { name += ".md" }
        return name
    }
}

enum NoteInboxError: LocalizedError {
    case noFolder

    var errorDescription: String? {
        switch self {
        case .noFolder: "The notes folder is not available. Pick it again in Settings."
        }
    }
}
