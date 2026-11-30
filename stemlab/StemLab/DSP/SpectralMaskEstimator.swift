import Foundation

/// Separazione "classica" senza rete neurale, interamente sul dispositivo:
/// - armonico/percussivo (HPSS) con filtri mediani nel tempo e in frequenza;
/// - voce = parte armonica, centrata nell'immagine stereo, nella banda vocale;
/// - basso = parte armonica sotto ~250 Hz;
/// - batteria = parte percussiva;
/// - altro = tutto il resto.
/// Le maschere sommano a 1, quindi gli stem rimessi insieme restituiscono il brano originale.
final class SpectralMaskEstimator: MaskEstimator {
    let mode: SeparationSettings.Mode
    let focus: Float

    init(mode: SeparationSettings.Mode, vocalFocus: Double) {
        self.mode = mode
        self.focus = Float(min(1, max(0, vocalFocus)))
    }

    var stems: [StemKind] {
        mode == .four ? [.vocals, .drums, .bass, .other] : [.vocals, .instrumental]
    }

    func estimateMasks(_ s: StereoSpectrogram) throws -> StemMasks {
        let F = s.frames, B = s.bins, n = F * B
        var mag = [Float](repeating: 0, count: n)
        var sim = [Float](repeating: 0, count: n)
        for i in 0..<n {
            let lr = s.lRe[i], li = s.lIm[i], rr = s.rRe[i], ri = s.rIm[i]
            let pl = lr * lr + li * li
            let pr = rr * rr + ri * ri
            mag[i] = (pl.squareRoot() + pr.squareRoot()) * 0.5
            let c = 2 * (lr * rr + li * ri) / (pl + pr + 1e-12)
            sim[i] = max(0, c)
        }
        try Task.checkCancellation()

        // Mediana nel tempo → componente armonica; in frequenza → componente percussiva.
        let harmonic = Self.median(mag, count: F, stride: B, lines: B, lineStride: 1, radius: 8)
        try Task.checkCancellation()
        let percussive = Self.median(mag, count: F == 0 ? 0 : B, stride: 1, lines: F, lineStride: B, radius: 8)
        try Task.checkCancellation()
        // Leggera media nel tempo dell'indice di "centralità" per ridurre gli artefatti.
        let center = Self.boxTime(sim, frames: F, bins: B, radius: 2)

        let threshold = 0.85 - 0.3 * focus // focus 0.5 → 0.70
        var band = [Float](repeating: 0, count: B)
        var low = [Float](repeating: 0, count: B)
        for k in 0..<B {
            let f = s.frequency(ofBin: k)
            band[k] = Self.ramp(f, 120, 280) * (1 - Self.ramp(f, 8_000, 12_000))
            low[k] = 1 - Self.ramp(f, 160, 320)
        }

        let count = mode == .four ? 4 : 2
        var masks = Array(repeating: [Float](repeating: 0, count: n), count: count)
        for f in 0..<F {
            let base = f * B
            for k in 0..<B {
                let i = base + k
                let h = harmonic[i], p = percussive[i]
                let h2 = h * h, p2 = p * p
                let mH: Float = (h2 + p2) > 1e-20 ? h2 / (h2 + p2) : 0.5
                var c = min(1, max(0, (center[i] - threshold) / (0.95 - threshold)))
                c *= c
                let mV = mH * c * band[k]
                if mode == .four {
                    let mB = (mH - mV) * low[k]
                    let mD = 1 - mH
                    masks[0][i] = mV
                    masks[1][i] = mD
                    masks[2][i] = mB
                    masks[3][i] = max(0, 1 - mV - mD - mB)
                } else {
                    masks[0][i] = mV
                    masks[1][i] = 1 - mV
                }
            }
        }
        return StemMasks(left: masks, right: nil)
    }

    static func ramp(_ x: Float, _ a: Float, _ b: Float) -> Float {
        min(1, max(0, (x - a) / (b - a)))
    }

    /// Filtro mediano 1D applicato a `lines` linee indipendenti di `count` elementi.
    static func median(_ x: [Float], count: Int, stride: Int, lines: Int, lineStride: Int, radius: Int) -> [Float] {
        var out = [Float](repeating: 0, count: x.count)
        guard count > 0, lines > 0 else { return out }
        var line = [Float](repeating: 0, count: count)
        var win = [Float](repeating: 0, count: 2 * radius + 1)
        x.withUnsafeBufferPointer { xp in
            out.withUnsafeMutableBufferPointer { op in
                line.withUnsafeMutableBufferPointer { lp in
                    win.withUnsafeMutableBufferPointer { wp in
                        for l in 0..<lines {
                            let base = l * lineStride
                            for j in 0..<count { lp[j] = xp[base + j * stride] }
                            for j in 0..<count {
                                let lo = max(0, j - radius), hi = min(count - 1, j + radius)
                                var m = 0
                                for t in lo...hi {
                                    // inserimento ordinato
                                    let v = lp[t]
                                    var q = m
                                    while q > 0 && wp[q - 1] > v {
                                        wp[q] = wp[q - 1]
                                        q -= 1
                                    }
                                    wp[q] = v
                                    m += 1
                                }
                                op[base + j * stride] = wp[m / 2]
                            }
                        }
                    }
                }
            }
        }
        return out
    }

    /// Media mobile lungo il tempo.
    static func boxTime(_ x: [Float], frames: Int, bins: Int, radius: Int) -> [Float] {
        var out = [Float](repeating: 0, count: x.count)
        for f in 0..<frames {
            let lo = max(0, f - radius), hi = min(frames - 1, f + radius)
            let inv = 1 / Float(hi - lo + 1)
            let base = f * bins
            for g in lo...hi {
                let gb = g * bins
                for k in 0..<bins { out[base + k] += x[gb + k] }
            }
            for k in 0..<bins { out[base + k] *= inv }
        }
        return out
    }
}
