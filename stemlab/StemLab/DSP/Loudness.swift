import AVFoundation

/// Misure secondo ITU-R BS.1770 / EBU R128.
struct LoudnessReport: Equatable {
    var integrated: Double      // LUFS
    var shortTermMax: Double    // LUFS (3 s)
    var momentaryMax: Double    // LUFS (400 ms)
    var range: Double           // LU (LRA)
    var samplePeak: Double      // dBFS
    var truePeak: Double        // dBTP
    var duration: Double

    static let silent = LoudnessReport(integrated: -70, shortTermMax: -70, momentaryMax: -70, range: 0,
                                       samplePeak: -120, truePeak: -120, duration: 0)
}

/// Sovracampionamento ×4 per il true peak (FIR polifase a finestra di Kaiser approssimata).
struct TruePeakDetector {
    static let taps = 24
    static let phases = 4
    static let coeffs: [[Double]] = {
        let n = taps * phases
        var h = [[Double]](repeating: [Double](repeating: 0, count: taps), count: phases)
        for i in 0..<n {
            let t = (Double(i) - Double(n - 1) / 2) / Double(phases)
            let sinc = t == 0 ? 1 : sin(.pi * t) / (.pi * t)
            let w = 0.42 - 0.5 * cos(2 * .pi * Double(i) / Double(n - 1)) + 0.08 * cos(4 * .pi * Double(i) / Double(n - 1))
            h[i % phases][i / phases] = sinc * w
        }
        return h
    }()
    private var history = [Double](repeating: 0, count: taps)
    private var pos = 0
    private(set) var peak = 0.0

    mutating func push(_ x: Double) {
        history[pos] = x
        pos = (pos + 1) % Self.taps
        for p in 0..<Self.phases {
            var acc = 0.0
            let c = Self.coeffs[p]
            for k in 0..<Self.taps {
                acc += c[k] * history[(pos + k) % Self.taps]
            }
            let a = abs(acc)
            if a > peak { peak = a }
        }
    }
}

final class LoudnessMeter {
    private let sr: Double
    private var k1 = Biquad(), k2 = Biquad()
    private let subBlock: Int
    private var subCount = 0
    private var subSum = 0.0
    private var subBlocks: [Double] = []   // energia media per 100 ms
    private var samplePeak = 0.0
    private var tpL = TruePeakDetector(), tpR = TruePeakDetector()
    private var frames = 0
    let measureTruePeak: Bool

    init(sampleRate: Double, truePeak: Bool = true) {
        sr = sampleRate
        measureTruePeak = truePeak
        k1 = .highShelf(1_500, gainDB: 4, sr: sampleRate)
        k2 = .highPass(38, q: 0.5, sr: sampleRate)
        subBlock = Int(sampleRate / 10)
    }

    func process(_ l: UnsafePointer<Float>, _ r: UnsafePointer<Float>, count: Int) {
        for i in 0..<count {
            let x = Double(l[i]), y = Double(r[i])
            let ax = max(abs(x), abs(y))
            if ax > samplePeak { samplePeak = ax }
            if measureTruePeak { tpL.push(x); tpR.push(y) }
            let fl = k2.left(k1.left(x)), fr = k2.right(k1.right(y))
            subSum += fl * fl + fr * fr
            subCount += 1
            if subCount == subBlock {
                subBlocks.append(subSum / Double(subBlock))
                subSum = 0
                subCount = 0
            }
        }
        frames += count
    }

    static func lufs(_ energy: Double) -> Double { -0.691 + 10 * log10(max(energy, 1e-12)) }

    func finish() -> LoudnessReport {
        func windows(_ n: Int) -> [Double] {
            guard subBlocks.count >= n else { return subBlocks.isEmpty ? [] : [subBlocks.reduce(0, +) / Double(subBlocks.count)] }
            var out: [Double] = []
            var acc = subBlocks[0..<n].reduce(0, +)
            out.append(acc / Double(n))
            for i in n..<subBlocks.count {
                acc += subBlocks[i] - subBlocks[i - n]
                out.append(acc / Double(n))
            }
            return out
        }
        let momentary = windows(4)
        let shortTerm = windows(30)

        // Integrata con doppio gate (assoluto −70 LUFS, relativo −10 LU).
        let abs1 = momentary.filter { Self.lufs($0) > -70 }
        var integrated = -70.0
        if !abs1.isEmpty {
            let rel = Self.lufs(abs1.reduce(0, +) / Double(abs1.count)) - 10
            let gated = abs1.filter { Self.lufs($0) > rel }
            if !gated.isEmpty { integrated = Self.lufs(gated.reduce(0, +) / Double(gated.count)) }
        }
        // LRA: percentili 10–95 dei valori short-term con gate −20 LU.
        var lra = 0.0
        let st1 = shortTerm.filter { Self.lufs($0) > -70 }
        if st1.count > 2 {
            let rel = Self.lufs(st1.reduce(0, +) / Double(st1.count)) - 20
            let vals = st1.map(Self.lufs).filter { $0 > rel }.sorted()
            if vals.count > 2 {
                lra = vals[Int(Double(vals.count - 1) * 0.95)] - vals[Int(Double(vals.count - 1) * 0.10)]
            }
        }
        let tp = measureTruePeak ? max(tpL.peak, tpR.peak, samplePeak) : samplePeak
        return LoudnessReport(
            integrated: integrated,
            shortTermMax: shortTerm.map(Self.lufs).max() ?? -70,
            momentaryMax: momentary.map(Self.lufs).max() ?? -70,
            range: lra,
            samplePeak: gainToDB(samplePeak),
            truePeak: gainToDB(tp),
            duration: Double(frames) / sr)
    }

