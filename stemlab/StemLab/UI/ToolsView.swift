import SwiftUI
import UniformTypeIdentifiers

enum ToolKind: String, CaseIterable, Identifiable {
    case loudness, keyBPM, converter, vocalRemover, audioToMIDI, midiToWAV, deEsser, deClick, dePlosive, voiceEnhancer

    var id: String { rawValue }

    var title: String {
        switch self {
        case .loudness: return "Misuratore LUFS e true peak"
        case .keyBPM: return "Tonalità e BPM"
        case .converter: return "Convertitore audio"
        case .vocalRemover: return "Vocal remover"
        case .audioToMIDI: return "Da audio a MIDI"
        case .midiToWAV: return "Da MIDI a WAV"
        case .deEsser: return "De-esser"
        case .deClick: return "Rimozione dei click"
        case .dePlosive: return "Rimozione delle plosive"
        case .voiceEnhancer: return "Enhancer vocale"
        }
    }

    var detail: String {
        switch self {
        case .loudness: return "Loudness integrata, short-term, momentary, LRA, picco e true peak (EBU R128)."
        case .keyBPM: return "Tonalità con codice Camelot e tempo del brano."
        case .converter: return "Da qualsiasi formato audio o video a WAV, Apple Lossless o AAC."
        case .vocalRemover: return "Separa voce e base: karaoke e acapella."
        case .audioToMIDI: return "Melodie (voce, basso, strumenti) o batteria in note MIDI."
        case .midiToWAV: return "Ascolta e converte un file MIDI con il sintetizzatore integrato."
        case .deEsser: return "Ammorbidisce le «s» e le «z» troppo taglienti."
        case .deClick: return "Ripara click, crepitii e scrocchi digitali."
        case .dePlosive: return "Attenua i colpi delle «p» e delle «b» sul microfono."
        case .voiceEnhancer: return "Voce più chiara, presente e a volume giusto in un tocco."
        }
    }

    var symbol: String {
        switch self {
        case .loudness: return "gauge.with.dots.needle.67percent"
        case .keyBPM: return "music.quarternote.3"
        case .converter: return "arrow.left.arrow.right"
        case .vocalRemover: return "music.mic.circle"
        case .audioToMIDI: return "pianokeys"
        case .midiToWAV: return "waveform"
        case .deEsser: return "s.circle"
        case .deClick: return "bandage"
        case .dePlosive: return "wind"
        case .voiceEnhancer: return "sparkles"
        }
    }

    var hasIntensity: Bool { self == .deEsser || self == .deClick || self == .dePlosive }
    var producesAudio: Bool { [.converter, .midiToWAV, .deEsser, .deClick, .dePlosive, .voiceEnhancer].contains(self) }
    var acceptsMIDI: Bool { self == .midiToWAV }
}

struct ToolsView: View {
    @State private var open: ToolKind?

    var body: some View {
        NavStack {
            if let tool = open {
                ToolRunnerView(tool: tool)
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button { open = nil } label: { Label("Strumenti", systemImage: "chevron.left") }
                        }
                    }
            } else {
                grid
            }
        }
    }

    private var grid: some View {
        Group {
            ZStack {
                AppBackground()
                ScrollView {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 300), spacing: 12)], spacing: 12) {
                        ForEach(ToolKind.allCases) { tool in
                            Button { open = tool } label: {
                                HStack(alignment: .top, spacing: 12) {
                                    Image(systemName: tool.symbol)
                                        .font(.title3)
                                        .foregroundStyle(Theme.mint)
                                        .frame(width: 44, height: 44)
                                        .background(RoundedRectangle(cornerRadius: 12).fill(Theme.mint.opacity(0.12)))
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(tool.title).font(.headline)
                                        Text(tool.detail).font(.caption).foregroundStyle(Theme.textDim)
                                            .multilineTextAlignment(.leading)
                                    }
                                    Spacer(minLength: 0)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .card(padding: 14)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(16)
                    Text("Gratis, senza limiti, senza account: i file non lasciano mai il dispositivo.")
                        .font(.footnote)
                        .foregroundStyle(Theme.textDim)
                        .padding(.bottom, 24)
                }
            }
            .navigationTitle("Strumenti")
        }
    }
}

struct ToolRunnerView: View {
    let tool: ToolKind
    @EnvironmentObject private var library: Library
    @EnvironmentObject private var router: Router
    @State private var importing = false
    @State private var running = false
    @State private var lines: [(String, String)] = []
    @State private var outputs: [URL] = []
    @State private var error: String?
    @State private var intensity = 0.5
    @State private var midiMode = 0
    @AppStorage("toolFormat") private var format: ExportFormat = .wav24

