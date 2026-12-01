import AVFoundation
import Combine

/// Lettore multitraccia: uno AVAudioPlayerNode per stem, tutti sincronizzati,
/// con velocità e tonalità indipendenti (AVAudioUnitTimePitch), loop A-B e metronomo.
@MainActor
final class MixerEngine: ObservableObject {
    let duration: Double
    let kinds: [StemKind]

    @Published var mix: [StemKind: StemMix] { didSet { applyMix() } }
    @Published private(set) var isPlaying = false
    @Published private(set) var position: Double = 0

    /// 0,5…1,5 (velocità, senza cambiare tonalità)
    @Published var rate: Float = 1 { didSet { timePitch.rate = rate } }
    /// semitoni, −12…+12 (tonalità, senza cambiare velocità)
    @Published var semitones: Int = 0 { didSet { timePitch.pitch = Float(semitones) * 100 } }

    @Published var loopEnabled = false
    @Published var loopStart: Double?
    @Published var loopEnd: Double?

    @Published var clickEnabled = false { didSet { applyMix() } }
    @Published var clickVolume: Float = 0.8 { didSet { applyMix() } }
    @Published private(set) var clickAvailable = false

    private let engine = AVAudioEngine()
    private let submix = AVAudioMixerNode()
    private let timePitch = AVAudioUnitTimePitch()
    private var players: [(kind: StemKind, node: AVAudioPlayerNode, file: AVAudioFile)] = []
    private var click: (node: AVAudioPlayerNode, file: AVAudioFile)?
    private let format: AVAudioFormat
    private let sampleRate: Double
    private let totalFrames: AVAudioFramePosition
    private var startFrame: AVAudioFramePosition = 0
    private var generation = 0
    private var timer: Timer?
    private var configObserver: NSObjectProtocol?

    init(project: Project, folder: URL) throws {
        #if os(iOS)
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .default)
        try? session.setActive(true)
        #endif

        let stemsDir = folder.appendingPathComponent("stems", isDirectory: true)
        var loaded: [(StemKind, AVAudioPlayerNode, AVAudioFile)] = []
        for kind in project.stems {
            let file = try AVAudioFile(forReading: stemsDir.appendingPathComponent("\(kind.rawValue).caf"))
            loaded.append((kind, AVAudioPlayerNode(), file))
        }
        guard let first = loaded.first else {
            throw NSError(domain: "StemLab", code: 3, userInfo: [NSLocalizedDescriptionKey: "Nessuno stem trovato"])
        }
        format = first.2.processingFormat
        sampleRate = format.sampleRate
        totalFrames = loaded.map { $0.2.length }.max() ?? 0
        duration = Double(totalFrames) / sampleRate
        kinds = project.stems
        mix = project.mix

        engine.attach(submix)
        engine.attach(timePitch)
        for (kind, node, file) in loaded {
            engine.attach(node)
            engine.connect(node, to: submix, format: format)
            players.append((kind, node, file))
        }
        engine.connect(submix, to: timePitch, format: format)
        engine.connect(timePitch, to: engine.mainMixerNode, format: format)

        let clickURL = folder.appendingPathComponent("click.caf")
        if project.hasClick, let file = try? AVAudioFile(forReading: clickURL) {
            attachClick(file)
        }
        applyMix()
        engine.prepare()

