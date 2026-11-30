import Foundation

/// Filtro biquadratico stereo (formule RBJ, forma trasposta diretta II).
struct Biquad {
    var b0 = 1.0, b1 = 0.0, b2 = 0.0, a1 = 0.0, a2 = 0.0
    private var z1 = (0.0, 0.0), z2 = (0.0, 0.0)

    @inline(__always) mutating func left(_ x: Double) -> Double {
        let y = b0 * x + z1.0
        z1.0 = b1 * x - a1 * y + z2.0
        z2.0 = b2 * x - a2 * y
        return y
    }

    @inline(__always) mutating func right(_ x: Double) -> Double {
        let y = b0 * x + z1.1
        z1.1 = b1 * x - a1 * y + z2.1
        z2.1 = b2 * x - a2 * y
        return y
    }

    /// Mantiene lo stato e cambia solo i coefficienti (nessun click quando si muove un cursore).
    mutating func setCoefficients(_ o: Biquad) {
        b0 = o.b0; b1 = o.b1; b2 = o.b2; a1 = o.a1; a2 = o.a2
    }

    private static func make(_ b0: Double, _ b1: Double, _ b2: Double, _ a0: Double, _ a1: Double, _ a2: Double) -> Biquad {
        var q = Biquad()
        q.b0 = b0 / a0; q.b1 = b1 / a0; q.b2 = b2 / a0; q.a1 = a1 / a0; q.a2 = a2 / a0
        return q
    }

    static func peaking(_ f: Double, q: Double, gainDB: Double, sr: Double) -> Biquad {
        let A = pow(10, gainDB / 40), w = 2 * .pi * f / sr, c = cos(w), alpha = sin(w) / (2 * q)
        return make(1 + alpha * A, -2 * c, 1 - alpha * A, 1 + alpha / A, -2 * c, 1 - alpha / A)
    }

    static func lowShelf(_ f: Double, gainDB: Double, sr: Double, q: Double = 0.7071) -> Biquad {
        let A = pow(10, gainDB / 40), w = 2 * .pi * f / sr, c = cos(w), alpha = sin(w) / (2 * q), s = 2 * sqrt(A) * alpha
        return make(A * ((A + 1) - (A - 1) * c + s), 2 * A * ((A - 1) - (A + 1) * c), A * ((A + 1) - (A - 1) * c - s),
                    (A + 1) + (A - 1) * c + s, -2 * ((A - 1) + (A + 1) * c), (A + 1) + (A - 1) * c - s)
    }

    static func highShelf(_ f: Double, gainDB: Double, sr: Double, q: Double = 0.7071) -> Biquad {
        let A = pow(10, gainDB / 40), w = 2 * .pi * f / sr, c = cos(w), alpha = sin(w) / (2 * q), s = 2 * sqrt(A) * alpha
        return make(A * ((A + 1) + (A - 1) * c + s), -2 * A * ((A - 1) + (A + 1) * c), A * ((A + 1) + (A - 1) * c - s),
                    (A + 1) - (A - 1) * c + s, 2 * ((A - 1) - (A + 1) * c), (A + 1) - (A - 1) * c - s)
    }

    static func highPass(_ f: Double, q: Double = 0.7071, sr: Double) -> Biquad {
        let w = 2 * .pi * f / sr, c = cos(w), alpha = sin(w) / (2 * q)
        return make((1 + c) / 2, -(1 + c), (1 + c) / 2, 1 + alpha, -2 * c, 1 - alpha)
    }

    static func lowPass(_ f: Double, q: Double = 0.7071, sr: Double) -> Biquad {
        let w = 2 * .pi * f / sr, c = cos(w), alpha = sin(w) / (2 * q)
        return make((1 - c) / 2, 1 - c, (1 - c) / 2, 1 + alpha, -2 * c, 1 - alpha)
    }
}

@inline(__always) func dbToGain(_ db: Double) -> Double { pow(10, db / 20) }
@inline(__always) func gainToDB(_ g: Double) -> Double { 20 * log10(max(g, 1e-12)) }
