import SwiftUI

struct PlayerView: View {
    @Environment(Library.self) private var library
    let projectID: UUID
    @State private var mixer: MixerEngine?
    @State private var loadError: String?
    @State private var showExport = false

    var body: some View {
        Group {
            if let project = library.project(projectID), let mixer {
                PlayerContent(project: project, mixer: mixer, showExport: $showExport)
            } else if let loadError {
                ContentUnavailableView("Impossibile aprire il brano", systemImage: "exclamationmark.triangle",
                                       description: Text(loadError))
            } else {
                ProgressView()
            }
        }
        .task {
            guard mixer == nil, let project = library.project(projectID) else { return }
            do {
                mixer = try MixerEngine(project: project, folder: library.folder(for: projectID))
            } catch {
                loadError = error.localizedDescription
            }
        }
        .onDisappear { mixer?.shutdown() }
        .sheet(isPresented: $showExport) {
            if let project = library.project(projectID), let mixer {
                ExportSheet(project: project, mix: mixer.mix)
                    .environment(library)
                    .preferredColorScheme(.dark)
            }
        }
    }
}

private struct PlayerContent: View {
    @Environment(Library.self) private var library
    @Environment(Router.self) private var router
    @State private var preparing = false
    let project: Project
    @Bindable var mixer: MixerEngine
    @Binding var showExport: Bool
    @State private var expanded: StemKind?

