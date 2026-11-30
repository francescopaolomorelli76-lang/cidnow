import AVFoundation

/// Impostazioni della correzione automatica dell'intonazione.
struct PitchCorrection: Codable, Hashable {
    enum Voice: String, Codable, CaseIterable, Identifiable {
        case auto, low, high
        var id: String { rawValue }
        var title: String { self == .auto ? "Automatico" : (self == .low ? "Voce grave" : "Voce acuta") }
        var range: (Double, Double) {
            switch self {
            case .auto: return (70, 1_000)
            case .low: return (60, 500)
            case .high: return (150, 1_200)
            }
        }
    }

    var enabled = false
    /// 0 = naturale, 1 = correzione piena (effetto moderno)
    var strength = 0.6
    /// 0 = rapida e precisa, 1 = morbida, con glissato
    var smoothness = 0.4
    var voice: Voice = .auto
    /// nil = tonalità rilevata
    var keyOverride: MusicalKey?
    /// Punti scelti a mano, ognuno con la sua intensità.
    var spots: [FixSpot] = []

    struct FixSpot: Codable, Hashable, Identifiable {
        var id = UUID()
        var start: Double
        var end: Double
        var strength: Double
    }

    func strength(at seconds: Double) -> Double {
        spots.first { seconds >= $0.start && seconds <= $0.end }?.strength ?? strength
    }
}

/// Intonazione automatica: rileva la nota cantata (YIN), la avvicina alla nota più vicina della scala
/// del brano e risintetizza con PSOLA sincrono al periodo (tempi e consonanti restano invariati).
enum PitchCorrector {
    static let majorScale = [0, 2, 4, 5, 7, 9, 11]
    static let minorScale = [0, 2, 3, 5, 7, 8, 10]

    /// Traccia di frequenza fondamentale (Hz, 0 = non intonato) ogni `hop` campioni.
    static func track(_ x: UnsafePointer<Float>, count: Int, sampleRate sr: Double, hop: Int,
                      minHz: Double, maxHz: Double) -> [Float] {
        let w = 2048
        let half = w / 2
        let maxTau = min(half - 1, Int(sr / minHz))
        let minTau = max(2, Int(sr / maxHz))
        let fftN = 4096
        let fft = RealFFT(n: fftN)
        let bins = fftN / 2 + 1
        var buf = [Float](repeating: 0, count: fftN)
        var reX = [Float](repeating: 0, count: bins), imX = [Float](repeating: 0, count: bins)
        var reA = [Float](repeating: 0, count: bins), imA = [Float](repeating: 0, count: bins)
        var acf = [Float](repeating: 0, count: fftN)
        var d = [Float](repeating: 1, count: maxTau + 2)
        let frames = max(0, (count - w) / hop + 1)
        var out = [Float](repeating: 0, count: frames)
        var globalMax: Float = 1e-9
        var rmsList = [Float](repeating: 0, count: frames)

        for f in 0..<frames {
            let off = f * hop
            var e: Float = 0
            for i in 0..<w { e += x[off + i] * x[off + i] }
            rmsList[f] = (e / Float(w)).squareRoot()
            globalMax = max(globalMax, rmsList[f])
        }
        let gate = globalMax * 0.05

        for f in 0..<frames where rmsList[f] > gate {
            let off = f * hop
            for i in 0..<fftN { buf[i] = i < w ? x[off + i] : 0 }
            buf.withUnsafeBufferPointer { b in
                reX.withUnsafeMutableBufferPointer { r in
                    imX.withUnsafeMutableBufferPointer { m in fft.forward(b.baseAddress!, re: r.baseAddress!, im: m.baseAddress!) }
                }
            }
            for i in 0..<fftN { buf[i] = i < half ? x[off + i] : 0 }
            buf.withUnsafeBufferPointer { b in
                reA.withUnsafeMutableBufferPointer { r in
                    imA.withUnsafeMutableBufferPointer { m in fft.forward(b.baseAddress!, re: r.baseAddress!, im: m.baseAddress!) }
                }
            }
            for k in 0..<bins {
                let a = reA[k], b = -imA[k], c = reX[k], dd = imX[k]
                reA[k] = a * c - b * dd
                imA[k] = a * dd + b * c
            }
            reA.withUnsafeBufferPointer { r in
                imA.withUnsafeBufferPointer { m in
                    acf.withUnsafeMutableBufferPointer { o in fft.inverse(re: r.baseAddress!, im: m.baseAddress!, output: o.baseAddress!) }
                }
            }
            var e0: Float = 0
            for i in 0..<half { e0 += x[off + i] * x[off + i] }
            var eTau = e0
            var running: Float = 0
            for tau in 1...maxTau {
                let outV = x[off + tau - 1], inV = x[off + half + tau - 1]
                eTau += inV * inV - outV * outV
                let diff = max(0, e0 + eTau - acf[tau]) // acf ×2 (convenzione vDSP) = 2·r(τ)
                running += diff
                d[tau] = running > 0 ? diff * Float(tau) / running : 1
            }
            var tau = minTau
            while tau < maxTau {
                if d[tau] < 0.15 {
                    while tau + 1 < maxTau && d[tau + 1] < d[tau] { tau += 1 }
                    let a = d[tau - 1], b = d[tau], c = d[tau + 1]
                    let den = a - 2 * b + c
                    let period = Float(tau) + (den != 0 ? 0.5 * (a - c) / den : 0)
                    out[f] = Float(sr) / period
                    break
                }
                tau += 1
            }
        }
        return out
    }

