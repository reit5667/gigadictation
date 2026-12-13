import CoreML
import Testing
@testable import OpenDictation

struct GigaAMV3MelTests {
    @Test func matchesTheOfficialUncenteredFeatures() throws {
        let signal: [Float] = (0..<641).map { $0.isMultiple(of: 5) ? 0.6 : 0 }
        let (input, encodedFrames) = try GigaAMV3Mel().features(for: signal)
        #expect(input.shape.map(\.intValue) == [1, 64, 3000])
        #expect(encodedFrames == 1)

        // Log power from the v3 E2E PyTorch front end with the checkpoint's coefficients.
        let expected: [(band: Int, frame: Int, value: Float)] = [
            (1, 0, 4.270829), (8, 1, -11.680064), (24, 1, -12.355402),
            (31, 2, -10.605973), (44, 0, 5.128451), (63, 2, -8.701679),
        ]
        input.withUnsafeBufferPointer(ofType: Float.self) { values in
            let strides = input.strides.map(\.intValue)
            for point in expected {
                let actual = values[point.band * strides[1] + point.frame * strides[2]]
                #expect(abs(actual - point.value) < 0.005)
            }
            #expect(values[3 * strides[2]] == 0)
        }
    }
}
