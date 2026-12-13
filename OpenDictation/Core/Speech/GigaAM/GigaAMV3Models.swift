import CoreML
import Foundation

struct GigaAMV3Models {
    private static let blank = 1_024
    private static let encoderWidth = 768
    private static let predictorWidth = 320
    private let encoder: MLModel
    private let predictor: MLModel
    private let joint: MLModel
    private let vocabulary: [Int: String]

    init(folder: URL) throws {
        let configuration = MLModelConfiguration()
        #if targetEnvironment(simulator)
        configuration.computeUnits = .cpuOnly
        #else
        // iOS can execute CPU and Neural Engine work while another app is on screen.
        configuration.computeUnits = .cpuAndNeuralEngine
        #endif
        let text = try String(contentsOf: folder.appending(path: "vocab.txt"), encoding: .utf8)
        var vocabulary: [Int: String] = [:]
        for line in text.split(whereSeparator: \.isNewline) {
            let fields = line.split(separator: " ", maxSplits: 1)
            guard fields.count == 2, let id = Int(fields[1]), vocabulary[id] == nil else {
                throw LocalSpeechError.failed("The GigaAM vocabulary is invalid.")
            }
            vocabulary[id] = String(fields[0])
        }
        guard vocabulary.count == Self.blank + 1, vocabulary[Self.blank] == "<blk>",
              (0..<Self.blank).allSatisfy({ vocabulary[$0] != nil }) else {
            throw LocalSpeechError.failed("The GigaAM vocabulary is incomplete.")
        }
        self.vocabulary = vocabulary
        encoder = try MLModel(contentsOf: folder.appending(path: "Encoder.mlmodelc"), configuration: configuration)
        predictor = try MLModel(contentsOf: folder.appending(path: "Predictor.mlmodelc"), configuration: configuration)
        joint = try MLModel(contentsOf: folder.appending(path: "JointDecision.mlmodelc"), configuration: configuration)
    }

    func encode(_ input: MLMultiArray) throws -> MLMultiArray {
        let features = try MLDictionaryFeatureProvider(dictionary: ["audio_signal": input])
        return try Self.output("encoded", from: encoder.prediction(from: features))
    }

    func decode(_ encoded: MLMultiArray, frames: Int) throws -> String {
        let encoderFrame = try MLMultiArray(shape: [1, NSNumber(value: Self.encoderWidth), 1], dataType: .float32)
        let label = try MLMultiArray(shape: [1, 1], dataType: .int32)
        let stateShape: [NSNumber] = [1, 1, NSNumber(value: Self.predictorWidth)]
        let hidden = try MLMultiArray(shape: stateShape, dataType: .float32)
        let cell = try MLMultiArray(shape: stateShape, dataType: .float32)
        let decoderFrame = try MLMultiArray(shape: [1, NSNumber(value: Self.predictorWidth), 1], dataType: .float32)
        for state in [hidden, cell] {
            state.withUnsafeMutableBufferPointer(ofType: Float.self) { result, _ in
                for index in result.indices { result[index] = 0 }
            }
        }
        let prediction = try MLDictionaryFeatureProvider(dictionary: ["x": label, "hi": hidden, "ci": cell])
        let decision = try MLDictionaryFeatureProvider(dictionary: ["enc": encoderFrame, "dec": decoderFrame])

        // The blank embedding is the zero input used by the Python decoder. Cache the prediction
        // through blank frames, since neither the previous token nor the recurrent state changes.
        var next = try predict(Self.blank, label: label, input: prediction, decoderFrame: decoderFrame)
        var pieces: [String] = []
        for frame in 0..<min(frames, encoded.shape[2].intValue) {
            try Task.checkCancellation()
            Self.copy(encoded, channelAxis: 1, offset: frame, to: encoderFrame, channels: Self.encoderWidth)
            for _ in 0..<10 {
                let result = try joint.prediction(from: decision)
                let id = try Self.output("token_id", from: result)[0].intValue
                if id == Self.blank { break }
                guard let piece = vocabulary[id] else {
                    throw LocalSpeechError.failed("GigaAM returned an invalid token.")
                }
                pieces.append(id == 0 ? " ⁇ " : piece)
                Self.copy(next.hidden, channelAxis: 2, to: hidden, targetAxis: 2, channels: Self.predictorWidth)
                Self.copy(next.cell, channelAxis: 2, to: cell, targetAxis: 2, channels: Self.predictorWidth)
                next = try predict(id, label: label, input: prediction, decoderFrame: decoderFrame)
            }
        }
        return pieces.joined().replacingOccurrences(of: "▁", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func predict(
        _ id: Int, label: MLMultiArray, input: MLDictionaryFeatureProvider, decoderFrame: MLMultiArray
    ) throws -> (hidden: MLMultiArray, cell: MLMultiArray) {
        label[0] = NSNumber(value: id)
        let result = try predictor.prediction(from: input)
        Self.copy(try Self.output("dec", from: result), channelAxis: 2, to: decoderFrame, channels: Self.predictorWidth)
        return (try Self.output("ho", from: result), try Self.output("co", from: result))
    }

    private static func output(_ name: String, from result: any MLFeatureProvider) throws -> MLMultiArray {
        guard let output = result.featureValue(for: name)?.multiArrayValue else {
            throw LocalSpeechError.failed("GigaAM returned an incomplete prediction.")
        }
        return output
    }

    /// The published models emit Float16, and the next model takes Float32. Respect Core ML's
    /// padded strides, which differ from the logical shape on Neural Engine.
    private static func copy(
        _ source: MLMultiArray, channelAxis: Int, offset: Int = 0,
        to target: MLMultiArray, targetAxis: Int = 1, channels: Int
    ) {
        let strides = source.strides.map(\.intValue)
        let base = offset * strides[2]
        source.withUnsafeBufferPointer(ofType: Float16.self) { values in
            target.withUnsafeMutableBufferPointer(ofType: Float.self) { result, targetStrides in
                for channel in 0..<channels {
                    result[channel * targetStrides[targetAxis]] = Float(values[base + channel * strides[channelAxis]])
                }
            }
        }
    }
}
