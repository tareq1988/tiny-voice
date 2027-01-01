import Foundation

struct RecognizerError: LocalizedError {
    let message: String
    var errorDescription: String? { message }
}

/// Swift wrapper around the tinyasr C API. Not thread-safe: use from one serial queue.
///
/// Uses the engine's "file" mode, fed live. Its "session" mode adds a word-by-word
/// preview, but measured 10-20x slower for the same accuracy.
final class Recognizer {
    private struct Word: Decodable { let text: String; let join: Bool? }

    private static let leadingSilence = [Float](repeating: 0, count: 6400)  // 0.4 s

    /// Hints: said every day by people who type Bangla, but the English model often hears nothing.
    private static let greetings = """
        Assalamu alaikum
        Wa alaikum assalam
        Inshallah
        Mashallah
        Alhamdulillah
        Subhanallah
        """

    private let modelDirectory: URL
    private var models: OpaquePointer?
    private var loaded: Language?
    private var recording: OpaquePointer?
    private var booster = LevelBooster()

    private let threads: Int?

    /// `threads` nil: one per performance core, at most 4.
    init(modelDirectory: URL, threads: Int? = nil) {
        self.modelDirectory = modelDirectory
        self.threads = threads
    }

    deinit {
        tinyasr_file_free(recording)
        tinyasr_free(models)
    }

    /// Only one language model is kept in memory at a time.
    func load(_ language: Language) throws {
        guard loaded != language else { return }
        cancel()
        tinyasr_free(models)
        models = nil
        loaded = nil
        var err = [CChar](repeating: 0, count: 512)
        let asr = modelDirectory.appendingPathComponent(language.modelName + ".tzf").path
        let vad = modelDirectory.appendingPathComponent("silero_vad.onnx").path
        guard let m = tinyasr_load_file(asr, vad, &err, err.count) else {
            throw RecognizerError(message: String(cString: err))
        }
        var cores: Int32 = 0
        var size = MemoryLayout<Int32>.size
        sysctlbyname("hw.perflevel0.physicalcpu", &cores, &size, nil, 0)
        tinyasr_set_threads(m, UInt32(threads ?? min(max(Int(cores), 1), 4)))
        models = m
        loaded = language
    }

    func start(_ language: Language) throws {
        try load(language)
        cancel()
        var err = [CChar](repeating: 0, count: 512)
        guard let r = tinyasr_file_new(models, language.rawValue, 0, &err, err.count) else {
            throw RecognizerError(message: String(cString: err))
        }
        recording = r
        if language == .english { tinyasr_file_set_context(r, Self.greetings, nil, nil, 0) }
        booster = LevelBooster()
        // The English model loses a word that begins right at the start, as people do after tapping the mic.
        tinyasr_file_push(recording, Self.leadingSilence, Self.leadingSilence.count)
    }

    /// 16 kHz mono float samples. Returns the phrases that became final, "" if none.
    func push(_ samples: [Float]) -> String {
        guard let recording else { return "" }
        let samples = booster.apply(to: samples)
        tinyasr_file_push(recording, samples, samples.count)
        return drain()
    }

    func finish() -> String {
        guard let recording else { return "" }
        tinyasr_file_finish(recording)
        defer { cancel() }
        return drain()
    }

    func cancel() {
        tinyasr_file_free(recording)
        recording = nil
    }

    private func drain() -> String {
        var text = ""
        while let json = tinyasr_file_next(recording) {
            let words = (try? JSONDecoder().decode([Word].self, from: Data(String(cString: json).utf8))) ?? []
            // Every word carries its own leading space unless it joins the previous one.
            text += words.map { ($0.join == true ? "" : " ") + $0.text }.joined()
        }
        return text
    }
}
