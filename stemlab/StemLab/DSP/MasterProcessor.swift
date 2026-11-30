import Foundation

/// Carattere della dinamica del master.
enum MasterPunch: String, Codable, CaseIterable, Identifiable {
    case open, balanced, punchy, dense
    var id: String { rawValue }
    var title: String {
        switch self {
        case .open: return "Aperto"
        case .balanced: return "Bilanciato"
        case .punchy: return "Incisivo"
        case .dense: return "Denso"
        }
    }
    /// attacco e rilascio del compressore (s), moltiplicatore del rapporto
    var attack: Double { [0.03, 0.012, 0.025, 0.004][MasterPunch.allCases.firstIndex(of: self)!] }
    var release: Double { [0.25, 0.15, 0.10, 0.08][MasterPunch.allCases.firstIndex(of: self)!] }
    var ratioScale: Double { [0.7, 1, 1.1, 1.4][MasterPunch.allCases.firstIndex(of: self)!] }
}

/// Impostazioni del mastering.
struct MasterSettings: Codable, Equatable {
    var targetLUFS: Double = -14
    var ceilingDB: Double = -1
    var bassDB: Double = 0        // peso dei bassi, shelf 100 Hz
    var presenceDB: Double = 0    // chiarezza del mix, campana 3 kHz
    var airDB: Double = 0         // aria, shelf 12 kHz
    var width: Double = 1         // 0 = mono, 1 = originale, 2 = molto ampio
    var monoBass = true           // laterale filtrato sotto 120 Hz
    var compression: Double = 0.3 // intensità del mastering 0…1
    var warmthDB: Double = 0      // calore, campana 250 Hz
    var lowMidCleanDB: Double = 0 // pulizia dei medio-bassi (taglio a 350 Hz, valori positivi = più pulizia)
    var harshnessDB: Double = 0   // controllo asprezza (taglio a 7 kHz)
    var vocalFocusDB: Double = 0  // focus vocale (solo sul centro, 2,5 kHz)
    var bassWidth: Double = 0     // ampiezza dei bassi quando sono «in mono» (0 = mono)
    var punch: MasterPunch = .balanced
    var recovery: Double = 0.5    // rilascio del limiter 0 (rapido) … 1 (lento)

    init(targetLUFS: Double = -14, ceilingDB: Double = -1, bassDB: Double = 0, presenceDB: Double = 0, airDB: Double = 0,
         width: Double = 1, monoBass: Bool = true, compression: Double = 0.3, warmthDB: Double = 0, lowMidCleanDB: Double = 0,
         harshnessDB: Double = 0, vocalFocusDB: Double = 0, bassWidth: Double = 0, punch: MasterPunch = .balanced, recovery: Double = 0.5) {
        self.targetLUFS = targetLUFS; self.ceilingDB = ceilingDB; self.bassDB = bassDB; self.presenceDB = presenceDB
        self.airDB = airDB; self.width = width; self.monoBass = monoBass; self.compression = compression
        self.warmthDB = warmthDB; self.lowMidCleanDB = lowMidCleanDB; self.harshnessDB = harshnessDB
        self.vocalFocusDB = vocalFocusDB; self.bassWidth = bassWidth; self.punch = punch; self.recovery = recovery
    }

