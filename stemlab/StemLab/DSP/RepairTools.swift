import Foundation

/// Restauro e miglioramento dell'audio (offline).
enum RepairTools {
    /// De-esser: attenua le sibilanti (banda alta) solo quando dominano il segnale.
    static func deEss(_ input: StereoAudio, amount: Double) -> StereoAudio {
        let out = StereoAudio(count: input.count, sampleRate: input.sampleRate)
        let sr = input.sampleRate
        var lp1 = Biquad.lowPass(5_500, sr: sr), lp2 = Biquad.lowPass(5_500, sr: sr)
        let fast = exp(-1 / (0.001 * sr)), slow = exp(-1 / (0.06 * sr))
        let gAtt = exp(-1 / (0.002 * sr)), gRel = exp(-1 / (0.08 * sr))
        var hiEnv = 0.0, fullEnv = 0.0, g = 1.0
        let threshold = 0.45 - 0.3 * amount // quota di energia in alta frequenza oltre cui intervenire
        for i in 0..<input.count {
            let x = Double(input.left[i]), y = Double(input.right[i])
            let lx = lp2.left(lp1.left(x)), ly = lp2.right(lp1.right(y))
            let hx = x - lx, hy = y - ly
            let hp = (hx * hx + hy * hy) * 0.5, fp = (x * x + y * y) * 0.5
            hiEnv = hp > hiEnv ? fast * hiEnv + (1 - fast) * hp : slow * hiEnv + (1 - slow) * hp
            fullEnv = fp > fullEnv ? fast * fullEnv + (1 - fast) * fp : slow * fullEnv + (1 - slow) * fp
            let ratio = hiEnv / (fullEnv + 1e-12)
            var target = 1.0
            if ratio > threshold && fullEnv > 1e-7 {
                target = max(0.1, pow(threshold / ratio, 0.5 + amount))
            }
            let c = target < g ? gAtt : gRel
            g = c * g + (1 - c) * target
            out.left[i] = Float(lx + hx * g)
            out.right[i] = Float(ly + hy * g)
        }
        return out
    }

    /// Plosive (p, b): attenua i colpi improvvisi sotto i 150 Hz.
    static func dePlosive(_ input: StereoAudio, amount: Double) -> StereoAudio {
        let out = StereoAudio(count: input.count, sampleRate: input.sampleRate)
        let sr = input.sampleRate
        var lp1 = Biquad.lowPass(150, sr: sr), lp2 = Biquad.lowPass(150, sr: sr)
        let fastC = exp(-1 / (0.004 * sr)), slowC = exp(-1 / (0.4 * sr))
        let gAtt = exp(-1 / (0.002 * sr)), gRel = exp(-1 / (0.09 * sr))
        var fast = 0.0, slow = 0.0, g = 1.0
        let jump = 6.0 - 4.0 * amount // salto di energia (in rapporto) che indica una plosiva
        for i in 0..<input.count {
            let x = Double(input.left[i]), y = Double(input.right[i])
            let lx = lp2.left(lp1.left(x)), ly = lp2.right(lp1.right(y))
            let p = (lx + ly) * (lx + ly) * 0.25
            fast = fastC * fast + (1 - fastC) * p
            slow = slowC * slow + (1 - slowC) * p
            var target = 1.0
            if fast > slow * jump && fast > 1e-6 {
                target = max(0.05, sqrt(slow * jump / fast))
            }
            let c = target < g ? gAtt : gRel
            g = c * g + (1 - c) * target
            out.left[i] = Float(x - lx + lx * g)
            out.right[i] = Float(y - ly + ly * g)
        }
        return out
    }