    var body: some View {
        let peaks = library.peaks(for: project.id)
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                header
                presets
                VStack(spacing: 8) {
                    ForEach(mixer.kinds) { kind in
                        StemRow(kind: kind, peaks: peaks[kind] ?? [], mixer: mixer,
                                expanded: Binding(get: { expanded == kind },
                                                  set: { expanded = $0 ? kind : nil }))
                    }
                    if mixer.clickAvailable {
                        ClickRow(mixer: mixer)
                    }
                }
                TransportView(mixer: mixer)
                if let chords = project.chords, !chords.isEmpty {
                    ChordsCard(chords: chords, mixer: mixer)
                }
                PracticePanel(project: project, mixer: mixer)
                if project.isMono {
                    Label("Il file è mono: la separazione della voce funziona meglio con brani stereo.",
                          systemImage: "info.circle")
                        .font(.footnote)
                        .foregroundStyle(Theme.textDim)
                }
                if project.engineUsed == .dsp {
                    Label("Separazione spettrale integrata. Per una qualità superiore importa i modelli neurali dalle Impostazioni.",
                          systemImage: "sparkles")
                        .font(.footnote)
                        .foregroundStyle(Theme.textDim)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 20)
            .frame(maxWidth: 920)
            .frame(maxWidth: .infinity)
        }
        .scrollIndicators(.hidden)
        .navigationTitle(project.title)
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Menu {
                    Button { showExport = true } label: { Label("Esporta…", systemImage: "square.and.arrow.up") }
                    Button { openInMixing() } label: { Label("Apri gli stem nel Mixaggio", systemImage: "slider.vertical.3") }
                    Button { masterCurrentMix() } label: { Label("Masterizza il mix attuale", systemImage: "dial.medium") }
                } label: {
                    if preparing { ProgressView() } else { Label("Azioni", systemImage: "square.and.arrow.up") }
                }
            }
        }
        .onChange(of: mixer.mix) { _, newMix in
            library.update(project.id) { $0.mix = newMix }
        }
    }

    /// Copia gli stem con nomi leggibili (Voce, Batteria…) e li apre in una nuova sessione di mixaggio.
    private func openInMixing() {
        mixer.pause()
        let stemsDir = library.folder(for: project.id).appendingPathComponent("stems", isDirectory: true)
        let tmp = FileManager.default.temporaryDirectory.appendingPathComponent("stems-\(UUID().uuidString)", isDirectory: true)
        try? FileManager.default.createDirectory(at: tmp, withIntermediateDirectories: true)
        var urls: [URL] = []
        for kind in project.stems {
            let dst = tmp.appendingPathComponent("\(kind.title).caf")
            if (try? FileManager.default.copyItem(at: stemsDir.appendingPathComponent("\(kind.rawValue).caf"), to: dst)) != nil {
                urls.append(dst)
            }
        }
        router.sendToMixing(urls)
    }

    /// Esporta il mix corrente (solo/mute/volume/pan) e lo apre nel mastering.
    private func masterCurrentMix() {
        mixer.pause()
        preparing = true
        let project = self.project, mix = mixer.mix
        let stemsDir = library.folder(for: project.id).appendingPathComponent("stems", isDirectory: true)
        let dst = FileManager.default.temporaryDirectory.appendingPathComponent("\(Exporter.safeName(project.title)).wav")
        Task {
            do {
                try await Task.detached(priority: .userInitiated) {
                    try Exporter.mixdown(project: project, stemsDir: stemsDir, mix: mix, to: dst, settings: ExportFormat.wav24.settings)
                }.value
                router.sendToMastering(dst)
            } catch {
                library.lastError = error.localizedDescription
            }
            preparing = false
        }
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 16) {
            Button { mixer.togglePlay() } label: {
                ZStack {
                    Circle().fill(Theme.warm)
                    Image(systemName: mixer.isPlaying ? "pause.fill" : "play.fill")
                        .font(.system(size: 28, weight: .bold))
                        .foregroundStyle(.black)
                        .offset(x: mixer.isPlaying ? 0 : 2)
                }
                .frame(width: 72, height: 72)
                .shadow(color: Theme.coral.opacity(0.35), radius: 16)
            }
            .buttonStyle(.plain)
            .keyboardShortcut(.space, modifiers: [])

            VStack(alignment: .leading, spacing: 6) {
                Text(project.title).font(.title2.bold()).lineLimit(2)
                if let artist = project.artist {
                    Text(artist).foregroundStyle(Theme.textDim)
                }
                FlowBadges(project: project, semitones: mixer.semitones)
                Text("\(mixer.position.timeString) / \(mixer.duration.timeString)")
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(Theme.textDim)
            }
            Spacer(minLength: 0)
        }
    }

    private struct Preset: Identifiable {
        let id: String
        let icon: String
        let audible: Set<StemKind>
    }

    private var presetList: [Preset] {
        let all = Set(mixer.kinds)
        var list = [
            Preset(id: "Brano completo", icon: "music.note", audible: all),
            Preset(id: "Solo voce", icon: "music.mic", audible: [.vocals]),
            Preset(id: "Strumentale", icon: "music.mic.circle", audible: all.subtracting([.vocals])),
        ]
        if all.contains(.drums) && all.contains(.bass) {
            list.append(Preset(id: "Batteria + basso", icon: "burst", audible: [.drums, .bass]))
            list.append(Preset(id: "Senza batteria", icon: "burst", audible: all.subtracting([.drums])))
            list.append(Preset(id: "Senza basso", icon: "guitars", audible: all.subtracting([.bass])))
        }
        return list
    }

    private var presets: some View {
        let current = Set(mixer.kinds.filter { mixer.isAudible($0) })
        return ScrollView(.horizontal) {
            HStack(spacing: 8) {
                ForEach(presetList) { preset in
                    Chip(title: preset.id, systemImage: preset.icon, selected: current == preset.audible) {
                        var m = mixer.mix
                        for k in mixer.kinds {
                            m[k, default: StemMix()].solo = false
                            m[k, default: StemMix()].muted = !preset.audible.contains(k)
                        }
                        mixer.mix = m
                    }
                }
            }
            .padding(.vertical, 2)
        }
        .scrollIndicators(.hidden)
    }
}

private struct FlowBadges: View {
    let project: Project
    let semitones: Int

    var body: some View {
        HStack(spacing: 6) {
            if let key = project.key {
                let shown = key.transposed(by: semitones)
                Badge(text: "\(shown.name) · \(shown.camelot)", color: semitones == 0 ? .white : Theme.gold)
            }
            if let bpm = project.bpm {
                Badge(text: "\(formatBPM(bpm)) BPM")
            }
        }
    }
}