    // Decodifica tollerante: i campi aggiunti nelle versioni successive hanno un valore predefinito.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = MasterSettings()
        targetLUFS = try c.decodeIfPresent(Double.self, forKey: .targetLUFS) ?? d.targetLUFS
        ceilingDB = try c.decodeIfPresent(Double.self, forKey: .ceilingDB) ?? d.ceilingDB
        bassDB = try c.decodeIfPresent(Double.self, forKey: .bassDB) ?? 0
        presenceDB = try c.decodeIfPresent(Double.self, forKey: .presenceDB) ?? 0
        airDB = try c.decodeIfPresent(Double.self, forKey: .airDB) ?? 0
        width = try c.decodeIfPresent(Double.self, forKey: .width) ?? 1
        monoBass = try c.decodeIfPresent(Bool.self, forKey: .monoBass) ?? true
        compression = try c.decodeIfPresent(Double.self, forKey: .compression) ?? 0.3
        warmthDB = try c.decodeIfPresent(Double.self, forKey: .warmthDB) ?? 0
        lowMidCleanDB = try c.decodeIfPresent(Double.self, forKey: .lowMidCleanDB) ?? 0
        harshnessDB = try c.decodeIfPresent(Double.self, forKey: .harshnessDB) ?? 0
        vocalFocusDB = try c.decodeIfPresent(Double.self, forKey: .vocalFocusDB) ?? 0
        bassWidth = try c.decodeIfPresent(Double.self, forKey: .bassWidth) ?? 0
        punch = try c.decodeIfPresent(MasterPunch.self, forKey: .punch) ?? .balanced
        recovery = try c.decodeIfPresent(Double.self, forKey: .recovery) ?? 0.5
    }

    /// Le tre versioni master, come punto di partenza.
    enum Version: String, Codable, CaseIterable, Identifiable {
        case open, modern, impact
        var id: String { rawValue }
        var title: String { rawValue.capitalized }
        var detail: String {
            switch self {
            case .open: return "Più profondità, più respiro e meno pressione di loudness."
            case .modern: return "La scelta di default: rifinitura, equilibrio e un suono moderno che funziona su sistemi diversi."
            case .impact: return "L'opzione più densa per più punch, mordente ed energia."
            }
        }
        var colorHex: UInt32 {
            switch self {
            case .open: return 0xB07CFF
            case .modern: return 0xF6C453
            case .impact: return 0xFF4D5E
            }
        }
        var settings: MasterSettings {
            switch self {
            case .open:
                return MasterSettings(targetLUFS: -12.5, ceilingDB: -1, airDB: 1, width: 1.08, compression: 0.2,
                                      harshnessDB: 0.5, punch: .open, recovery: 0.7)
            case .modern:
                return MasterSettings(targetLUFS: -10.5, ceilingDB: -1, bassDB: 0.5, presenceDB: 0.5, airDB: 1, width: 1.03,
                                      compression: 0.4, lowMidCleanDB: 0.5, harshnessDB: 0.5, punch: .balanced, recovery: 0.5)
            case .impact:
                return MasterSettings(targetLUFS: -9, ceilingDB: -0.8, bassDB: 1.5, presenceDB: 1, airDB: 1, width: 1.05,
                                      compression: 0.65, lowMidCleanDB: 1, harshnessDB: 1, punch: .dense, recovery: 0.35)
            }
        }
    }

    struct LoudnessTarget: Identifiable {
        let name: String
        let value: Double
        let ceiling: Double
        var id: String { name }
    }

    static let loudnessTargets: [LoudnessTarget] = [
        .init(name: "Bilanciato", value: -11.2, ceiling: -1),
        .init(name: "Streaming sicuro", value: -14, ceiling: -1),
        .init(name: "Streaming forte", value: -10.5, ceiling: -1.5),
        .init(name: "Apple Music", value: -16, ceiling: -1),
        .init(name: "Club / DJ", value: -8, ceiling: -0.75),
    ]
}

/// Catena di mastering campione per campione: EQ → M/S (ampiezza, bassi mono) → compressore → guadagno → limiter.
/// La stessa classe serve per l'ascolto in tempo reale e per l'esportazione: quello che senti è quello che esporti.
final class MasterProcessor {
    let sr: Double
    private var bass = Biquad(), presence = Biquad(), air = Biquad(), sideHP = Biquad()
    private var warmth = Biquad(), lowMid = Biquad(), harsh = Biquad(), focus = Biquad()
    private var bassWidth = 0.0
    private var settings = MasterSettings()
    private var makeup = 1.0
    private var inputLUFS = -20.0
    private var curMin = 1.0
    private var width = 1.0
    private var monoBass = true

    // compressore
    private var compEnv = 0.0
    private var compGain = 1.0
    private var threshold = -20.0
    private var ratio = 2.0
    private let detCoef: Double
    private var attCoef: Double, relCoef: Double

