import Foundation
import os

struct GigaAMV3Engine: LocalSpeechEngine {
    let folder: URL

    init(folder: URL) { self.folder = folder }

    private var installed: URL { folder.appending(path: "installed", directoryHint: .isDirectory) }
    private var stage: URL { folder.appending(path: "staging", directoryHint: .isDirectory) }
    private static let log = Logger(subsystem: "com.vsharavin.gigadictation", category: "gigaam")

    var isDownloaded: Bool { modelFolder != nil }

    var isBundled: Bool {
        guard let bundled = GigaAMV3Assets.bundledFolder else { return false }
        return GigaAMV3Assets.manifest?.isComplete(at: bundled) == true
    }

    private var modelFolder: URL? {
        guard let manifest = GigaAMV3Assets.manifest else { return nil }
        if manifest.isComplete(at: installed) { return installed }
        return isBundled ? GigaAMV3Assets.bundledFolder : nil
    }

    func download(progress: @escaping @Sendable (Double) -> Void) async throws {
        guard let manifest = GigaAMV3Assets.manifest else {
            throw LocalSpeechError.failed("The GigaAM model manifest is missing from this build.")
        }
        try await manifest.download(to: stage, progress: progress)
        try await ModelTurns.shared.run {
            try Task.checkCancellation()
            _ = try GigaAMV3Models(folder: stage)
            try Task.checkCancellation()
            let manager = FileManager.default
            if manager.fileExists(atPath: installed.path) { try manager.removeItem(at: installed) }
            try manager.moveItem(at: stage, to: installed)
        }
        progress(1)
    }

    func delete() throws {
        if FileManager.default.fileExists(atPath: folder.path) {
            try FileManager.default.removeItem(at: folder)
        }
    }

    func prepare() async throws {
        guard let modelFolder else { throw LocalSpeechError.notDownloaded }
        _ = try GigaAMV3Models(folder: modelFolder)
    }

    func transcribe(fileURL: URL, languageCode: String) async throws -> String {
        guard let modelFolder else { throw LocalSpeechError.notDownloaded }
        let input = try GigaAMV3Audio(fileURL)
        var featuresTime: Duration = .zero
        var encoderTime: Duration = .zero
        var decodingTime: Duration = .zero
        var loadTime: Duration = .zero
        var models: GigaAMV3Models?
        var parts: [String] = []
        let mel = GigaAMV3Mel()
        while true {
            try Task.checkCancellation()
            let samples = try input.next()
            guard !samples.isEmpty else { break }
            if !samples.contains(where: { abs($0) >= 0.00001 }) { continue }
            if models == nil {
                let start = ContinuousClock.now
                models = try GigaAMV3Models(folder: modelFolder)
                loadTime = ContinuousClock.now - start
            }
            guard let models else { break }
            let start = ContinuousClock.now
            let features = try mel.features(for: samples)
            let encodedAt = ContinuousClock.now
            let encoded = try models.encode(features.input)
            let decodingAt = ContinuousClock.now
            let part = try models.decode(encoded, frames: features.encodedFrames)
            featuresTime += encodedAt - start
            encoderTime += decodingAt - encodedAt
            decodingTime += ContinuousClock.now - decodingAt
            if !part.isEmpty { parts.append(part) }
        }
        Self.log.notice("GigaAM load \(loadTime.description, privacy: .public) mel \(featuresTime.description, privacy: .public) encoder \(encoderTime.description, privacy: .public) decoder \(decodingTime.description, privacy: .public)")
        guard !parts.isEmpty else { throw LocalSpeechError.noSpeech }
        return parts.joined(separator: " ")
    }
}