    /// Corregge un file stereo e lo scrive in `dst`.
    static func process(_ src: URL, to dst: URL, settings: PitchCorrection, key: MusicalKey) throws {
        let audio = try StereoAudio.load(src)
        let n = audio.count
        let sr = audio.sampleRate
        let hop = 256
        let mono = UnsafeMutablePointer<Float>.allocate(capacity: max(1, n))
        defer { mono.deallocate() }
        for i in 0..<n { mono[i] = (audio.left[i] + audio.right[i]) * 0.5 }
        let (lo, hi) = settings.voice.range
        let f0 = track(mono, count: n, sampleRate: sr, hop: hop, minHz: lo, maxHz: hi)

        // Spostamento in semitoni verso la nota più vicina della scala, poi levigato.
        let scale = (key.minor ? minorScale : majorScale).map { ($0 + key.tonic) % 12 }
        var shift = [Double](repeating: 0, count: f0.count)
        let tc = 0.005 + 0.25 * settings.smoothness
        let a = exp(-Double(hop) / (sr * tc))
        var s = 0.0
        for i in f0.indices {
            guard f0[i] > 0 else { s = 0; continue }
            let m = 69 + 12 * log2(Double(f0[i]) / 440)
            var best = m.rounded()
            var bestDist = 99.0
            for base in stride(from: Int(m) - 13, through: Int(m) + 13, by: 1) where scale.contains(((base % 12) + 12) % 12) {
                let dist = abs(Double(base) - m)
                if dist < bestDist { bestDist = dist; best = Double(base) }
            }
            let target = settings.strength(at: Double(i * hop) / sr) * (best - m)
            s = a * s + (1 - a) * target
            shift[i] = s
        }

        func frame(_ pos: Int) -> Int { min(max(0, f0.count - 1), pos / hop) }

        // Marche di analisi distanziate di un periodo (256 campioni dove non c'è intonazione).
        var marks: [(center: Int, period: Int, ratio: Double)] = []
        var p = 0.0
        while p < Double(n) {
            let fi = frame(Int(p))
            let fv = f0.isEmpty ? 0 : f0[fi]
            let period = fv > 0 ? Double(sr) / Double(fv) : 256
            let ratio = fv > 0 ? pow(2, shift[fi] / 12) : 1
            marks.append((Int(p), max(16, Int(period.rounded())), ratio))
            p += period
        }

        let out = StereoAudio(count: n, sampleRate: sr)
        let wsum = UnsafeMutablePointer<Float>.allocate(capacity: max(1, n))
        defer { wsum.deallocate() }
        wsum.initialize(repeating: 0, count: n)
        var ts = 0.0
        var k = 0
        var window: [Float] = []
        var windowLen = 0
        while ts < Double(n) && !marks.isEmpty {
            while k + 1 < marks.count && abs(Double(marks[k + 1].center) - ts) < abs(Double(marks[k].center) - ts) { k += 1 }
            let m = marks[k]
            let P = m.period
            if windowLen != 2 * P {
                windowLen = 2 * P
                window = (0..<windowLen).map { 0.5 - 0.5 * cos(2 * Float.pi * Float($0) / Float(windowLen)) }
            }
            let o = Int(ts.rounded()) - P
            for j in 0..<(2 * P) {
                let src = m.center - P + j, dstI = o + j
                guard dstI >= 0 && dstI < n else { continue }
                let w = window[j]
                if src >= 0 && src < n {
                    out.left[dstI] += audio.left[src] * w
                    out.right[dstI] += audio.right[src] * w
                }
                wsum[dstI] += w
            }
            ts += Double(P) / m.ratio
            try Task.checkCancellation()
        }
        for i in 0..<n {
            let w = wsum[i]
            if w > 1e-3 {
                out.left[i] /= w
                out.right[i] /= w
            } else {
                out.left[i] = audio.left[i]
                out.right[i] = audio.right[i]
            }
        }
        try out.write(to: dst, settings: AudioIO.storageSettings)
    }
}