    var body: some View {
        ZStack {
            AppBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(spacing: 12) {
                        Image(systemName: tool.symbol).font(.largeTitle).foregroundStyle(Theme.mint)
                        Text(tool.detail).foregroundStyle(Theme.textDim)
                    }
                    if tool.hasIntensity {
                        SliderRow(title: "Intensità", value: $intensity, range: 0...1, step: 0.05, format: "%.0f%%", scale: 100)
                            .card()
                    }
                    if tool == .audioToMIDI {
                        Picker("Contenuto", selection: $midiMode) {
                            Text("Melodia").tag(0)
                            Text("Basso").tag(1)
                            Text("Batteria").tag(2)
                        }
                        .pickerStyle(.segmented)
                        Text("Funziona meglio su uno strumento isolato: separa prima il brano e usa lo stem.")
                            .font(.caption).foregroundStyle(Theme.textDim)
                    }
                    if tool.producesAudio {
                        Picker("Formato", selection: $format) {
                            ForEach(ExportFormat.allCases) { Text($0.title).tag($0) }
                        }
                        .pickerStyle(.segmented)
                    }
                    Button { importing = true } label: {
                        Label(tool.acceptsMIDI ? "Scegli un file MIDI" : "Scegli un file audio", systemImage: "folder")
                    }
                    .buttonStyle(GradientButtonStyle())
                    .disabled(running)

                    if running { ProgressView("Elaborazione…").frame(maxWidth: .infinity) }
                    if let error { Text(error).foregroundStyle(Theme.coral) }

                    if !lines.isEmpty {
                        VStack(spacing: 8) {
                            ForEach(lines.indices, id: \.self) { i in
                                HStack {
                                    Text(lines[i].0).foregroundStyle(Theme.textDim)
                                    Spacer()
                                    Text(lines[i].1).font(.body.monospacedDigit().weight(.semibold))
                                }
                            }
                        }
                        .card()
                    }
                    ForEach(outputs, id: \.self) { url in
                        HStack {
                            Image(systemName: url.pathExtension == "mid" ? "pianokeys" : "waveform").foregroundStyle(Theme.cyan)
                            Text(url.lastPathComponent).lineLimit(2)
                            Spacer()
                            ShareButton(url)
                        }
                        .card(padding: 12)
                        if url.pathExtension != "mid" {
                            Button { router.sendToMastering(url) } label: { Label("Apri nel mastering", systemImage: "dial.medium") }
                                .font(.caption)
                        }
                    }
                }
                .padding(16)
                .frame(maxWidth: 720)
                .frame(maxWidth: .infinity)
            }
        }
        .navigationTitle(tool.title)
        .fileImporter(isPresented: $importing,
                      allowedContentTypes: tool.acceptsMIDI ? [.midi] : ContentView.importTypes) { result in
            if case .success(let url) = result { run(url) }
        }
    }

    private func run(_ url: URL) {
        if tool == .vocalRemover {
            var s = library.defaultSettings
            s.mode = .two
            library.importFiles([url], settings: s)
            router.tab = .separator
            return
        }
        running = true
        error = nil
        lines = []
        outputs = []
        let tool = self.tool, intensity = self.intensity, midiMode = self.midiMode, format = self.format
        Task {
            do {
                let result = try await Task.detached(priority: .userInitiated) {
                    try await ToolEngine.run(tool, url: url, intensity: intensity, midiMode: midiMode, format: format)
                }.value
                lines = result.lines
                outputs = result.files
            } catch {
                self.error = error.localizedDescription
            }
            running = false
        }
    }
}

/// Esecuzione degli strumenti fuori dal thread principale.
enum ToolEngine {
    struct Result {
        var lines: [(String, String)] = []
        var files: [URL] = []
    }

