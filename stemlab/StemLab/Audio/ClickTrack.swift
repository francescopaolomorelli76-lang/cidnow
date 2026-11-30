import AVFoundation

/// Genera la traccia del metronomo allineata ai battiti del brano.
enum ClickTrack {
    static func write(to url: URL, duration: Double, bpm: Double, offset: Double,
                      beatsPerBar: Int = 4, settings: [String: Any] = AudioIO.storageSettings) throws {
        let sr = AudioIO.sampleRate
        let total = Int(duration * sr)
        let period = 60 / bpm
        let writer = try AudioIO.makeWriter(url, settings: settings)

        func click(accent: Bool) -> [Float] {
            let len = Int(0.035 * sr)
            let freq: Float = accent ? 1_760 : 1_175
            let amp: Float = accent ? 0.9 : 0.6
            return (0..<len).map { i in
                let t = Float(i) / Float(sr)
                return amp * sin(2 * .pi * freq * t) * exp(-t * 120)
            }
        }
        let accentClick = click(accent: true)
        let normalClick = click(accent: false)

        // Indice del primo battito (anche prima dell'offset, se cade dopo 0).
        var firstBeat = offset
        var beatIndex = 0
        while firstBeat - period >= 0 { firstBeat -= period; beatIndex -= 1 }
        let indexAtFirst = beatIndex

        let chunk = Int(sr)
        var start = 0
        while start < total {
            let count = min(chunk, total - start)
            guard let buffer = AVAudioPCMBuffer(pcmFormat: AudioIO.workingFormat, frameCapacity: AVAudioFrameCount(count)) else {
                throw AudioIOError.cannotCreateBuffer
            }
            buffer.frameLength = AVAudioFrameCount(count)
            let l = buffer.floatChannelData![0], r = buffer.floatChannelData![1]
            for i in 0..<count { l[i] = 0; r[i] = 0 }
            // Battiti che toccano questo pezzo.
            let chunkStart = Double(start) / sr
            var b = max(0, Int(((chunkStart - firstBeat - 0.05) / period).rounded(.down)))
            while true {
                let t = firstBeat + Double(b) * period
                let pos = Int((t * sr).rounded())
                if pos >= start + count { break }
                let idx = indexAtFirst + b
                let accent = ((idx % beatsPerBar) + beatsPerBar) % beatsPerBar == 0
                let samples = accent ? accentClick : normalClick
                for j in 0..<samples.count {
                    let p = pos + j - start
                    if p >= 0 && p < count {
                        l[p] += samples[j]
                        r[p] += samples[j]
                    }
                }
                b += 1
            }
            try writer.write(from: buffer)
            start += count
        }
    }
}
