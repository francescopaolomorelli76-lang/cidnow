import Foundation

struct MIDINote {
    var start: Double
    var end: Double
    var pitch: UInt8
    var velocity: UInt8
}

/// Scrive un file MIDI standard (formato 0).
enum MIDIFileWriter {
    static func write(notes: [MIDINote], bpm: Double, channel: UInt8, name: String, to url: URL) throws {
        let ppq = 480
        let tempo = 60_000_000 / max(20, min(300, bpm))
        func ticks(_ seconds: Double) -> Int { Int((seconds * bpm / 60 * Double(ppq)).rounded()) }

        struct Event { var tick: Int; var order: Int; var bytes: [UInt8] }
        var events: [Event] = []
        for n in notes {
            let on = ticks(n.start), off = max(on + 1, ticks(n.end))
            events.append(Event(tick: on, order: 1, bytes: [0x90 | channel, n.pitch, max(1, n.velocity)]))
            events.append(Event(tick: off, order: 0, bytes: [0x80 | channel, n.pitch, 0]))
        }
        events.sort { $0.tick != $1.tick ? $0.tick < $1.tick : $0.order < $1.order }

        func vlq(_ value: Int) -> [UInt8] {
            var v = max(0, value)
            var bytes: [UInt8] = [UInt8(v & 0x7F)]
            v >>= 7
            while v > 0 {
                bytes.insert(UInt8((v & 0x7F) | 0x80), at: 0)
                v >>= 7
            }
            return bytes
        }

        var track: [UInt8] = []
        let nameBytes = Array(name.utf8.prefix(120))
        track += [0x00, 0xFF, 0x03] + vlq(nameBytes.count) + nameBytes
        let t = Int(tempo)
        track += [0x00, 0xFF, 0x51, 0x03, UInt8((t >> 16) & 0xFF), UInt8((t >> 8) & 0xFF), UInt8(t & 0xFF)]
        track += [0x00, 0xFF, 0x58, 0x04, 0x04, 0x02, 0x18, 0x08]
        var last = 0
        for e in events {
            track += vlq(e.tick - last) + e.bytes
            last = e.tick
        }
        track += [0x00, 0xFF, 0x2F, 0x00]

        func be32(_ v: Int) -> [UInt8] { [UInt8((v >> 24) & 0xFF), UInt8((v >> 16) & 0xFF), UInt8((v >> 8) & 0xFF), UInt8(v & 0xFF)] }
        func be16(_ v: Int) -> [UInt8] { [UInt8((v >> 8) & 0xFF), UInt8(v & 0xFF)] }
        var data: [UInt8] = Array("MThd".utf8) + be32(6) + be16(0) + be16(1) + be16(ppq)
        data += Array("MTrk".utf8) + be32(track.count) + track
        try Data(data).write(to: url)
    }
}