    /// Click e crepitii: rileva salti anomali e li ricostruisce con un'interpolazione morbida.
    static func deClick(_ input: StereoAudio, sensitivity: Double) -> (StereoAudio, Int) {
        let out = StereoAudio(count: input.count, sampleRate: input.sampleRate)
        out.left.update(from: input.left, count: input.count)
        out.right.update(from: input.right, count: input.count)
        let k = 14 - 8 * sensitivity
        var repaired = 0
        for ch in 0..<2 {
            let x = ch == 0 ? out.left : out.right
            let n = input.count
            guard n > 64 else { continue }
            // energia locale robusta del residuo di predizione
            let win = 1024
            var e = [Float](repeating: 0, count: n)
            for i in 2..<n { e[i] = abs(x[i] - (2 * x[i - 1] - x[i - 2])) }
            var acc: Float = 0
            var prefix = [Float](repeating: 0, count: n + 1)
            for i in 0..<n { acc += e[i]; prefix[i + 1] = acc }
            var i = 2
            while i < n - 40 {
                let lo = max(0, i - win), hi = min(n, i + win)
                let mean = (prefix[hi] - prefix[lo]) / Float(hi - lo)
                if e[i] > Float(k) * mean && e[i] > 0.01 {
                    var end = i + 1
                    while end < min(n - 8, i + 200) && e[end] > Float(k * 0.5) * mean { end += 1 }
                    let a = max(2, i - 4), b = min(n - 3, end + 8)
                    // interpolazione di Hermite tra i bordi, con le pendenze locali
                    let p0 = x[a], p1 = x[b]
                    let m0 = (x[a] - x[a - 2]) / 2 * Float(b - a), m1 = (x[b + 2] - x[b]) / 2 * Float(b - a)
                    for j in a...b {
                        let t = Float(j - a) / Float(b - a)
                        let t2 = t * t, t3 = t2 * t
                        x[j] = (2 * t3 - 3 * t2 + 1) * p0 + (t3 - 2 * t2 + t) * m0 + (-2 * t3 + 3 * t2) * p1 + (t3 - t2) * m1
                    }
                    repaired += 1
                    i = b + 1
                } else {
                    i += 1
                }
            }
        }
        return (out, repaired)
    }

    /// Enhancer vocale: pulizia dei bassi, de-esser, presenza e aria, compressione e loudness a −16 LUFS.
    static func enhanceVoice(_ input: StereoAudio) throws -> StereoAudio {
        let hp = StereoAudio(count: input.count, sampleRate: input.sampleRate)
        var f1 = Biquad.highPass(80, sr: input.sampleRate), f2 = Biquad.highPass(80, sr: input.sampleRate)
        for i in 0..<input.count {
            hp.left[i] = Float(f2.left(f1.left(Double(input.left[i]))))
            hp.right[i] = Float(f2.right(f1.right(Double(input.right[i]))))
        }
        let deEssed = deEss(hp, amount: 0.5)
        var s = MasterSettings()
        s.targetLUFS = -16
        s.bassDB = -1
        s.presenceDB = 2.5
        s.airDB = 2
        s.width = 1
        s.monoBass = false
        s.compression = 0.55
        let inLUFS = deEssed.measure(truePeak: false).integrated
        let makeup = try MasterProcessor.solveMakeup(deEssed, settings: s, inputLUFS: inLUFS)
        let proc = MasterProcessor(sampleRate: input.sampleRate)
        proc.configure(s, inputLUFS: inLUFS, makeupDB: makeup)
        return try proc.render(deEssed)
    }
}

/// Lettura di file MIDI standard e sintesi in audio.
enum MIDIRenderer {
    struct Note {
        var start: Double, end: Double
        var pitch: Int, velocity: Int, channel: Int, program: Int
    }

    enum MIDIError: LocalizedError {
        case invalid
        var errorDescription: String? { "Il file MIDI non è valido o non è supportato." }
    }