    // limiter con anticipo
    private let lookahead: Int
    private static let tpDelay = 16 // ritardo del rilevatore di picchi tra i campioni
    private var delayL: [Double], delayR: [Double], targets: [Double]
    private var box: [Double]
    private var boxSum: Double
    private var bPos = 0, tPos = 0
    private var histL: [Double], histR: [Double]
    private let tpCoeffs: [Double] = TruePeakDetector.coeffs.flatMap { $0 }
    private var hPos = 0
    private var dPos = 0
    private var limGain = 1.0
    private var limRel: Double
    private var ceiling = 0.89
    var limiterEnabled = true

    /// Guadagno di riduzione attuale (per l'indicatore).
    private(set) var gainReductionDB = 0.0

    init(sampleRate: Double) {
        sr = sampleRate
        detCoef = exp(-1 / (0.03 * sampleRate))
        attCoef = exp(-1 / (0.01 * sampleRate))
        relCoef = exp(-1 / (0.15 * sampleRate))
        lookahead = Int(0.003 * sampleRate)
        delayL = [Double](repeating: 0, count: lookahead + Self.tpDelay + 1)
        delayR = [Double](repeating: 0, count: lookahead + Self.tpDelay + 1)
        targets = [Double](repeating: 1, count: lookahead + 1)
        box = [Double](repeating: 1, count: lookahead)
        boxSum = Double(lookahead)
        histL = [Double](repeating: 0, count: TruePeakDetector.taps)
        histR = [Double](repeating: 0, count: TruePeakDetector.taps)
        limRel = 1 - exp(-1 / (0.08 * sampleRate))
        sideHP = .highPass(120, sr: sampleRate)
    }

    /// `inputLUFS`: loudness del brano originale (serve per posizionare la soglia del compressore).
    func configure(_ s: MasterSettings, inputLUFS: Double, makeupDB: Double) {
        settings = s
        self.inputLUFS = inputLUFS
        bass.setCoefficients(.lowShelf(100, gainDB: s.bassDB, sr: sr))
        presence.setCoefficients(.peaking(3_000, q: 0.8, gainDB: s.presenceDB, sr: sr))
        air.setCoefficients(.highShelf(12_000, gainDB: s.airDB, sr: sr))
        warmth.setCoefficients(.peaking(250, q: 0.7, gainDB: s.warmthDB, sr: sr))
        lowMid.setCoefficients(.peaking(350, q: 1.0, gainDB: -s.lowMidCleanDB, sr: sr))
        harsh.setCoefficients(.peaking(7_000, q: 1.2, gainDB: -s.harshnessDB, sr: sr))
        focus.setCoefficients(.peaking(2_500, q: 1.0, gainDB: s.vocalFocusDB, sr: sr))
        bassWidth = s.bassWidth
        attCoef = exp(-1 / (s.punch.attack * sr))
        relCoef = exp(-1 / (s.punch.release * sr))
        limRel = 1 - exp(-1 / ((0.03 + 0.2 * s.recovery) * sr))
        width = s.width
        monoBass = s.monoBass
        threshold = inputLUFS + 8 - 12 * s.compression
        ratio = 1 + 3 * s.compression * s.punch.ratioScale
        makeup = dbToGain(makeupDB)
        ceiling = dbToGain(s.ceilingDB) * 0.98
    }

    func reset() {
        bass = Biquad(); presence = Biquad(); air = Biquad(); sideHP = .highPass(120, sr: sr)
        warmth = Biquad(); lowMid = Biquad(); harsh = Biquad(); focus = Biquad()
        compEnv = 0; compGain = 1; limGain = 1; dPos = 0; curMin = 1; bPos = 0; tPos = 0; hPos = 0
        for i in delayL.indices { delayL[i] = 0; delayR[i] = 0 }
        for i in targets.indices { targets[i] = 1 }
        for i in box.indices { box[i] = 1 }
        boxSum = Double(lookahead)
        for i in histL.indices { histL[i] = 0; histR[i] = 0 }
        configure(settings, inputLUFS: inputLUFS, makeupDB: gainToDB(makeup))
    }

    /// Ritardo introdotto dal limiter, in campioni.
    var latency: Int { limiterEnabled ? lookahead + Self.tpDelay : 0 }

