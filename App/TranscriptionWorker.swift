import AVFoundation

/// Runs the recognizer on its own queue.
final class TranscriptionWorker: @unchecked Sendable {
    /// Longest wait for the audio spoken just before stop, if the microphone goes quiet.
    private static let stopTimeout = 0.25

    private let queue = DispatchQueue(label: "recognizer", qos: .userInteractive)
    private let recognizer: Recognizer
    // Only used on `queue`.
    private var onUpdate: ((Result<String, Error>) -> Void)?
    private var pendingStop: (time: TimeInterval, done: (String) -> Void)?

    init(modelDirectory: URL = Bundle.main.resourceURL!) { recognizer = Recognizer(modelDirectory: modelDirectory) }

    func preload(_ language: Language) { queue.async { try? self.recognizer.load(language) } }

    func start(_ language: Language, onUpdate: @escaping (Result<String, Error>) -> Void) {
        queue.async {
            self.pendingStop = nil
            do {
                try self.recognizer.start(language)
                #if DEBUG
                if let samples = Self.testSamples {  // UI tests speak a recorded clip instead of the microphone
                    let text = self.recognizer.push(samples)
                    if !text.isEmpty { onUpdate(.success(text)) }
                    return
                }
                #endif
                self.onUpdate = onUpdate
            } catch { onUpdate(.failure(error)) }
        }
    }

    /// `end`: when the last sample was heard, in seconds of host time.
    func push(_ samples: [Float], end: TimeInterval) {
        queue.async {
            guard let onUpdate = self.onUpdate else { return }
            let text = self.recognizer.push(samples)
            if !text.isEmpty { onUpdate(.success(text)) }
            if let stop = self.pendingStop, end >= stop.time { self.complete() }
        }
    }

    /// Audio arrives in blocks, a little late. Finishes as soon as everything heard
    /// before `time` is in, so the last word is not cut and no time is wasted.
    func finish(at time: TimeInterval, _ done: @escaping (String) -> Void) {
        queue.async { self.pendingStop = (time, done) }
        queue.asyncAfter(deadline: .now() + Self.stopTimeout) {
            if self.pendingStop?.time == time { self.complete() }
        }
    }

    func cancel() {
        queue.async {
            self.onUpdate = nil
            self.pendingStop = nil
            self.recognizer.cancel()
        }
    }

    private func complete() {
        guard let stop = pendingStop else { return }
        pendingStop = nil
        onUpdate = nil
        stop.done(recognizer.finish())
    }

    #if DEBUG
    static let testSamples: [Float]? = {
        guard let path = ProcessInfo.processInfo.environment["TINYVOICE_TEST_WAV"],
              let file = try? AVAudioFile(forReading: URL(fileURLWithPath: path)),
              let buffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(file.length)),
              (try? file.read(into: buffer)) != nil else { return nil }
        return Array(UnsafeBufferPointer(start: buffer.floatChannelData![0], count: Int(buffer.frameLength)))
    }()
    #endif
}
