import Foundation

/// Analisi musicale: tempo (BPM), primo battito e tonalità.
enum Analysis {
    struct Result {
        var bpm: Double?
        var beatOffset: Double?
        var key: MusicalKey?
    }

    static func analyze(_ url: URL) throws -> Result {
        // 11 025 Hz mono, al massimo 4 minuti.
        let (x, rate) = try AudioIO.readMono(url, decimation: 4, maxSeconds: 240)
        guard x.count > Int(rate * 4) else { return Result() }
        let tempo = estimateTempo(x, rate: rate)
        let key = estimateKey(x, rate: rate)
        return Result(bpm: tempo?.bpm, beatOffset: tempo?.offset, key: key)
    }

    // MARK: Onset

    /// Inviluppo degli attacchi (flusso spettrale logaritmico). Restituisce inviluppo e frame al secondo.
    static func onsetEnvelope(_ x: [Float], rate: Double, n: Int = 1024, hop: Int = 128,
                              band: ClosedRange<Double>? = nil) -> (env: [Float], fps: Double) {
        let fft = RealFFT(n: n)
        let w = RealFFT.hann(n)
        let bins = n / 2 + 1
        let frames = max(0, (x.count - n) / hop + 1)
        var env = [Float](repeating: 0, count: frames)
        var prev = [Float](repeating: 0, count: bins)
        var cur = [Float](repeating: 0, count: bins)
        var buf = [Float](repeating: 0, count: n)
        var re = [Float](repeating: 0, count: bins)
        var im = [Float](repeating: 0, count: bins)
        let kLo = band.map { Int($0.lowerBound * Double(n) / rate) } ?? 1
        let kHi = band.map { min(bins - 1, Int($0.upperBound * Double(n) / rate)) } ?? (bins - 1)
        for f in 0..<frames {
            let off = f * hop
            for i in 0..<n { buf[i] = x[off + i] * w[i] }
            buf.withUnsafeBufferPointer { b in
                re.withUnsafeMutableBufferPointer { r in
                    im.withUnsafeMutableBufferPointer { m in
                        fft.forward(b.baseAddress!, re: r.baseAddress!, im: m.baseAddress!)
                    }
                }
            }
            var flux: Float = 0
            if kLo <= kHi {
                for k in kLo...kHi {
                    let v = log1p(100 * (re[k] * re[k] + im[k] * im[k]).squareRoot())
                    cur[k] = v
                    flux += max(0, v - prev[k])
                }
            }
            env[f] = f == 0 ? 0 : flux
            swap(&prev, &cur)
        }
        // Sottrae la media locale (~0,5 s) e normalizza.
        let fps = rate / Double(hop)
        let r = Int(fps * 0.25)
        var out = [Float](repeating: 0, count: frames)
        var acc: Float = 0
        var prefix = [Float](repeating: 0, count: frames + 1)
        for i in 0..<frames { acc += env[i]; prefix[i + 1] = acc }
        var maxV: Float = 1e-9
        for i in 0..<frames {
            let lo = max(0, i - r), hi = min(frames, i + r + 1)
            let mean = (prefix[hi] - prefix[lo]) / Float(hi - lo)
            out[i] = max(0, env[i] - mean)
            maxV = max(maxV, out[i])
        }
        for i in 0..<frames { out[i] /= maxV }
        return (out, fps)
    }

    // MARK: Tempo