    /// Misura un file intero.
    static func measure(_ url: URL, truePeak: Bool = true) throws -> LoudnessReport {
        let file = try AVAudioFile(forReading: url)
        let meter = LoudnessMeter(sampleRate: file.processingFormat.sampleRate, truePeak: truePeak)
        let chunk: AVAudioFrameCount = 1 << 16
        guard let buf = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: chunk) else {
            throw AudioIOError.cannotCreateBuffer
        }
        let ch = Int(file.processingFormat.channelCount)
        while file.framePosition < file.length {
            try Task.checkCancellation()
            try file.read(into: buf, frameCount: chunk)
            if buf.frameLength == 0 { break }
            meter.process(buf.floatChannelData![0], buf.floatChannelData![ch > 1 ? 1 : 0], count: Int(buf.frameLength))
        }
        return meter.finish()
    }
}

/// Stereo in memoria (per mastering e strumenti).
final class StereoAudio: @unchecked Sendable {
    let left: UnsafeMutablePointer<Float>
    let right: UnsafeMutablePointer<Float>
    let count: Int
    let sampleRate: Double

    init(count: Int, sampleRate: Double) {
        self.count = count
        self.sampleRate = sampleRate
        left = .allocate(capacity: max(1, count))
        right = .allocate(capacity: max(1, count))
        left.initialize(repeating: 0, count: max(1, count))
        right.initialize(repeating: 0, count: max(1, count))
    }

    deinit {
        left.deallocate()
        right.deallocate()
    }

    var duration: Double { Double(count) / sampleRate }

    static func load(_ url: URL) throws -> StereoAudio {
        let file = try AVAudioFile(forReading: url)
        let total = Int(file.length)
        let audio = StereoAudio(count: total, sampleRate: file.processingFormat.sampleRate)
        let chunk: AVAudioFrameCount = 1 << 16
        guard let buf = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: chunk) else {
            throw AudioIOError.cannotCreateBuffer
        }
        let ch = Int(file.processingFormat.channelCount)
        var done = 0
        while done < total {
            try file.read(into: buf, frameCount: chunk)
            let n = min(Int(buf.frameLength), total - done)
            if n == 0 { break }
            (audio.left + done).update(from: buf.floatChannelData![0], count: n)
            (audio.right + done).update(from: buf.floatChannelData![ch > 1 ? 1 : 0], count: n)
            done += n
        }
        return audio
    }

    /// Scrive su file nel formato richiesto (con clip a ±1).
    func write(to url: URL, settings: [String: Any]) throws {
        let out = try AudioIO.makeWriter(url, settings: settings)
        let fmt = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 2)!
        let chunk = 1 << 16
        var pos = 0
        while pos < count {
            let n = min(chunk, count - pos)
            guard let buf = AVAudioPCMBuffer(pcmFormat: fmt, frameCapacity: AVAudioFrameCount(n)) else {
                throw AudioIOError.cannotCreateBuffer
            }
            buf.frameLength = AVAudioFrameCount(n)
            for i in 0..<n {
                buf.floatChannelData![0][i] = max(-1, min(1, left[pos + i]))
                buf.floatChannelData![1][i] = max(-1, min(1, right[pos + i]))
            }
            try out.write(from: buf)
            pos += n
        }
    }

    /// Scrittura senza clip (per i file float destinati al mastering).
    func writeUnclipped(to url: URL, settings: [String: Any]) throws {
        let out = try AudioIO.makeWriter(url, settings: settings)
        let fmt = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 2)!
        var pos = 0
        while pos < count {
            let n = min(1 << 16, count - pos)
            guard let buf = AVAudioPCMBuffer(pcmFormat: fmt, frameCapacity: AVAudioFrameCount(n)) else {
                throw AudioIOError.cannotCreateBuffer
            }
            buf.frameLength = AVAudioFrameCount(n)
            buf.floatChannelData![0].update(from: left + pos, count: n)
            buf.floatChannelData![1].update(from: right + pos, count: n)
            try out.write(from: buf)
            pos += n
        }
    }

    func measure(truePeak: Bool = true) -> LoudnessReport {
        let m = LoudnessMeter(sampleRate: sampleRate, truePeak: truePeak)
        m.process(left, right, count: count)
        return m.finish()
    }
}
