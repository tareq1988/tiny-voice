// Mac accuracy/speed check using the same Recognizer as the app.
// usage: asrcheck <models dir> <bn|en> <tsv> <wav dir> <count> [threads]
import AVFoundation

func words(_ s: String) -> [String] {
    s.lowercased().unicodeScalars.split { !(CharacterSet.alphanumerics.contains($0) || CharacterSet.nonBaseCharacters.contains($0) || $0 == "'") }.map { String(String.UnicodeScalarView($0)) }
}
func distance(_ a: [String], _ b: [String]) -> Int {
    var row = Array(0...b.count)
    for i in 0..<a.count {
        var prev = row[0]; row[0] = i + 1
        for j in 0..<b.count {
            let cur = row[j + 1]
            row[j + 1] = min(cur + 1, row[j] + 1, prev + (a[i] == b[j] ? 0 : 1)); prev = cur
        }
    }
    return row[b.count]
}
let a = CommandLine.arguments
let lang = Language(rawValue: a[2])!
let r = Recognizer(modelDirectory: URL(fileURLWithPath: a[1]), threads: a.count > 6 ? Int(a[6]) : nil)
var t = Date()
try r.load(lang)
print("load \(Int(Date().timeIntervalSince(t) * 1000)) ms")
var refs: [String: String] = [:]
for line in try String(contentsOfFile: a[3], encoding: .utf8).split(separator: "\n") {
    let c = line.split(separator: "\t", omittingEmptySubsequences: false)
    if c.count > 3 { refs[String(c[1])] = String(c[3]) }
}
let files = FileManager.default.enumerator(at: URL(fileURLWithPath: a[4]), includingPropertiesForKeys: nil)!
    .compactMap { $0 as? URL }.filter { refs[$0.lastPathComponent] != nil }.sorted { $0.path < $1.path }.prefix(Int(a[5])!)
var errors = 0, total = 0, audio = 0.0, work = 0.0, early = 0, finishMax = 0.0
for (n, f) in files.enumerated() { try autoreleasepool {
    let file = try AVAudioFile(forReading: f)
    precondition(file.processingFormat.sampleRate == 16000 && file.processingFormat.channelCount == 1)
    let buf = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(file.length))!
    try file.read(into: buf)
    let pcm = Array(UnsafeBufferPointer(start: buf.floatChannelData![0], count: Int(buf.frameLength)))
    t = Date()
    try r.start(lang)
    var out = ""
    for i in stride(from: 0, to: pcm.count, by: 1600) {
        let s = r.push(Array(pcm[i..<min(i + 1600, pcm.count)])); out += s; if !s.isEmpty { early += 1 }
    }
    let tf = Date()
    out += r.finish()
    finishMax = max(finishMax, Date().timeIntervalSince(tf))
    work += Date().timeIntervalSince(t); audio += Double(pcm.count) / 16000
    let ref = words(refs[f.lastPathComponent]!)
    errors += distance(ref, words(out)); total += ref.count
    if n < 3 { print("REF:", refs[f.lastPathComponent]!); print("HYP:", out) }
} }
var usage = rusage(); getrusage(RUSAGE_SELF, &usage)
print(String(format: "%@ clips=%d WER=%.1f%% audio=%.0fs speed=%.0fx earlyPhrases=%d finishMax=%.0fms peakRAM=%.0fMB", lang.rawValue, files.count, 100 * Double(errors) / Double(max(total, 1)), audio, audio / work, early, finishMax * 1000, Double(usage.ru_maxrss) / 1048576))