    static func estimateTempo(_ x: [Float], rate: Double) -> (bpm: Double, offset: Double)? {
        let (env, fps) = onsetEnvelope(x, rate: rate)
        guard env.count > 200 else { return nil }
        let minLag = Int(fps * 60 / 200), maxLag = Int(fps * 60 / 55)
        guard maxLag < env.count / 2 else { return nil }
        var best = 0.0, bestLag = 0
        var scores = [Double](repeating: 0, count: maxLag + 2)
        for lag in minLag...maxLag {
            var ac = 0.0
            for i in 0..<(env.count - lag) { ac += Double(env[i] * env[i + lag]) }
            ac /= Double(env.count - lag)
            let bpm = 60 * fps / Double(lag)
            // Preferenza (log-gaussiana) per tempi intorno a 120 BPM.
            let prior = exp(-0.5 * pow(log2(bpm / 120) / 0.9, 2))
            let score = ac * prior
            scores[lag] = score
            if score > best { best = score; bestLag = lag }
        }
        guard bestLag > 0 else { return nil }
        // Interpolazione parabolica per un BPM più preciso.
        var lag = Double(bestLag)
        if bestLag > minLag && bestLag < maxLag {
            let a = scores[bestLag - 1], b = scores[bestLag], c = scores[bestLag + 1]
            let d = a - 2 * b + c
            if d < 0 { lag += 0.5 * (a - c) / d }
        }
        var bpm = 60 * fps / lag
        if abs(bpm - bpm.rounded()) < 0.35 { bpm = bpm.rounded() }

        // Fase: posizione della griglia di battiti che raccoglie più energia di attacco.
        let period = 60 * fps / bpm
        var bestPhase = 0.0, bestSum = -1.0
        let steps = Int(period.rounded(.up))
        for ph in 0..<max(1, steps) {
            var sum = 0.0
            var t = Double(ph)
            while Int(t) < env.count {
                sum += Double(env[Int(t)])
                t += period
            }
            if sum > bestSum { bestSum = sum; bestPhase = Double(ph) }
        }
        return (bpm, bestPhase / fps)
    }

    // MARK: Tonalità

    static let majorProfile: [Double] = [6.35, 2.23, 3.48, 2.33, 4.38, 4.09, 2.52, 5.19, 2.39, 3.66, 2.29, 2.88]
    static let minorProfile: [Double] = [6.33, 2.68, 3.52, 5.38, 2.60, 3.53, 2.54, 4.75, 3.98, 2.69, 3.34, 3.17]

    static func estimateKey(_ x: [Float], rate: Double) -> MusicalKey? {
        let n = 4096, hop = 2048
        let fft = RealFFT(n: n)
        let w = RealFFT.hann(n)
        let bins = n / 2 + 1
        var pcOfBin = [Int](repeating: -1, count: bins)
        for k in 1..<bins {
            let f = Double(k) * rate / Double(n)
            if f < 60 || f > 2_000 { continue }
            let midi = 69 + 12 * log2(f / 440)
            pcOfBin[k] = ((Int(midi.rounded()) % 12) + 12) % 12
        }
        var chroma = [Double](repeating: 0, count: 12)
        var buf = [Float](repeating: 0, count: n)
        var re = [Float](repeating: 0, count: bins)
        var im = [Float](repeating: 0, count: bins)
        var frame = [Double](repeating: 0, count: 12)
        var off = 0
        while off + n <= x.count {
            for i in 0..<n { buf[i] = x[off + i] * w[i] }
            buf.withUnsafeBufferPointer { b in
                re.withUnsafeMutableBufferPointer { r in
                    im.withUnsafeMutableBufferPointer { m in
                        fft.forward(b.baseAddress!, re: r.baseAddress!, im: m.baseAddress!)
                    }
                }
            }
            for i in 0..<12 { frame[i] = 0 }
            for k in 1..<bins where pcOfBin[k] >= 0 {
                frame[pcOfBin[k]] += Double((re[k] * re[k] + im[k] * im[k]).squareRoot())
            }
            let total = frame.reduce(0, +)
            if total > 1e-6 {
                for i in 0..<12 { chroma[i] += frame[i] / total }
            }
            off += hop
        }
        guard chroma.reduce(0, +) > 0 else { return nil }

        func correlation(_ a: [Double], _ b: [Double]) -> Double {
            let ma = a.reduce(0, +) / 12, mb = b.reduce(0, +) / 12
            var num = 0.0, da = 0.0, db = 0.0
            for i in 0..<12 {
                num += (a[i] - ma) * (b[i] - mb)
                da += (a[i] - ma) * (a[i] - ma)
                db += (b[i] - mb) * (b[i] - mb)
            }
            return num / max(1e-12, (da * db).squareRoot())
        }
        var results: [(Int, Bool, Double)] = []
        for tonic in 0..<12 {
            for minor in [false, true] {
                let profile = minor ? minorProfile : majorProfile
                let rotated = (0..<12).map { profile[(($0 - tonic) % 12 + 12) % 12] }
                results.append((tonic, minor, correlation(chroma, rotated)))
            }
        }
        results.sort { $0.2 > $1.2 }
        let best = results[0]
        let confidence = max(0, min(1, (best.2 - results[1].2) * 5 + best.2 * 0.5))
        return MusicalKey(tonic: best.0, minor: best.1, confidence: confidence)
    }
}
