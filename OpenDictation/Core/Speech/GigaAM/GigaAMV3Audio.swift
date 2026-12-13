import AVFoundation
import Foundation

/// Reads at most one model window into memory. The app records 16 kHz mono AAC already.
final class GigaAMV3Audio {
    private let file: AVAudioFile
    private let converter: AVAudioConverter?
    private let output: AVAudioPCMBuffer
    private var inputError: (any Error)?
    private var reachedEnd = false

    init(_ url: URL) throws {
        let file = try AVAudioFile(forReading: url, commonFormat: .pcmFormatFloat32, interleaved: false)
        let sampleRate = Double(GigaAMV3Mel.sampleRate)
        guard let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1),
              let output = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(GigaAMV3Mel.samplesPerChunk))
        else { throw LocalSpeechError.failed("Could not allocate the audio buffer for GigaAM.") }
        self.file = file
        self.output = output
        if file.processingFormat == format {
            converter = nil
        } else {
            guard let converter = AVAudioConverter(from: file.processingFormat, to: format) else {
                throw LocalSpeechError.failed("GigaAM could not read this audio format.")
            }
            self.converter = converter
        }
    }

    func next() throws -> [Float] {
        guard !reachedEnd else { return [] }
        output.frameLength = 0
        if let converter {
            var conversionError: NSError?
            let status = converter.convert(to: output, error: &conversionError) { [self] requested, status in
                readInput(requested, status: status)
            }
            if let inputError { throw inputError }
            if let conversionError { throw conversionError }
            reachedEnd = status == .endOfStream
        } else {
            try file.read(into: output)
            reachedEnd = file.framePosition >= file.length
        }
        guard let samples = output.floatChannelData?[0] else { return [] }
        return Array(UnsafeBufferPointer(start: samples, count: Int(output.frameLength)))
    }

    private func readInput(
        _ requested: AVAudioPacketCount, status: UnsafeMutablePointer<AVAudioConverterInputStatus>
    ) -> AVAudioPCMBuffer? {
        do {
            guard file.framePosition < file.length,
                  let buffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: requested)
            else {
                status.pointee = .endOfStream
                return nil
            }
            try file.read(into: buffer)
            guard buffer.frameLength > 0 else {
                status.pointee = .endOfStream
                return nil
            }
            status.pointee = .haveData
            return buffer
        } catch {
            inputError = error
            status.pointee = .endOfStream
            return nil
        }
    }
}
