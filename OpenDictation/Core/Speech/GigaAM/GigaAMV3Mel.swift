import Accelerate
import CoreML
import Foundation

/// The v3 E2E front end uses uncentered, periodic-Hann, power log-mel features.
struct GigaAMV3Mel {
    static let sampleRate = 16_000
    static let windowSize = 320
    static let hopSize = 160
    static let bands = 64
    static let modelFrames = 3_000
    static let samplesPerChunk = 30 * sampleRate

    private struct Weight {
        let bin: Int
        let value: Float
    }

    private static let window = (0..<windowSize).map {
        checkpointPrecision(0.5 - 0.5 * cos(2 * .pi * Double($0) / Double(windowSize)))
    }

    /// Unnormalized HTK triangles over the 161 nonnegative FFT bins.
    private static let filters: [[Weight]] = {
        let nyquist = Double(sampleRate) / 2
        let maxMel = 2_595 * log10(1 + nyquist / 700)
        let edges = (0..<(bands + 2)).map { edge in
            700 * (pow(10, (Double(edge) * maxMel / Double(bands + 1)) / 2_595) - 1)
        }
        return (0..<bands).map { band in
            (0...(windowSize / 2)).compactMap { bin in
                let hz = Double(bin * sampleRate) / Double(windowSize)
                let rising = (hz - edges[band]) / (edges[band + 1] - edges[band])
                let falling = (edges[band + 2] - hz) / (edges[band + 2] - edges[band + 1])
                let weight = min(rising, falling)
                return weight > 0 ? Weight(bin: bin, value: checkpointPrecision(weight)) : nil
            }
        }
    }()

    /// The official checkpoint stores its Hann and filterbank coefficients rounded to bfloat16.
    /// Keep multiplication and accumulation in Float32, just as the exported checkpoint does.
    private static func checkpointPrecision(_ value: Double) -> Float {
        let bits = Float(value).bitPattern
        let nearestEven = 0x7FFF + ((bits >> 16) & 1)
        return Float(bitPattern: (bits + nearestEven) & 0xFFFF0000)
    }

    func features(for samples: [Float]) throws -> (input: MLMultiArray, encodedFrames: Int) {
        guard let fft = vDSP_DFT_zop_CreateSetup(nil, vDSP_Length(Self.windowSize), .FORWARD) else {
            throw LocalSpeechError.failed("The GigaAM spectrum transform could not start.")
        }
        defer { vDSP_DFT_DestroySetup(fft) }

        let frames = min(Self.modelFrames, 1 + (max(samples.count, Self.windowSize) - Self.windowSize) / Self.hopSize)
        let input = try MLMultiArray(shape: [1, NSNumber(value: Self.bands), NSNumber(value: Self.modelFrames)], dataType: .float32)
        let window = Self.window
        let filters = Self.filters
        var real = [Float](repeating: 0, count: Self.windowSize)
        let imaginary = real
        var fftReal = real
        var fftImaginary = real
        var power = [Float](repeating: 0, count: Self.windowSize / 2 + 1)

        input.withUnsafeMutableBufferPointer(ofType: Float.self) { values, strides in
            // The published encoder has no length input. Decode only frames backed by audio.
            for index in values.indices { values[index] = 0 }
            for frame in 0..<frames {
                let offset = frame * Self.hopSize
                for index in real.indices {
                    let sample = offset + index < samples.count ? samples[offset + index] : 0
                    real[index] = sample * window[index]
                }
                vDSP_DFT_Execute(fft, real, imaginary, &fftReal, &fftImaginary)
                for bin in power.indices {
                    power[bin] = fftReal[bin] * fftReal[bin] + fftImaginary[bin] * fftImaginary[bin]
                }
                for band in filters.indices {
                    var energy: Float = 0
                    for weight in filters[band] { energy += power[weight.bin] * weight.value }
                    values[band * strides[1] + frame * strides[2]] = log(min(max(energy, 1e-9), 1e9))
                }
            }
        }
        return (input, (frames + 3) / 4)
    }
}