    @inline(__always) func process(_ l: inout Float, _ r: inout Float) {
        var x = bass.left(Double(l)), y = bass.right(Double(r))
        x = presence.left(x); y = presence.right(y)
        x = air.left(x); y = air.right(y)
        x = warmth.left(x); y = warmth.right(y)
        x = lowMid.left(x); y = lowMid.right(y)
        x = harsh.left(x); y = harsh.right(y)

        // M/S
        var m = (x + y) * 0.5
        var s = (x - y) * 0.5
        if monoBass {
            let h = sideHP.left(s)
            s = h + bassWidth * (s - h)
        }
        m = focus.left(m)
        s *= width
        x = m + s; y = m - s

        // compressore RMS
        let p = (x * x + y * y) * 0.5
        compEnv = detCoef * compEnv + (1 - detCoef) * p
        let level = 10 * log10(compEnv + 1e-12)
        var target = 1.0
        if level > threshold && ratio > 1 {
            let reduced = threshold + (level - threshold) / ratio
            target = dbToGain(reduced - level)
        }
        let c = target < compGain ? attCoef : relCoef
        compGain = c * compGain + (1 - c) * target

        x *= compGain * makeup
        y *= compGain * makeup

        guard limiterEnabled else {
            l = Float(x); r = Float(y)
            gainReductionDB = gainToDB(compGain)
            return
        }

        // Limiter true peak: stima dei picchi tra i campioni (×4), minimo sulla finestra di anticipo,
        // media mobile (che garantisce di non superare il ceiling) e rilascio morbido.
        let taps = TruePeakDetector.taps
        histL[hPos] = x
        histR[hPos] = y
        hPos = (hPos + 1) % taps
        var peak = max(abs(x), abs(y))
        for ph in 0..<TruePeakDetector.phases {
            let base = ph * taps
            var al = 0.0, ar = 0.0
            var idx = hPos
            for k in 0..<taps {
                let c = tpCoeffs[base + k]
                al += c * histL[idx]
                ar += c * histR[idx]
                idx += 1
                if idx == taps { idx = 0 }
            }
            peak = max(peak, abs(al), abs(ar))
        }
        let need = peak > ceiling ? ceiling / peak : 1
        delayL[dPos] = x
        delayR[dPos] = y
        dPos = (dPos + 1) % delayL.count
        let leaving = targets[tPos]
        targets[tPos] = need
        tPos = (tPos + 1) % targets.count
        if need <= curMin {
            curMin = need
        } else if leaving <= curMin {
            curMin = 1
            for t in targets where t < curMin { curMin = t }
        }
        boxSum += curMin - box[bPos]
        box[bPos] = curMin
        bPos = (bPos + 1) % box.count
        let avg = boxSum / Double(box.count)
        limGain = avg < limGain ? avg : limGain + (avg - limGain) * limRel
        let outL = delayL[dPos] * limGain, outR = delayR[dPos] * limGain
        let hard = dbToGain(settings.ceilingDB)
        l = Float(max(-hard, min(hard, outL)))
        r = Float(max(-hard, min(hard, outR)))
        gainReductionDB = gainToDB(compGain * limGain)
    }

    /// Elabora un intero brano (fuori dal tempo reale), compensando il ritardo del limiter.
    func render(_ input: StereoAudio, progress: ((Double) -> Void)? = nil) throws -> StereoAudio {
        reset()
        let out = StereoAudio(count: input.count, sampleRate: input.sampleRate)
        let lat = latency
        var w = -lat
        for i in 0..<(input.count + lat) {
            var l: Float = i < input.count ? input.left[i] : 0
            var r: Float = i < input.count ? input.right[i] : 0
            process(&l, &r)
            if w >= 0 {
                out.left[w] = l
                out.right[w] = r
            }
            w += 1
            if i % 441_000 == 0 {
                try Task.checkCancellation()
                progress?(Double(i) / Double(input.count))
            }
        }
        return out
    }

