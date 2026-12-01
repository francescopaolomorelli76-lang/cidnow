import Foundation
import Combine

@MainActor
final class MasteringSession: ObservableObject {
    @Published private(set) var title: String?
    @Published private(set) var audio: StereoAudio?
    @Published private(set) var player: MasterPlayer?
    @Published private(set) var inputReport: LoudnessReport?
    @Published private(set) var loading = false
    @Published private(set) var computing = false
    @Published private(set) var makeupDB: Double = 0
    @Published var error: String?

    @Published var settings: MasterSettings {
        didSet {
            guard settings != oldValue else { return }
            save()
            scheduleRecompute()
        }
    }
    /// Versione di partenza attiva (Open / Modern / Impact) oppure una versione salvata.
    @Published private(set) var version: MasterSettings.Version? = .modern
    @Published private(set) var savedVersionName: String?
    @Published private(set) var savedVersions: [SavedMaster] = []
    @Published private(set) var chat: [(id: UUID, request: String, reply: String, before: MasterSettings)] = []

    struct SavedMaster: Codable, Identifiable {
        var id = UUID()
        var name: String
        var settings: MasterSettings
    }

    func selectVersion(_ v: MasterSettings.Version) {
        version = v
        savedVersionName = nil
        settings = v.settings
    }

    func selectSaved(_ m: SavedMaster) {
        version = nil
        savedVersionName = m.name
        settings = m.settings
    }

    /// Torna alle impostazioni della versione attiva.
    func resetToVersion() {
        if let v = version { settings = v.settings }
        else if let m = savedVersions.first(where: { $0.name == savedVersionName }) { settings = m.settings }
    }

    func saveVersion(name: String) {
        let n = name.trimmingCharacters(in: .whitespaces)
        guard !n.isEmpty else { return }
        savedVersions.removeAll { $0.name == n }
        savedVersions.append(SavedMaster(name: n, settings: settings))
        persistSaved()
        version = nil
        savedVersionName = n
    }

    func deleteSaved(_ id: UUID) {
        savedVersions.removeAll { $0.id == id }
        persistSaved()
    }

    private func persistSaved() {
        if let d = try? JSONEncoder().encode(savedVersions) { UserDefaults.standard.set(d, forKey: "savedMasters") }
    }

    func send(_ text: String) {
        let before = settings
        var s = settings
        let changes = MasterInstructions.apply(text, to: &s)
        let reply = changes.isEmpty
            ? "Non ho capito. Prova: «alza ancora un po' il basso», «alte più morbide», «voce più chiara», «master più ampio», «più forte», «più punch»."
            : "Fatto: " + changes.joined(separator: " · ")
        chat.append((UUID(), text, reply, before))
        if !changes.isEmpty { settings = s }
    }

    func undoChat(_ id: UUID) {
        guard let i = chat.firstIndex(where: { $0.id == id }) else { return }
        settings = chat[i].before
        chat.removeSubrange(i...)
    }

    @Published var matchLoudness = true { didSet { updateBypassGain() } }
    @Published private(set) var referenceName: String?
    private var inputProfile: ReferenceMatch.Profile?
    private var recomputeTask: Task<Void, Never>?

    // esportazione
    @Published private(set) var exporting = false
    @Published private(set) var exportProgress: Double = 0
    @Published private(set) var exported: (url: URL, report: LoudnessReport)?

    init() {
        if let data = UserDefaults.standard.data(forKey: "masterSettings"),
           let s = try? JSONDecoder().decode(MasterSettings.self, from: data) {
            settings = s
        } else {
            settings = MasterSettings.Version.modern.settings
        }
        if let d = UserDefaults.standard.data(forKey: "savedMasters"),
           let list = try? JSONDecoder().decode([SavedMaster].self, from: d) {
            savedVersions = list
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
        let name = Exporter.safeName(title ?? "Master") + " - " + (version?.title ?? savedVersionName ?? "Master")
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
                        "\(name) \(String(format: "%.1f", s.targetLUFS)) LUFS.\(format.fileExtension)")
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