func formatBPM(_ bpm: Double) -> String {
    abs(bpm - bpm.rounded()) < 0.05 ? "\(Int(bpm.rounded()))" : String(format: "%.1f", bpm)
}

struct StemRow: View {
    let kind: StemKind
    let peaks: [Float]
    @Bindable var mixer: MixerEngine
    @Binding var expanded: Bool

    var body: some View {
        let m = mixer.mix[kind] ?? StemMix()
        let audible = mixer.isAudible(kind)
        VStack(spacing: 10) {
            HStack(spacing: 10) {
                Button { withAnimation(.snappy) { expanded.toggle() } } label: {
                    HStack(spacing: 10) {
                        Image(systemName: kind.symbol)
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(kind.color)
                            .frame(width: 34, height: 34)
                            .background(Circle().fill(kind.color.opacity(0.14)))
                        VStack(alignment: .leading, spacing: 1) {
                            Text(kind.title).font(.subheadline.weight(.semibold))
                            Text(m.volume == 1 && m.pan == 0 ? "Regola" : "\(Int(m.volume * 100))%" + (m.pan == 0 ? "" : panText(m.pan)))
                                .font(.caption2)
                                .foregroundStyle(Theme.textDim)
                        }
                        .frame(width: 84, alignment: .leading)
                    }
                }
                .buttonStyle(.plain)

                ToggleSquare(label: "S", on: m.solo, color: Theme.gold) { mixer.toggleSolo(kind) }
                ToggleSquare(label: "M", on: m.muted, color: Theme.coral) { mixer.toggleMute(kind) }

                GeometryReader { geo in
                    WaveformView(peaks: peaks, color: kind.color,
                                 progress: mixer.duration > 0 ? mixer.position / mixer.duration : 0,
                                 loop: loopRange, dimmed: !audible)
                        .overlay(alignment: .leading) {
                            Rectangle()
                                .fill(Color.white.opacity(0.9))
                                .frame(width: 1.5)
                                .offset(x: geo.size.width * CGFloat(mixer.duration > 0 ? mixer.position / mixer.duration : 0))
                        }
                        .contentShape(Rectangle())
                        .gesture(DragGesture(minimumDistance: 0).onEnded { value in
                            let f = max(0, min(1, value.location.x / max(1, geo.size.width)))
                            mixer.seek(to: f * mixer.duration)
                        })
                }
                .frame(height: 40)
            }
            if expanded {
                VStack(spacing: 8) {
                    HStack {
                        Image(systemName: "speaker.wave.2").frame(width: 22)
                        Slider(value: binding(\.volume), in: 0...1.5)
                        Text("\(Int(m.volume * 100))%").font(.caption.monospacedDigit()).frame(width: 44, alignment: .trailing)
                    }
                    HStack {
                        Image(systemName: "arrow.left.and.right").frame(width: 22)
                        Slider(value: binding(\.pan), in: -1...1)
                        Text(m.pan == 0 ? "C" : panText(m.pan)).font(.caption.monospacedDigit()).frame(width: 44, alignment: .trailing)
                    }
                    HStack {
                        Spacer()
                        Button("Ripristina") {
                            mixer.mix[kind, default: StemMix()].volume = 1
                            mixer.mix[kind, default: StemMix()].pan = 0
                        }
                        .font(.caption)
                    }
                }
                .foregroundStyle(Theme.textDim)
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .padding(10)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Theme.stroke))
        .opacity(audible ? 1 : 0.75)
    }

    private var loopRange: ClosedRange<Double>? {
        guard mixer.loopEnabled, let a = mixer.loopStart, let b = mixer.loopEnd, b > a, mixer.duration > 0 else { return nil }
        return (a / mixer.duration)...(b / mixer.duration)
    }

    private func binding(_ path: WritableKeyPath<StemMix, Float>) -> Binding<Float> {
        Binding(get: { (mixer.mix[kind] ?? StemMix())[keyPath: path] },
                set: { mixer.mix[kind, default: StemMix()][keyPath: path] = $0 })
    }