/// Trascrizione di stem in note MIDI.
enum Transcriber {
    /// Melodia monofonica (voce, basso) con l'algoritmo YIN.
    static func monophonic(_ url: URL, minHz: Double, maxHz: Double) throws -> [MIDINote] {
        let (x, rate) = try AudioIO.readMono(url, decimation: 4) // 11 025 Hz
        let w = 2048, hop = 128
        let maxTau = min(w / 2, Int(rate / minHz) + 2)
        let minTau = max(2, Int(rate / maxHz))
        let fftN = 4096
        let fft = RealFFT(n: fftN)
        let bins = fftN / 2 + 1
        var buf = [Float](repeating: 0, count: fftN)
        var re = [Float](repeating: 0, count: bins)
        var im = [Float](repeating: 0, count: bins)
        var acf = [Float](repeating: 0, count: fftN)
        let half = w / 2

        let frames = max(0, (x.count - w) / hop + 1)
        var pitches = [Float](repeating: 0, count: frames) // nota MIDI, 0 = silenzio
        var levels = [Float](repeating: 0, count: frames)
        var globalMax: Float = 1e-9

        for f in 0..<frames {
            let off = f * hop
            var energy: Float = 0
            for i in 0..<w { let v = x[off + i]; energy += v * v }
            let rms = (energy / Float(w)).squareRoot()
            levels[f] = rms
            globalMax = max(globalMax, rms)

            // Autocorrelazione via FFT: r(τ) = Σ x[i] x[i+τ] su una finestra di half campioni.
            for i in 0..<fftN { buf[i] = i < w ? x[off + i] : 0 }
            buf.withUnsafeBufferPointer { b in
                re.withUnsafeMutableBufferPointer { r in
                    im.withUnsafeMutableBufferPointer { m in
                        fft.forward(b.baseAddress!, re: r.baseAddress!, im: m.baseAddress!)
                    }
                }
            }
            // Cross-correlazione della prima metà con il segnale intero.
            var reA = re, imA = im
            for i in 0..<fftN { buf[i] = i < half ? x[off + i] : 0 }
            buf.withUnsafeBufferPointer { b in
                reA.withUnsafeMutableBufferPointer { r in
                    imA.withUnsafeMutableBufferPointer { m in
                        fft.forward(b.baseAddress!, re: r.baseAddress!, im: m.baseAddress!)
                    }
                }
            }
            for k in 0..<bins {
                // conj(A) * X
                let a = reA[k], b = -imA[k]
                let c = re[k], d = im[k]
                reA[k] = a * c - b * d
                imA[k] = a * d + b * c
            }
            reA.withUnsafeBufferPointer { r in
                imA.withUnsafeBufferPointer { m in
                    acf.withUnsafeMutableBufferPointer { o in
                        fft.inverse(re: r.baseAddress!, im: m.baseAddress!, output: o.baseAddress!)
                    }
                }
            }
            // Le moltiplicazioni nello spettro con la convenzione vDSP (×2) danno un fattore 2 in più.
            for i in 0..<fftN { acf[i] *= 0.5 }

            // Funzione differenza YIN: d(τ) = e0 + eτ − 2 r(τ)
            var e0: Float = 0
            for i in 0..<half { e0 += x[off + i] * x[off + i] }
            var eTau = e0
            var running: Float = 0
            var bestTau = -1
            var d = [Float](repeating: 1, count: maxTau + 1)
            for tau in 1...maxTau {
                // energia della finestra spostata
                let outV = x[off + tau - 1], inV = x[off + half + tau - 1]
                eTau += inV * inV - outV * outV
                let diff = max(0, e0 + eTau - 2 * acf[tau])
                running += diff
                d[tau] = running > 0 ? diff * Float(tau) / running : 1
            }
            var tau = minTau
            while tau <= maxTau {
                if d[tau] < 0.15 {
                    while tau + 1 <= maxTau && d[tau + 1] < d[tau] { tau += 1 }
                    bestTau = tau
                    break
                }
                tau += 1
            }
            if bestTau > 1 && bestTau < maxTau {
                let a = d[bestTau - 1], b = d[bestTau], c = d[bestTau + 1]
                let den = a - 2 * b + c
                let shift = den != 0 ? 0.5 * (a - c) / den : 0
                let period = Float(bestTau) + shift
                let hz = Float(rate) / period
                pitches[f] = 69 + 12 * log2(hz / 440)
            }
        }

        // Soglia di silenzio relativa al brano.
        let gate = globalMax * 0.06
        var notesRaw = [Int](repeating: 0, count: frames)
        for f in 0..<frames where levels[f] > gate && pitches[f] > 0 {
            notesRaw[f] = Int(pitches[f].rounded())
        }
        // Mediana su 5 frame per eliminare gli sbalzi.
        var smooth = notesRaw
        for f in 2..<max(2, frames - 2) {
            var win = Array(notesRaw[(f - 2)...(f + 2)])
            win.sort()
            smooth[f] = win[2]
        }

        let frameDur = Double(hop) / rate
        var notes: [MIDINote] = []
        var f = 0
        while f < frames {
            let p = smooth[f]
            if p <= 0 { f += 1; continue }
            var g = f
            var peak: Float = 0
            while g < frames && smooth[g] == p { peak = max(peak, levels[g]); g += 1 }
            let start = Double(f) * frameDur, end = Double(g) * frameDur
            if end - start >= 0.06 && p >= 21 && p <= 108 {
                let vel = UInt8(max(30, min(127, Int(40 + 87 * (peak / globalMax)))))
                notes.append(MIDINote(start: start, end: end, pitch: UInt8(p), velocity: vel))
            }
            f = g
        }
        return notes
    }

    /// Batteria: attacchi in tre bande → cassa (36), rullante (38), charleston (42).
    static func drums(_ url: URL) throws -> [MIDINote] {
        let (x, rate) = try AudioIO.readMono(url, decimation: 2) // 22 050 Hz
        let bands: [(ClosedRange<Double>, UInt8, Float)] = [
            (30...150, 36, 0.30),
            (180...2_500, 38, 0.35),
            (6_000...10_500, 42, 0.30),
        ]
        var notes: [MIDINote] = []
        for (band, pitch, threshold) in bands {
            let (env, fps) = Analysis.onsetEnvelope(x, rate: rate, n: 1024, hop: 256, band: band)
            let minGap = Int(fps * 0.07)
            var last = -minGap
            for i in 1..<max(1, env.count - 1) {
                let v = env[i]
                if v > threshold && v >= env[i - 1] && v >= env[i + 1] && i - last >= minGap {
                    let t = Double(i) / fps
                    let vel = UInt8(max(40, min(127, Int(40 + 87 * v))))
                    notes.append(MIDINote(start: t, end: t + 0.1, pitch: pitch, velocity: vel))
                    last = i
                }
            }
        }
        return notes.sorted { $0.start < $1.start }
    }
}