    /// Calcola il guadagno che porta il master alla loudness richiesta (due passaggi, il secondo con il limiter).
    static func solveMakeup(_ input: StereoAudio, settings: MasterSettings, inputLUFS: Double) throws -> Double {
        // Analisi veloce su un estratto (max 90 s dalla parte centrale) per restare reattivi.
        let maxFrames = Int(90 * input.sampleRate)
        let source: StereoAudio
        if input.count > maxFrames {
            source = StereoAudio(count: maxFrames, sampleRate: input.sampleRate)
            let start = (input.count - maxFrames) / 2
            source.left.update(from: input.left + start, count: maxFrames)
            source.right.update(from: input.right + start, count: maxFrames)
        } else {
            source = input
        }
        let proc = MasterProcessor(sampleRate: input.sampleRate)
        proc.limiterEnabled = false
        proc.configure(settings, inputLUFS: inputLUFS, makeupDB: 0)
        let pre = try proc.render(source).measure(truePeak: false).integrated
        var makeup = settings.targetLUFS - pre
        proc.limiterEnabled = true
        for _ in 0..<2 {
            proc.configure(settings, inputLUFS: inputLUFS, makeupDB: makeup)
            let got = try proc.render(source).measure(truePeak: false).integrated
            let delta = settings.targetLUFS - got
            if abs(delta) < 0.1 { break }
            makeup += delta
        }
        return max(-30, min(30, makeup))
    }
}

/// Analisi di un brano di riferimento per il "mastering con riferimento".
enum ReferenceMatch {
    struct Profile {
        var lufs: Double
        var low: Double, presence: Double, air: Double   // dB rispetto ai medi
        var sideRatio: Double
    }

    static func profile(_ audio: StereoAudio) -> Profile {
        let lufs = audio.measure(truePeak: false).integrated
        let n = 4096, hop = 8192
        let fft = RealFFT(n: n)
        let w = RealFFT.hann(n)
        let bins = n / 2 + 1
        var buf = [Float](repeating: 0, count: n)
        var re = [Float](repeating: 0, count: bins), im = [Float](repeating: 0, count: bins)
        var spectrum = [Double](repeating: 0, count: bins)
        var mid = 0.0, side = 0.0
        var off = 0
        while off + n <= audio.count {
            for i in 0..<n {
                let a = audio.left[off + i], b = audio.right[off + i]
                buf[i] = (a + b) * 0.5 * w[i]
                mid += Double((a + b) * (a + b))
                side += Double((a - b) * (a - b))
            }
            buf.withUnsafeBufferPointer { bp in
                re.withUnsafeMutableBufferPointer { rp in
                    im.withUnsafeMutableBufferPointer { ip in fft.forward(bp.baseAddress!, re: rp.baseAddress!, im: ip.baseAddress!) }
                }
            }
            for k in 0..<bins { spectrum[k] += Double(re[k] * re[k] + im[k] * im[k]) }
            off += hop
        }
        func band(_ lo: Double, _ hi: Double) -> Double {
            let k0 = Int(lo * Double(n) / audio.sampleRate), k1 = min(bins - 1, Int(hi * Double(n) / audio.sampleRate))
            guard k1 > k0 else { return 1e-12 }
            return spectrum[k0...k1].reduce(0, +) / Double(k1 - k0 + 1)
        }
        let m = band(500, 2_000)
        return Profile(lufs: lufs,
                       low: 10 * log10(band(40, 150) / m + 1e-12),
                       presence: 10 * log10(band(2_000, 5_000) / m + 1e-12),
                       air: 10 * log10(band(10_000, 16_000) / m + 1e-12),
                       sideRatio: side / max(mid, 1e-12))
    }

    /// Impostazioni che avvicinano `input` al riferimento.
    static func settings(input: Profile, reference: Profile, base: MasterSettings) -> MasterSettings {
        var s = base
        func clamp(_ v: Double, _ r: Double) -> Double { max(-r, min(r, v)) }
        s.bassDB = clamp(reference.low - input.low, 6)
        s.presenceDB = clamp(reference.presence - input.presence, 5)
        s.airDB = clamp(reference.air - input.air, 6)
        if input.sideRatio > 1e-4 {
            s.width = max(0.6, min(1.6, sqrt(reference.sideRatio / input.sideRatio)))
        }
        s.targetLUFS = max(-18, min(-7, reference.lufs.rounded()))
        return s
    }
}
