import Accelerate

/// FFT reale di lunghezza potenza di 2 basata su vDSP.
/// `forward` produce n/2+1 bin (convenzione vDSP: valori ×2 rispetto alla DFT matematica);
/// `inverse(forward(x)) == x`.
final class RealFFT {
    let n: Int
    let half: Int
    private let log2n: vDSP_Length
    private let setup: FFTSetup
    private let realp: UnsafeMutablePointer<Float>
    private let imagp: UnsafeMutablePointer<Float>

    init(n: Int) {
        precondition(n > 1 && n & (n - 1) == 0, "n deve essere una potenza di 2")
        self.n = n
        self.half = n / 2
        self.log2n = vDSP_Length(n.trailingZeroBitCount)
        guard let s = vDSP_create_fftsetup(log2n, FFTRadix(kFFTRadix2)) else {
            fatalError("Impossibile creare la FFT")
        }
        setup = s
        realp = .allocate(capacity: n / 2)
        imagp = .allocate(capacity: n / 2)
        realp.initialize(repeating: 0, count: n / 2)
        imagp.initialize(repeating: 0, count: n / 2)
    }

    deinit {
        vDSP_destroy_fftsetup(setup)
        realp.deallocate()
        imagp.deallocate()
    }

    /// `input`: n campioni. `re`/`im`: n/2+1 valori ciascuno.
    func forward(_ input: UnsafePointer<Float>, re: UnsafeMutablePointer<Float>, im: UnsafeMutablePointer<Float>) {
        var split = DSPSplitComplex(realp: realp, imagp: imagp)
        input.withMemoryRebound(to: DSPComplex.self, capacity: half) { ptr in
            vDSP_ctoz(ptr, 2, &split, 1, vDSP_Length(half))
        }
        vDSP_fft_zrip(setup, &split, 1, log2n, FFTDirection(kFFTDirection_Forward))
        re[0] = realp[0]
        im[0] = 0
        re[half] = imagp[0]
        im[half] = 0
        for k in 1..<half {
            re[k] = realp[k]
            im[k] = imagp[k]
        }
    }

    /// Inversa: da n/2+1 bin a n campioni (scalata in modo che inverse(forward(x)) == x).
    func inverse(re: UnsafePointer<Float>, im: UnsafePointer<Float>, output: UnsafeMutablePointer<Float>) {
        realp[0] = re[0]
        imagp[0] = re[half]
        for k in 1..<half {
            realp[k] = re[k]
            imagp[k] = im[k]
        }
        var split = DSPSplitComplex(realp: realp, imagp: imagp)
        vDSP_fft_zrip(setup, &split, 1, log2n, FFTDirection(kFFTDirection_Inverse))
        output.withMemoryRebound(to: DSPComplex.self, capacity: half) { ptr in
            vDSP_ztoc(&split, 1, ptr, 2, vDSP_Length(half))
        }
        var scale = 1 / Float(2 * n)
        vDSP_vsmul(output, 1, &scale, output, 1, vDSP_Length(n))
    }

    /// Finestra di Hann periodica.
    static func hann(_ n: Int) -> [Float] {
        (0..<n).map { 0.5 - 0.5 * cos(2 * Float.pi * Float($0) / Float(n)) }
    }
}
