import CryptoKit
import Foundation

struct GigaAMV3Assets {
    static let bundledFolder = Bundle.main.resourceURL?.appending(path: "GigaAMV3", directoryHint: .isDirectory)
    static let manifest = Bundle.main.url(forResource: "GigaAMV3Manifest", withExtension: "json")
        .flatMap { try? Data(contentsOf: $0) }
        .flatMap { try? JSONDecoder().decode(Self.self, from: $0) }

    struct File: Decodable, Sendable {
        let path: String
        let size: Int
        let sha256: String

        func hasExpectedSize(at url: URL) -> Bool {
            guard let values = try? url.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey]) else { return false }
            return values.isRegularFile == true && values.fileSize == size
        }

        func matches(at url: URL) throws -> Bool {
            guard hasExpectedSize(at: url) else { return false }
            let handle = try FileHandle(forReadingFrom: url)
            defer { try? handle.close() }
            var hash = SHA256()
            while let data = try handle.read(upToCount: 1_048_576), !data.isEmpty {
                try Task.checkCancellation()
                hash.update(data: data)
            }
            return hash.finalize().map { String(format: "%02x", $0) }.joined() == sha256
        }
    }

    let baseURL: URL
    let files: [File]

    func isComplete(at folder: URL) -> Bool {
        files.allSatisfy { $0.hasExpectedSize(at: folder.appending(path: $0.path)) }
    }

    /// The installed directory is published by the engine only after every file has matched its
    /// pinned digest and Core ML has successfully opened the complete staged copy.
    func download(to stage: URL, progress: @escaping @Sendable (Double) -> Void) async throws {
        let manager = FileManager.default
        let bytes = Double(files.reduce(0) { $0 + $1.size })
        var received = 0.0
        for file in files {
            try Task.checkCancellation()
            let destination = stage.appending(path: file.path)
            if try !file.matches(at: destination) {
                try manager.createDirectory(at: destination.deletingLastPathComponent(), withIntermediateDirectories: true)
                let url = baseURL.appending(path: file.path)
                let offset = received
                let delegate = DownloadProgress { fraction in
                    progress(0.95 * (offset + Double(file.size) * fraction) / bytes)
                }
                let (temporary, response) = try await URLSession.shared.download(from: url, delegate: delegate)
                defer { try? manager.removeItem(at: temporary) }
                guard let http = response as? HTTPURLResponse, http.statusCode == 200,
                      try file.matches(at: temporary) else {
                    throw LocalSpeechError.failed("GigaAM download verification failed for \(file.path). Try downloading again.")
                }
                if manager.fileExists(atPath: destination.path) { try manager.removeItem(at: destination) }
                try manager.moveItem(at: temporary, to: destination)
            }
            received += Double(file.size)
            progress(0.95 * received / bytes)
        }
    }
}

extension GigaAMV3Assets: Decodable, Sendable {}

private final class DownloadProgress: NSObject, URLSessionDownloadDelegate {
    let report: @Sendable (Double) -> Void

    init(_ report: @escaping @Sendable (Double) -> Void) { self.report = report }

    func urlSession(
        _ session: URLSession, downloadTask: URLSessionDownloadTask,
        didWriteData bytesWritten: Int64, totalBytesWritten: Int64, totalBytesExpectedToWrite: Int64
    ) {
        guard totalBytesExpectedToWrite > 0 else { return }
        report(min(1, Double(totalBytesWritten) / Double(totalBytesExpectedToWrite)))
    }

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didFinishDownloadingTo location: URL) {}
}