        configObserver = NotificationCenter.default.addObserver(
            forName: .AVAudioEngineConfigurationChange, object: engine, queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.handleConfigurationChange() }
        }
    }

    private func attachClick(_ file: AVAudioFile) {
        let node = AVAudioPlayerNode()
        engine.attach(node)
        engine.connect(node, to: submix, format: format)
        click = (node, file)
        clickAvailable = true
    }

    /// Da chiamare quando la vista sparisce.
    func shutdown() {
        pause()
        timer?.invalidate()
        timer = nil
        engine.stop()
        if let configObserver { NotificationCenter.default.removeObserver(configObserver) }
        configObserver = nil
    }

    // MARK: Mix

    var anySolo: Bool { kinds.contains { mix[$0]?.solo == true } }

    func isAudible(_ kind: StemKind) -> Bool {
        let m = mix[kind] ?? StemMix()
        return anySolo ? m.solo : !m.muted
    }

    private func applyMix() {
        for p in players {
            let m = mix[p.kind] ?? StemMix()
            p.node.volume = isAudible(p.kind) ? m.volume : 0
            p.node.pan = m.pan
        }
        click?.node.volume = clickEnabled ? clickVolume : 0
    }

    func toggleSolo(_ kind: StemKind) { mix[kind, default: StemMix()].solo.toggle() }
    func toggleMute(_ kind: StemKind) { mix[kind, default: StemMix()].muted.toggle() }

    // MARK: Trasporto

    private var allNodes: [(AVAudioPlayerNode, AVAudioFile)] {
        var list = players.map { ($0.node, $0.file) }
        if let click { list.append((click.node, click.file)) }
        return list
    }

    func togglePlay() { isPlaying ? pause() : play() }

    func play() {
        guard !isPlaying, !players.isEmpty else { return }
        if !engine.isRunning {
            do { try engine.start() } catch { return }
        }
        if startFrame >= totalFrames - 1024 { startFrame = 0 }
        if loopEnabled, let a = loopStart, let b = loopEnd, b > a {
            let pos = Double(startFrame) / sampleRate
            if pos < a || pos >= b { startFrame = AVAudioFramePosition(a * sampleRate) }
        }
        generation += 1
        let gen = generation
        var isFirst = true
        for (node, file) in allNodes {
            node.stop()
            let remaining = file.length - startFrame
            guard remaining > 0 else { continue }
            if isFirst {
                node.scheduleSegment(file, startingFrame: startFrame, frameCount: AVAudioFrameCount(remaining),
                                     at: nil, completionCallbackType: .dataPlayedBack) { [weak self] _ in
                    Task { @MainActor in self?.didReachEnd(gen) }
                }
                isFirst = false
            } else {
                node.scheduleSegment(file, startingFrame: startFrame, frameCount: AVAudioFrameCount(remaining), at: nil)
            }
        }
        // Avvio simultaneo di tutti i nodi, con lo stesso istante macchina.
        let when = AVAudioTime(hostTime: mach_absolute_time() + AVAudioTime.hostTime(forSeconds: 0.05))
        for (node, _) in allNodes { node.play(at: when) }
        isPlaying = true
        startTimer()
    }

    func pause() {
        guard isPlaying else { return }
        startFrame = currentFrame()
        generation += 1
        for (node, _) in allNodes { node.stop() }
        isPlaying = false
        position = Double(startFrame) / sampleRate
        timer?.invalidate()
        timer = nil
    }

    func seek(to seconds: Double) {
        let wasPlaying = isPlaying
        if wasPlaying {
            generation += 1
            for (node, _) in allNodes { node.stop() }
            isPlaying = false
        }
        let clamped = max(0, min(duration, seconds))
        startFrame = AVAudioFramePosition(clamped * sampleRate)
        position = clamped
        if wasPlaying { play() }
    }

    func skip(_ delta: Double) { seek(to: position + delta) }

    func setLoopStart() {
        loopStart = position
        if let b = loopEnd, b <= position { loopEnd = nil }
        if loopEnd != nil { loopEnabled = true }
    }

    func setLoopEnd() {
        if let a = loopStart, position <= a { return }
        loopEnd = position
        if loopStart == nil { loopStart = 0 }
        loopEnabled = true
    }

    func clearLoop() {
        loopStart = nil
        loopEnd = nil
        loopEnabled = false
    }

    private func currentFrame() -> AVAudioFramePosition {
        guard isPlaying, let node = players.first?.node,
              let nodeTime = node.lastRenderTime,
              let playerTime = node.playerTime(forNodeTime: nodeTime) else { return startFrame }
        return min(totalFrames, startFrame + max(0, playerTime.sampleTime))
    }

    private func startTimer() {
        timer?.invalidate()
        let t = Timer(timeInterval: 1.0 / 30, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.tick() }
        }
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    private func tick() {
        guard isPlaying else { return }
        position = Double(currentFrame()) / sampleRate
        if loopEnabled, let a = loopStart, let b = loopEnd, b > a + 0.05, position >= b {
            seek(to: a)
        }
    }

    private func didReachEnd(_ gen: Int) {
        guard gen == generation, isPlaying else { return }
        if loopEnabled, let a = loopStart {
            seek(to: a)
            return
        }
        generation += 1
        for (node, _) in allNodes { node.stop() }
        isPlaying = false
        timer?.invalidate()
        timer = nil
        startFrame = 0
        position = 0
    }

    private func handleConfigurationChange() {
        let wasPlaying = isPlaying
        if wasPlaying { pause() }
        engine.prepare()
        if wasPlaying { play() }
    }

    /// Sostituisce la traccia clic (dopo una modifica di BPM).
    func reloadClick(from url: URL) {
        let wasPlaying = isPlaying
        if wasPlaying { pause() }
        if let click {
            click.node.stop()
            engine.detach(click.node)
            self.click = nil
        }
        if let file = try? AVAudioFile(forReading: url) {
            attachClick(file)
        }
        applyMix()
        if wasPlaying { play() }
    }
}
