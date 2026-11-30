import Foundation
import Observation

@MainActor
@Observable
final class MasteringSession {
    private(set) var title: String?
    private(set) var audio: StereoAudio?
    private(set) var player: MasterPlayer?
    private(set) var inputReport: LoudnessReport?
    private(set) var loading = false
    private(set) var computing = false
    private(set) var makeupDB: Double = 0
    var error: String?

    var settings: MasterSettings {
        didSet {
            guard settings != oldValue else { return }
            save()
            scheduleRecompute()
        }
    }
    var matchLoudness = true { didSet { updateBypassGain() } }
    private(set) var referenceName: String?
    @ObservationIgnored private var inputProfile: ReferenceMatch.Profile?
    @ObservationIgnored private var recomputeTask: Task<Void, Never>?

    // esportazione
    private(set) var exporting = false
    private(set) var exportProgress: Double = 0
    private(set) var exported: (url: URL, report: LoudnessReport)?

    init() {
        if let data = UserDefaults.standard.data(forKey: "masterSettings"),
           let s = try? JSONDecoder().decode(MasterSettings.self, from: data) {
            settings = s
        } else {
            settings = MasterSettings.styles[0].settings
        }
    }

    private func save() {
        if let data = try? JSONEncoder().encode(settings) { UserDefaults.standard.set(data, forKey: "masterSettings") }
    }

    func load(_ url: URL) {
        player?.shutdown()
        player = nil
        audio = nil
        exported = nil
        referenceName = nil
        loading = true
        error = nil
        Task {
            do {
                let (audio, info, report, profile) = try await Task.detached(priority: .userInitiated) {
                    let scoped = url.startAccessingSecurityScopedResource()
                    defer { if scoped { url.stopAccessingSecurityScopedResource() } }
                    let tmp = FileManager.default.temporaryDirectory.appendingPathComponent("master-\(UUID().uuidString).caf")
                    defer { try? FileManager.default.removeItem(at: tmp) }
                    let info = try await AudioIO.decode(url, to: tmp) { _ in }
                    let audio = try StereoAudio.load(tmp)
                    let report = audio.measure()
                    let profile = ReferenceMatch.profile(audio)
                    return (audio, info, report, profile)
                }.value
                self.audio = audio
                self.title = info.title
                self.inputReport = report
                self.inputProfile = profile
                self.player = MasterPlayer(audio: audio)
                self.loading = false
                scheduleRecompute(immediate: true)
            } catch {
                self.loading = false
                self.error = error.localizedDescription
            }
        }
    }

    func close() {
        player?.shutdown()
        player = nil
        audio = nil
        title = nil
        inputReport = nil
        exported = nil
    }

    func loadReference(_ url: URL) {
        guard let inputProfile else { return }
        computing = true
        Task {
            do {
                let ref = try await Task.detached(priority: .userInitiated) {
                    let scoped = url.startAccessingSecurityScopedResource()
                    defer { if scoped { url.stopAccessingSecurityScopedResource() } }
                    let tmp = FileManager.default.temporaryDirectory.appendingPathComponent("ref-\(UUID().uuidString).caf")
                    defer { try? FileManager.default.removeItem(at: tmp) }
                    _ = try await AudioIO.decode(url, to: tmp) { _ in }
                    return ReferenceMatch.profile(try StereoAudio.load(tmp))
                }.value
                referenceName = url.deletingPathExtension().lastPathComponent
                settings = ReferenceMatch.settings(input: inputProfile, reference: ref, base: settings)
            } catch {
                self.error = error.localizedDescription
                computing = false
            }
        }
    }

    private func scheduleRecompute(immediate: Bool = false) {
        guard let audio, let report = inputReport, let player else { return }
        // Applica subito EQ/ampiezza con il guadagno attuale, poi ricalcola il guadagno esatto.
        player.apply(settings, inputLUFS: report.integrated, makeupDB: makeupDB)
        recomputeTask?.cancel()
        computing = true
        let s = settings
        recomputeTask = Task {
            if !immediate { try? await Task.sleep(nanoseconds: 350_000_000) }
            if Task.isCancelled { return }
            do {
                let mk = try await Task.detached(priority: .userInitiated) {
                    try MasterProcessor.solveMakeup(audio, settings: s, inputLUFS: report.integrated)
                }.value
                if Task.isCancelled { return }
                makeupDB = mk
                player.apply(s, inputLUFS: report.integrated, makeupDB: mk)
                updateBypassGain()
                computing = false
            } catch {
                computing = false
            }
        }
    }

    private func updateBypassGain() {
        guard let report = inputReport else { return }
        player?.setBypassGain(dB: matchLoudness ? settings.targetLUFS - report.integrated : 0)
    }

    func export(format: ExportFormat) {
        guard let audio, let report = inputReport else { return }
        exporting = true
        exportProgress = 0
        exported = nil
        let s = settings, mk = makeupDB
        let name = Exporter.safeName(title ?? "Master")
        Task {
            do {
                let result = try await Task.detached(priority: .userInitiated) { () -> (URL, LoudnessReport) in
                    let proc = MasterProcessor(sampleRate: audio.sampleRate)
                    proc.configure(s, inputLUFS: report.integrated, makeupDB: mk)
                    let out = try proc.render(audio) { p in
                        Task { @MainActor in self.exportProgress = p * 0.8 }
                    }
                    let measured = out.measure()
                    let url = Exporter.exportsRoot().appendingPathComponent(
                        "\(name) - Master \(Int(s.targetLUFS)) LUFS.\(format.fileExtension)")
                    try out.write(to: url, settings: format.settings)
                    return (url, measured)
                }.value
                exported = (result.0, result.1)
            } catch {
                self.error = error.localizedDescription
            }
            exporting = false
        }
    }
}