    static func parse(_ data: Data) throws -> [Note] {
        let b = [UInt8](data)
        var p = 0
        func u32() throws -> Int {
            guard p + 4 <= b.count else { throw MIDIError.invalid }
            defer { p += 4 }
            return Int(b[p]) << 24 | Int(b[p + 1]) << 16 | Int(b[p + 2]) << 8 | Int(b[p + 3])
        }
        func u16() throws -> Int {
            guard p + 2 <= b.count else { throw MIDIError.invalid }
            defer { p += 2 }
            return Int(b[p]) << 8 | Int(b[p + 1])
        }
        func vlq() throws -> Int {
            var v = 0
            for _ in 0..<4 {
                guard p < b.count else { throw MIDIError.invalid }
                let c = b[p]; p += 1
                v = (v << 7) | Int(c & 0x7F)
                if c & 0x80 == 0 { return v }
            }
            return v
        }
        guard b.count > 14, String(bytes: b[0..<4], encoding: .ascii) == "MThd" else { throw MIDIError.invalid }
        p = 4
        let hlen = try u32()
        _ = try u16()
        let ntrks = try u16()
        var division = try u16()
        if division & 0x8000 != 0 || division == 0 { division = 480 }
        p = 8 + hlen

        struct RawNote { var startTick: Int; var endTick: Int; var pitch: Int; var vel: Int; var ch: Int; var program: Int }
        var tempos: [(tick: Int, us: Int)] = [(0, 500_000)]
        var raw: [RawNote] = []
        for _ in 0..<ntrks {
            guard p + 8 <= b.count else { break }
            let id = String(bytes: b[p..<(p + 4)], encoding: .ascii)
            p += 4
            let len = try u32()
            let end = min(b.count, p + len)
            if id != "MTrk" { p = end; continue }
            var tick = 0
            var status: UInt8 = 0
            var pendingNotes: [Int: [Int]] = [:] // (ch<<8|pitch) → indici in raw
            var programs = [Int](repeating: 0, count: 16)
            while p < end {
                tick += try vlq()
                guard p < end else { break }
                var s = b[p]
                if s & 0x80 != 0 { p += 1; if s < 0xF0 { status = s } } else { s = status }
                switch s {
                case 0xFF:
                    guard p < end else { break }
                    let type = b[p]; p += 1
                    let l = try vlq()
                    if type == 0x51 && l == 3 && p + 3 <= end {
                        tempos.append((tick, Int(b[p]) << 16 | Int(b[p + 1]) << 8 | Int(b[p + 2])))
                    }
                    p += l
                case 0xF0, 0xF7:
                    p += try vlq()
                default:
                    let kind = s & 0xF0, ch = Int(s & 0x0F)
                    let dataLen = (kind == 0xC0 || kind == 0xD0) ? 1 : 2
                    guard p + dataLen <= end else { p = end; break }
                    let d1 = Int(b[p]), d2 = dataLen == 2 ? Int(b[p + 1]) : 0
                    p += dataLen
                    let key = ch << 8 | d1
                    if kind == 0x90 && d2 > 0 {
                        raw.append(RawNote(startTick: tick, endTick: -1, pitch: d1, vel: d2, ch: ch, program: programs[ch]))
                        pendingNotes[key, default: []].append(raw.count - 1)
                    } else if kind == 0x80 || (kind == 0x90 && d2 == 0) {
                        if var list = pendingNotes[key], !list.isEmpty {
                            let idx = list.removeFirst()
                            raw[idx].endTick = tick
                            pendingNotes[key] = list
                        }
                    } else if kind == 0xC0 {
                        programs[ch] = d1
                    }
                }
            }
            for (_, list) in pendingNotes { for idx in list { raw[idx].endTick = tick } }
            p = end
        }
        tempos.sort { $0.tick < $1.tick }
        func seconds(_ tick: Int) -> Double {
            var t = 0.0, lastTick = 0, us = 500_000
            for tp in tempos {
                if tp.tick >= tick { break }
                t += Double(tp.tick - lastTick) * Double(us) / 1e6 / Double(division)
                lastTick = tp.tick
                us = tp.us
            }
            return t + Double(tick - lastTick) * Double(us) / 1e6 / Double(division)
        }
        return raw.map {
            Note(start: seconds($0.startTick), end: seconds(max($0.endTick, $0.startTick + division / 8)),
                 pitch: $0.pitch, velocity: $0.vel, channel: $0.ch, program: $0.program)
        }
    }

