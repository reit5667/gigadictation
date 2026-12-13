import Foundation

/// A single, atomic transcript in the app group. The keyboard only reads the shared file.
struct LatestDictation {
    private let url: URL

    static var shared: Self? {
        guard let bundleID = Bundle.main.bundleIdentifier else { return nil }
        let suffix = ".keyboard"
        let applicationID = bundleID.hasSuffix(suffix) ? String(bundleID.dropLast(suffix.count)) : bundleID
        let groupID = "group.\(applicationID)"
        guard let container = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: groupID) else {
            return nil
        }
        return Self(container: container)
    }

    init(container: URL) {
        url = container.appending(path: "latest-dictation.txt", directoryHint: .notDirectory)
    }

    func read() -> String? {
        guard let text = try? String(contentsOf: url, encoding: .utf8), !text.isEmpty else { return nil }
        return text
    }

    func publish(_ text: String) throws {
        try Data(text.utf8).write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        var file = url
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try file.setResourceValues(values)
    }

    func clear() throws {
        do {
            try FileManager.default.removeItem(at: url)
        } catch let error as CocoaError where error.code == .fileNoSuchFile {
            return
        }
    }
}