    private func panText(_ pan: Float) -> String {
        " · " + (pan < 0 ? "S\(Int(-pan * 100))" : "D\(Int(pan * 100))")
    }
}

struct ToggleSquare: View {
    let label: String
    let on: Bool
    let color: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(label)
                .font(.system(size: 14, weight: .heavy, design: .rounded))
                .frame(width: 32, height: 32)
                .foregroundStyle(on ? .black : .white.opacity(0.75))
                .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(on ? color : Theme.cardStrong))
                .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).strokeBorder(Theme.stroke))
        }
        .buttonStyle(.plain)
    }
}

struct ClickRow: View {
    @Bindable var mixer: MixerEngine

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "metronome")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(StemKind.click.color)
                .frame(width: 34, height: 34)
                .background(Circle().fill(StemKind.click.color.opacity(0.14)))
            Text("Metronomo").font(.subheadline.weight(.semibold))
            Spacer()
            if mixer.clickEnabled {
                Slider(value: $mixer.clickVolume, in: 0...1).frame(maxWidth: 160)
            }
            Toggle("", isOn: $mixer.clickEnabled).labelsHidden().tint(Theme.gold)
        }
        .padding(10)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Theme.stroke))
    }
}

struct TransportView: View {
    @Bindable var mixer: MixerEngine
    @State private var scrubbing = false
    @State private var scrubValue: Double = 0

    var body: some View {
        VStack(spacing: 12) {
            Slider(value: Binding(get: { scrubbing ? scrubValue : mixer.position },
                                  set: { scrubValue = $0 }),
                   in: 0...max(0.1, mixer.duration),
                   onEditingChanged: { editing in
                if editing {
                    scrubValue = mixer.position
                    scrubbing = true
                } else {
                    mixer.seek(to: scrubValue)
                    scrubbing = false
                }
            })
            HStack {
                Text((scrubbing ? scrubValue : mixer.position).timeString)
                Spacer()
                Text("−" + max(0, mixer.duration - (scrubbing ? scrubValue : mixer.position)).timeString)
            }
            .font(.caption.monospacedDigit())
            .foregroundStyle(Theme.textDim)

            HStack(spacing: 14) {
                Button { mixer.skip(-5) } label: { Image(systemName: "gobackward.5") }
                    .keyboardShortcut(.leftArrow, modifiers: [])
                Button { mixer.togglePlay() } label: {
                    Image(systemName: mixer.isPlaying ? "pause.circle.fill" : "play.circle.fill")
                        .font(.system(size: 44))
                        .foregroundStyle(Theme.accent)
                }
                Button { mixer.skip(5) } label: { Image(systemName: "goforward.5") }
                    .keyboardShortcut(.rightArrow, modifiers: [])
                Spacer()
                Button { mixer.setLoopStart() } label: { Text("A").font(.headline.monospaced()) }
                    .help("Inizio del loop (posizione attuale)")
                Button { mixer.setLoopEnd() } label: { Text("B").font(.headline.monospaced()) }
                    .help("Fine del loop (posizione attuale)")
                Button {
                    if mixer.loopStart == nil && mixer.loopEnd == nil { return }
                    mixer.loopEnabled.toggle()
                } label: {
                    Image(systemName: "repeat")
                        .foregroundStyle(mixer.loopEnabled ? Theme.gold : .white.opacity(0.6))
                }
                .keyboardShortcut("l", modifiers: [])
                if mixer.loopStart != nil || mixer.loopEnd != nil {
                    Button { mixer.clearLoop() } label: { Image(systemName: "xmark.circle") }
                        .foregroundStyle(Theme.textDim)
                }
            }
            .font(.title3)
            .buttonStyle(.plain)

            if let a = mixer.loopStart, let b = mixer.loopEnd {
                Text("Loop \(a.timeString) → \(b.timeString)")
                    .font(.caption)
                    .foregroundStyle(mixer.loopEnabled ? Theme.gold : Theme.textDim)
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
        }
        .card()
    }
}