    /// Sintetizzatore semplice: pianoforte/basso/synth additivi e batteria sintetica (canale 10).
    static func render(_ notes: [Note], sampleRate sr: Double = 44_100) -> StereoAudio {
        let duration = (notes.map(\.end).max() ?? 0) + 1.5
        let out = StereoAudio(count: Int(duration * sr), sampleRate: sr)
        var seed: UInt32 = 12345
        func noise() -> Double {
            seed = seed &* 1_664_525 &+ 1_013_904_223
            return Double(seed) / Double(UInt32.max) * 2 - 1
        }
        for n in notes {
            let v = Double(n.velocity) / 127
            let start = Int(n.start * sr)
            let pan = n.channel == 9 ? 0 : (Double(n.channel % 5) - 2) * 0.25
            let gl = sqrt(0.5 * (1 - pan)), gr = sqrt(0.5 * (1 + pan))
            func add(_ i: Int, _ s: Double) {
                let j = start + i
                guard j >= 0 && j < out.count else { return }
                out.left[j] += Float(s * gl)
                out.right[j] += Float(s * gr)
            }
            if n.channel == 9 {
                switch n.pitch {
                case 35, 36:
                    let len = Int(0.35 * sr)
                    var phase = 0.0
                    for i in 0..<len {
                        let t = Double(i) / sr
                        phase += 2 * .pi * (50 + 110 * exp(-t * 30)) / sr
                        add(i, 0.9 * v * sin(phase) * exp(-t * 9))
                    }
                case 37, 38, 39, 40:
                    let len = Int(0.25 * sr)
                    for i in 0..<len {
                        let t = Double(i) / sr
                        add(i, v * (0.45 * noise() * exp(-t * 18) + 0.35 * sin(2 * .pi * 185 * t) * exp(-t * 25)))
                    }
                case 41, 43, 45, 47, 48, 50:
                    let base = 80 + Double(n.pitch - 41) * 18
                    let len = Int(0.4 * sr)
                    for i in 0..<len {
                        let t = Double(i) / sr
                        add(i, 0.7 * v * sin(2 * .pi * base * (1 + 0.5 * exp(-t * 20)) * t) * exp(-t * 8))
                    }
                case 49, 52, 55, 57, 51, 53, 59:
                    let len = Int((n.pitch == 51 || n.pitch == 59 ? 0.6 : 1.4) * sr)
                    var prev = 0.0
                    for i in 0..<len {
                        let t = Double(i) / sr
                        let w = noise()
                        add(i, 0.25 * v * (w - prev) * exp(-t * (n.pitch == 51 ? 6 : 2.5)))
                        prev = w
                    }
                default: // charleston e percussioni
                    let isOpen = n.pitch == 46
                    let len = Int((isOpen ? 0.35 : 0.06) * sr)
                    var prev = 0.0
                    for i in 0..<len {
                        let t = Double(i) / sr
                        let w = noise()
                        add(i, 0.22 * v * (w - prev) * exp(-t * (isOpen ? 9 : 60)))
                        prev = w
                    }
                }
                continue
            }
            let f = 440 * pow(2, Double(n.pitch - 69) / 12)
            let family = n.program / 8
            let harmonics: [Double]
            var decay = 1.2
            switch family {
            case 0, 1: harmonics = [1, 0.5, 0.3, 0.15, 0.08, 0.05]; decay = 2.2       // piano, percussioni cromatiche
            case 2: harmonics = [1, 0.8, 0.6, 0.5, 0.4, 0.3]; decay = 0                 // organo
            case 3: harmonics = [1, 0.35, 0.2, 0.08]; decay = 3                         // chitarra
            case 4: harmonics = [1, 0.25, 0.1]; decay = 3                               // basso
            case 5, 6: harmonics = [1, 0.5, 0.35, 0.25, 0.2, 0.15]; decay = 0           // archi, ensemble
            case 7, 8, 9: harmonics = [1, 0.7, 0.5, 0.3, 0.2]; decay = 0.5              // ottoni, ance, fiati
            case 10, 11: harmonics = (1...10).map { 1 / Double($0) }; decay = 0         // synth
            default: harmonics = [1, 0.5, 0.33, 0.25, 0.2]; decay = 1
            }
            let noteLen = max(0.05, n.end - n.start)
            let release = 0.15
            let len = Int((noteLen + release) * sr)
            let amp = 0.18 * v
            for i in 0..<len {
                let t = Double(i) / sr
                var env = min(1, t / 0.005)
                if decay > 0 { env *= 0.35 + 0.65 * exp(-t * decay) }
                if t > noteLen { env *= max(0, 1 - (t - noteLen) / release) }
                var s = 0.0
                for (h, a) in harmonics.enumerated() where f * Double(h + 1) < sr / 2 {
                    s += a * sin(2 * .pi * f * Double(h + 1) * t)
                }
                add(i, amp * env * s)
            }
        }
        // normalizzazione a −1 dBFS
        var peak: Float = 1e-9
        for i in 0..<out.count { peak = max(peak, abs(out.left[i]), abs(out.right[i])) }
        let g = Float(dbToGain(-1)) / peak
        for i in 0..<out.count { out.left[i] *= g; out.right[i] *= g }
        return out
    }
}
