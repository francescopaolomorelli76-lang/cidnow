import Foundation

struct ChordSegment: Codable, Hashable {
    var start: Double
    var end: Double
    /// 0…11, nil = nessun accordo (N.C.)
    var root: Int?
    var minor: Bool

    func name(transpose: Int = 0) -> String {
        guard let root else { return "N.C." }
        return MusicalKey.letters[((root + transpose) % 12 + 12) % 12] + (minor ? "m" : "")
    }
}

/// Riconoscimento degli accordi maggiori e minori: cromagramma per battito, confronto con modelli di triade,
/// lisciatura (un accordo deve durare almeno due battiti), fusione dei segmenti uguali.
enum ChordDetector {
    static func detect(_ url: URL, bpm: Double?, offset: Double?) throws -> [ChordSegment] {
        let (x, rate) = try AudioIO.readMono(url, decimation: 4) // 11 025 Hz
        let n = 4096, hop = 1024
        let fft = RealFFT(n: n)
        let w = RealFFT.hann(n)
        let bins = n / 2 + 1
        var pc = [Int](repeating: -1, count: bins)
        for k in 1..<bins {
            let f = Double(k) * rate / Double(n)
            if f < 55 || f > 1_800 { continue }
            pc[k] = ((Int((69 + 12 * log2(f / 440)).rounded()) % 12) + 12) % 12
        }
        let frames = max(0, (x.count - n) / hop + 1)
        var chroma = [[Double]](repeating: [Double](repeating: 0, count: 12), count: frames)
        var energy = [Double](repeating: 0, count: frames)
        var buf = [Float](repeating: 0, count: n), re = [Float](repeating: 0, count: bins), im = [Float](repeating: 0, count: bins)
        for f in 0..<frames {
            let off = f * hop
            for i in 0..<n { buf[i] = x[off + i] * w[i] }
            buf.withUnsafeBufferPointer { b in
                re.withUnsafeMutableBufferPointer { r in
                    im.withUnsafeMutableBufferPointer { m in fft.forward(b.baseAddress!, re: r.baseAddress!, im: m.baseAddress!) }
                }
            }
            for k in 1..<bins where pc[k] >= 0 {
                let mag = Double((re[k] * re[k] + im[k] * im[k]).squareRoot())
                chroma[f][pc[k]] += mag
                energy[f] += mag
            }
        }
        let fps = rate / Double(hop)
        let duration = Double(x.count) / rate
        // Finestre: un battito (o mezzo secondo se il tempo non è noto)
        let step = bpm.map { 60 / $0 } ?? 0.5
        var t = (offset ?? 0).truncatingRemainder(dividingBy: step)
        var windows: [(Double, Double)] = []
        if t > 0.05 { windows.append((0, t)) }
        while t < duration { windows.append((t, min(duration, t + step))); t += step }

        let maxEnergy = energy.max() ?? 1
        var labels: [(root: Int?, minor: Bool)] = []
        for (a, b) in windows {
            let f0 = Int(a * fps), f1 = min(frames, max(f0 + 1, Int(b * fps)))
            var c = [Double](repeating: 0, count: 12)
            var e = 0.0
            if f0 < f1 { for f in f0..<f1 { for i in 0..<12 { c[i] += chroma[f][i] }; e += energy[f] } }
            e /= Double(max(1, f1 - f0))
            guard e > maxEnergy * 0.05, let total = Optional(c.reduce(0, +)), total > 0 else { labels.append((nil, false)); continue }
            c = c.map { $0 / total }
            var best = -1.0, bestRoot = 0, bestMinor = false
            for root in 0..<12 {
                for minor in [false, true] {
                    let third = (root + (minor ? 3 : 4)) % 12, fifth = (root + 7) % 12
                    var score = c[root] * 1.0 + c[third] * 0.85 + c[fifth] * 0.7
                    // penalizza le note fuori dalla triade
                    for i in 0..<12 where i != root && i != third && i != fifth { score -= c[i] * 0.25 }
                    if score > best { best = score; bestRoot = root; bestMinor = minor }
                }
            }
            labels.append((bestRoot, bestMinor))
        }
        // Lisciatura: un accordo isolato di un solo battito prende quello precedente.
        if labels.count > 2 {
            for i in 1..<(labels.count - 1) where labels[i].root != labels[i - 1].root && labels[i].root != labels[i + 1].root {
                if labels[i - 1].root == labels[i + 1].root && labels[i - 1].minor == labels[i + 1].minor { labels[i] = labels[i - 1] }
            }
        }
        var segments: [ChordSegment] = []
        for (i, (a, b)) in windows.enumerated() {
            let l = labels[i]
            if var last = segments.last, last.root == l.root, last.minor == l.minor {
                last.end = b
                segments[segments.count - 1] = last
            } else {
                segments.append(ChordSegment(start: a, end: b, root: l.root, minor: l.minor))
            }
        }
        return segments
    }
}