    static func run(_ tool: ToolKind, url: URL, intensity: Double, midiMode: Int, format: ExportFormat) async throws -> Result {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        let name = Exporter.safeName(url.deletingPathExtension().lastPathComponent)
        let outDir = Exporter.exportsRoot()
        var result = Result()

        if tool == .midiToWAV {
            let notes = try MIDIRenderer.parse(try Data(contentsOf: url))
            guard !notes.isEmpty else { throw MIDIRenderer.MIDIError.invalid }
            let audio = MIDIRenderer.render(notes)
            let dst = outDir.appendingPathComponent("\(name).\(format.fileExtension)")
            try audio.write(to: dst, settings: format.settings)
            result.lines = [("Note", "\(notes.count)"), ("Durata", audio.duration.timeString)]
            result.files = [dst]
            return result
        }

        let tmp = FileManager.default.temporaryDirectory.appendingPathComponent("tool-\(UUID().uuidString).caf")
        defer { try? FileManager.default.removeItem(at: tmp) }
        let info = try await AudioIO.decode(url, to: tmp) { _ in }

        switch tool {
        case .loudness:
            let r = try LoudnessMeter.measure(tmp)
            result.lines = [
                ("Loudness integrata", String(format: "%.1f LUFS", r.integrated)),
                ("Short-term max", String(format: "%.1f LUFS", r.shortTermMax)),
                ("Momentary max", String(format: "%.1f LUFS", r.momentaryMax)),
                ("Range di loudness (LRA)", String(format: "%.1f LU", r.range)),
                ("Picco campione", String(format: "%.2f dBFS", r.samplePeak)),
                ("True peak", String(format: "%.2f dBTP", r.truePeak)),
                ("Durata", r.duration.timeString),
                ("Spotify / YouTube (−14)", String(format: "%+.1f dB", -14 - r.integrated)),
                ("Apple Music (−16)", String(format: "%+.1f dB", -16 - r.integrated)),
            ]
            if r.truePeak > -1 {
                result.lines.append(("Attenzione", "true peak sopra −1 dBTP"))
            }
        case .keyBPM:
            let a = try Analysis.analyze(tmp)
            if let k = a.key {
                result.lines.append(("Tonalità", k.name))
                result.lines.append(("Camelot", k.camelot))
                result.lines.append(("Relativa", MusicalKey(tonic: k.minor ? (k.tonic + 3) % 12 : (k.tonic + 9) % 12,
                                                             minor: !k.minor, confidence: 0).name))
            }
            if let bpm = a.bpm {
                result.lines.append(("Tempo", "\(formatBPM(bpm)) BPM"))
                result.lines.append(("Metà / doppio", "\(formatBPM(bpm / 2)) / \(formatBPM(bpm * 2))"))
            }
            if result.lines.isEmpty { result.lines = [("Risultato", "brano troppo breve")] }
        case .converter:
            let dst = outDir.appendingPathComponent("\(name).\(format.fileExtension)")
            try Exporter.transcode(tmp, to: dst, settings: format.settings)
            result.lines = [("Durata", (Double(info.frames) / info.sampleRate).timeString), ("Formato", format.title)]
            result.files = [dst]
        case .audioToMIDI:
            let notes: [MIDINote]
            switch midiMode {
            case 1: notes = try Transcriber.monophonic(tmp, minHz: 35, maxHz: 400)
            case 2: notes = try Transcriber.drums(tmp)
            default: notes = try Transcriber.monophonic(tmp, minHz: 70, maxHz: 1_200)
            }
            let bpm = (try? Analysis.analyze(tmp).bpm ?? nil) ?? 120
            let dst = outDir.appendingPathComponent("\(name).mid")
            try MIDIFileWriter.write(notes: notes, bpm: bpm, channel: midiMode == 2 ? 9 : 0, name: name, to: dst)
            result.lines = [("Note trovate", "\(notes.count)"), ("Tempo", "\(formatBPM(bpm)) BPM")]
            result.files = [dst]
        case .deEsser, .deClick, .dePlosive, .voiceEnhancer:
            let audio = try StereoAudio.load(tmp)
            let before = audio.measure()
            let processed: StereoAudio
            var suffix = ""
            switch tool {
            case .deEsser: processed = RepairTools.deEss(audio, amount: intensity); suffix = "de-ess"
            case .dePlosive: processed = RepairTools.dePlosive(audio, amount: intensity); suffix = "senza plosive"
            case .deClick:
                let (p, n) = RepairTools.deClick(audio, sensitivity: intensity)
                processed = p
                suffix = "senza click"
                result.lines.append(("Click riparati", "\(n)"))
            default: processed = try RepairTools.enhanceVoice(audio); suffix = "voce migliorata"
            }
            let after = processed.measure()
            result.lines.append(("Loudness prima → dopo", String(format: "%.1f → %.1f LUFS", before.integrated, after.integrated)))
            result.lines.append(("True peak prima → dopo", String(format: "%.1f → %.1f dBTP", before.truePeak, after.truePeak)))
            let dst = outDir.appendingPathComponent("\(name) (\(suffix)).\(format.fileExtension)")
            try processed.write(to: dst, settings: format.settings)
            result.files = [dst]
        case .vocalRemover, .midiToWAV:
            break
        }
        return result
    }
}
