import Foundation

/// Raises quiet speech towards a normal level: the speech detector skips words
/// that are too soft. Never lowers the sound, and leaves normal speech alone.
struct LevelBooster {
    private static let normal: Float = 0.05  // RMS of speech close to the microphone
    private static let maxGain: Float = 8
    private static let block = 1600  // 0.1 s

    private var level: Float = 0
    private var gain: Float?

    mutating func apply(to samples: [Float]) -> [Float] {
        var out = samples
        for start in stride(from: 0, to: out.count, by: Self.block) {
            let range = start..<min(start + Self.block, out.count)
            let rms = sqrt(out[range].reduce(0) { $0 + $1 * $1 } / Float(range.count))
            // Rises at once and falls over seconds, so pauses are not turned up between words.
            level = max(rms, level * pow(0.97, Float(range.count) / Float(Self.block)))
            let target = min(max(Self.normal / max(level, 1e-6), 1), Self.maxGain)
            let from = gain ?? target
            for (n, i) in range.enumerated() {
                out[i] = max(-1, min(1, out[i] * (from + (target - from) * Float(n) / Float(range.count))))
            }
            gain = target
        }
        return out
    }
}
