import SwiftUI
import UniformTypeIdentifiers

struct MixingView: View {
    @Environment(MixSession.self) private var session
    @Environment(Router.self) private var router
    @State private var importing = false
    @AppStorage("mixFormat") private var format: ExportFormat = .wav24

    static var importTypes: [UTType] { ContentView.importTypes + [.zip] }

    var body: some View {
        NavigationStack {
            ZStack {
                AppBackground()
                ScrollView {
                    VStack(spacing: 16) {
                        if session.state.tracks.isEmpty {
                            MixEmptyView(importing: $importing)
                        } else {
                            MixHeader()
                            DirectionPicker()
                            BalanceCard()
                            if let player = session.player { MixTransportView(player: player) }
                            MixChatView()
                            MixConsole()
                            PitchCard()
                            MixExtrasCard()
                            MixExportCard(format: $format)
                        }
                        if let busy = session.busy {
                            VStack(spacing: 8) {
                                if let p = session.progress { ProgressView(value: p) } else { ProgressView() }
                                Text(busy).font(.caption).foregroundStyle(Theme.textDim)
                            }
                            .card()
                        }
                    }
                    .padding(16)
                    .frame(maxWidth: 900)
                    .frame(maxWidth: .infinity)
                }
            }
            .navigationTitle("Mixaggio")
            .toolbar {
                if !session.state.tracks.isEmpty {
                    ToolbarItem(placement: .primaryAction) {
                        Menu {
                            Button { importing = true } label: { Label("Aggiungi tracce", systemImage: "plus") }
                            Button(role: .destructive) { session.reset() } label: { Label("Nuova sessione", systemImage: "trash") }
                        } label: { Image(systemName: "ellipsis.circle") }
                    }
                }
            }
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: Self.importTypes, allowsMultipleSelection: true) { result in
            if case .success(let urls) = result { session.add(urls, autoMix: session.state.tracks.isEmpty) }
        }
        .dropDestination(for: URL.self) { urls, _ in
            let files = urls.filter(\.isFileURL)
            guard !files.isEmpty else { return false }
            session.add(files, autoMix: session.state.tracks.isEmpty)
            return true
        }
        .onAppear(perform: consumeRoute)
        .onChange(of: router.mixInput) { _, _ in consumeRoute() }
        .onDisappear { session.player?.pause() }
        .alert("Attenzione", isPresented: Binding(get: { session.error != nil }, set: { if !$0 { session.error = nil } })) {
            Button("OK", role: .cancel) {}
        } message: { Text(session.error ?? "") }
    }

    private func consumeRoute() {
        guard let urls = router.mixInput else { return }
        router.mixInput = nil
        session.reset()
        session.add(urls, autoMix: true)
    }
}

// MARK: - Vuoto

private struct MixEmptyView: View {
    @Binding var importing: Bool
    @Environment(Router.self) private var router

    var body: some View {
        VStack(spacing: 18) {
            Image(systemName: "slider.vertical.3")
                .font(.system(size: 56, weight: .light))
                .foregroundStyle(Theme.accent)
            Text("Mix automatico.\nRifinito da te.").font(.largeTitle.bold()).multilineTextAlignment(.center)
            Text("Carica le tracce separate del tuo brano: ottieni subito un mix rifinito in tre direzioni, poi perfezionalo con i fader o scrivendo cosa vuoi.")
                .multilineTextAlignment(.center)
                .foregroundStyle(Theme.textDim)
            Button { importing = true } label: { Label("Scegli i file", systemImage: "plus.circle.fill") }
                .buttonStyle(GradientButtonStyle())
                .frame(maxWidth: 360)
            Text("WAV, AIFF, FLAC, MP3, M4A, AAC o un archivio ZIP · da 2 a 60 tracce")
                .font(.caption)
                .foregroundStyle(Theme.mint.opacity(0.85))
                .multilineTextAlignment(.center)
            VStack(spacing: 10) {
                Tip(icon: "line.3.horizontal", title: "Durata completa", text: "Ogni traccia dura quanto tutto il brano.")
                Tip(icon: "text.alignleft", title: "Tutte partono da 0:00", text: "Esporta dall'inizio della sessione, mantenendo il silenzio iniziale.")
                Tip(icon: "slider.horizontal.3", title: "Niente riverbero né delay", text: "Disattiva riverbero, delay e il canale master, ma tieni gli altri effetti.")
            }
            VStack(spacing: 6) {
                Text("Hai solo un brano finito?").font(.footnote).foregroundStyle(Theme.textDim)
                Button("Separalo in stem e mixalo") { router.tab = .separator }
                Button("Usa il Mastering") { router.tab = .mastering }
            }
            .font(.subheadline.weight(.semibold))
        }
        .padding(.vertical, 24)
    }
}

private struct Tip: View {
    let icon: String, title: String, text: String
    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon).foregroundStyle(Theme.mint)
                .frame(width: 36, height: 36)
                .background(RoundedRectangle(cornerRadius: 10).fill(Theme.mint.opacity(0.12)))
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.subheadline.weight(.semibold))
                Text(text).font(.caption).foregroundStyle(Theme.textDim)
            }
            Spacer(minLength: 0)
        }
        .card(padding: 12)
    }
}

// MARK: - Intestazione, direzioni, bilanciamento

private struct MixHeader: View {
    @Environment(MixSession.self) private var session
    var body: some View {
        @Bindable var session = session
        VStack(alignment: .leading, spacing: 8) {
            Text("NOME").font(.caption.weight(.semibold)).tracking(2).foregroundStyle(Theme.textDim)
            TextField("Nome del mix", text: $session.state.name)
                .font(.title2.bold())
                .textFieldStyle(.plain)
            HStack(spacing: 6) {
                Badge(text: "\(session.state.tracks.count) tracce")
                if let bpm = session.state.bpm { Badge(text: "\(formatBPM(bpm)) BPM") }
                if let key = session.state.key { Badge(text: "\(key.name) · \(key.camelot)") }
                Spacer()
                Button { session.autoMix() } label: { Label("Rifai il mix", systemImage: "wand.and.stars") }
                    .font(.caption)
                    .buttonStyle(.bordered)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }
}

private struct DirectionPicker: View {
    @Environment(MixSession.self) private var session
    var body: some View {
        let current = session.state.direction
        VStack(alignment: .leading, spacing: 12) {
            Text("TRE DIREZIONI").font(.caption.weight(.semibold)).tracking(2).foregroundStyle(Theme.textDim)
            HStack(spacing: 8) {
                ForEach(MixDirection.allCases) { d in
                    let color = Color(hex: d.colorHex)
                    Button { withAnimation(.snappy) { session.setDirection(d) } } label: {
                        Text(d.title)
                            .font(.headline.weight(.heavy))
                            .foregroundStyle(color)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(RoundedRectangle(cornerRadius: 16).fill(current == d ? color.opacity(0.16) : Theme.card))
                            .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(current == d ? color : Theme.stroke, lineWidth: current == d ? 2 : 1))
                    }
                    .buttonStyle(.plain)
                }
            }
            HStack(alignment: .top, spacing: 10) {
                Rectangle().fill(Color(hex: current.colorHex)).frame(width: 3)
                VStack(alignment: .leading, spacing: 4) {
                    Text(current.detail).font(.subheadline)
                    Text("Ideale per: \(current.ideal)").font(.caption).foregroundStyle(Theme.textDim)
                }
            }
            Text("Passa dall'una all'altra mentre il brano suona: la riproduzione resta allo stesso punto.")
                .font(.caption2)
                .foregroundStyle(Theme.textDim)
        }
        .card()
    }
}

private struct BalanceCard: View {
    @Environment(MixSession.self) private var session
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Picker("Bilanciamento", selection: Binding(get: { session.state.balance }, set: { session.setBalance($0) })) {
                ForEach(BalanceMode.allCases) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)
            Text(session.state.balance.detail).font(.caption).foregroundStyle(Theme.textDim)
        }
        .card()
    }
}

private struct MixTransportView: View {
    @Bindable var player: MixPlayer
    @State private var scrub: Double?

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 12) {
                Button { player.togglePlay() } label: {
                    Image(systemName: player.isPlaying ? "pause.circle.fill" : "play.circle.fill")
                        .font(.system(size: 46))
                        .foregroundStyle(Theme.warm)
                }
                .buttonStyle(.plain)
                .keyboardShortcut(.space, modifiers: [])
                VStack(spacing: 2) {
                    Slider(value: Binding(get: { scrub ?? player.position }, set: { scrub = $0 }),
                           in: 0...max(0.1, player.duration),
                           onEditingChanged: { editing in
                               if !editing, let s = scrub { player.seek(to: s); scrub = nil }
                           })
                    HStack {
                        Text((scrub ?? player.position).timeString)
                        Spacer()
                        Text(player.duration.timeString)
                    }
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(Theme.textDim)
                }
            }
            HStack(spacing: 14) {
                Text("LOOP").font(.caption2.weight(.bold)).foregroundStyle(Theme.textDim)
                Button("A") { player.setLoopStart() }
                Button("B") { player.setLoopEnd() }
                Button {
                    if player.loopStart != nil || player.loopEnd != nil { player.loopEnabled.toggle() }
                } label: { Image(systemName: "repeat").foregroundStyle(player.loopEnabled ? Theme.gold : .white.opacity(0.6)) }
                if let a = player.loopStart, let b = player.loopEnd {
                    Text("\(a.timeString) → \(b.timeString)").font(.caption.monospacedDigit())
                        .foregroundStyle(player.loopEnabled ? Theme.gold : Theme.textDim)
                    Button { player.clearLoop() } label: { Image(systemName: "xmark.circle") }.foregroundStyle(Theme.textDim)
                }
                Spacer()
            }
            .font(.headline.monospaced())
            .buttonStyle(.plain)
        }
        .card(padding: 12)
    }
}

// MARK: - Chat

private struct MixChatView: View {
    @Environment(MixSession.self) private var session
    @State private var text = ""
    static let suggestions = ["Voce più alta", "Batteria più incisiva", "Meno riverbero sulla chitarra", "Sposta le tastiere a sinistra",
                              "Stereo più ampio", "Abbassa un po' il basso", "Voce più pulita", "Intona la voce", "Più calda"]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Di' cosa senti. Il mix ti segue.").font(.headline)
                    Text("Ogni passaggio resta nella cronologia: puoi annullarlo o tornarci.").font(.caption).foregroundStyle(Theme.textDim)
                }
                Spacer()
                if !session.chat.isEmpty {
                    Button { session.undoLast() } label: { Label("Annulla ultimo", systemImage: "arrow.uturn.backward") }
                        .font(.caption)
                        .buttonStyle(.bordered)
                }
            }
            ForEach(session.chat) { entry in
                VStack(alignment: .leading, spacing: 8) {
                    Bubble(title: "TU", text: entry.request, tint: Theme.cyan)
                    VStack(alignment: .leading, spacing: 6) {
                        Text("STUDIO").font(.caption2.weight(.bold)).foregroundStyle(Theme.textDim)
                        Text(entry.reply).font(.subheadline)
                        if !entry.changes.isEmpty {
                            HStack(spacing: 8) {
                                Button { session.undo(entry.id) } label: { Label("Annulla", systemImage: "arrow.uturn.backward") }
                                Button { session.returnTo(entry.id) } label: { Label("Torna qui", systemImage: "arrow.turn.down.left") }
                            }
                            .font(.caption)
                            .buttonStyle(.bordered)
                        }
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Theme.cardStrong, in: RoundedRectangle(cornerRadius: 14))
                }
            }
            ScrollView(.horizontal) {
                HStack {
                    ForEach(Self.suggestions, id: \.self) { s in
                        Chip(title: "«\(s)»") { session.send(s) }
                    }
                }
            }
            .scrollIndicators(.hidden)
            HStack(alignment: .bottom) {
                TextField("es. voce più alta, più riverbero, stereo più ampio…", text: $text, axis: .vertical)
                    .lineLimit(1...3)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit(send)
                Button("Applica", action: send)
                    .buttonStyle(.borderedProminent)
                    .disabled(text.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
        .card()
    }

    private func send() {
        session.send(text)
        text = ""
    }
}

private struct Bubble: View {
    let title: String, text: String, tint: Color
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.caption2.weight(.bold)).foregroundStyle(tint)
            Text(text).font(.subheadline)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(tint.opacity(0.1), in: RoundedRectangle(cornerRadius: 14))
    }
}

// MARK: - Console

private struct MixConsole: View {
    @Environment(MixSession.self) private var session
    @State private var exploded: Set<MixGroup> = []

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("CONSOLE").font(.caption.weight(.semibold)).tracking(2).foregroundStyle(Theme.textDim)
            ForEach(MixGroup.allCases) { g in
                let tracks = session.state.tracks.filter { $0.role.group == g }
                if !tracks.isEmpty {
                    GroupCard(group: g, tracks: tracks, exploded: exploded.contains(g)) {
                        withAnimation(.snappy) {
                            if exploded.contains(g) { exploded.remove(g) } else { exploded.insert(g) }
                        }
                    }
                }
            }
        }
    }
}

private struct GroupCard: View {
    @Environment(MixSession.self) private var session
    let group: MixGroup
    let tracks: [MixTrack]
    let exploded: Bool
    let toggle: () -> Void

    private var binding: Binding<GroupSettings> {
        Binding(get: { session.state.group(group) }, set: { session.state.groups[group] = $0 })
    }

    var body: some View {
        let color = Color(hex: group.colorHex)
        let g = binding
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(group.title).font(.headline).foregroundStyle(color)
                    Text("\(tracks.count) \(tracks.count == 1 ? "traccia" : "tracce")").font(.caption2).foregroundStyle(Theme.textDim)
                }
                Spacer()
                ToggleSquare(label: "M", on: g.wrappedValue.muted, color: Theme.coral) { g.wrappedValue.muted.toggle() }
                ToggleSquare(label: "S", on: g.wrappedValue.solo, color: Theme.gold) { g.wrappedValue.solo.toggle() }
                Button(exploded ? "Comprimi" : "Esplodi \(tracks.count)", action: toggle)
                    .font(.caption.weight(.semibold))
                    .buttonStyle(.bordered)
            }
            SliderRow(title: "La tua regolazione", value: g.gainDB, range: -18...12, step: 0.5, format: "%+.1f dB")
            HStack(spacing: 16) {
                SliderRow(title: "Compressione", value: g.comp, range: 0...1, step: 0.05, format: "%.0f%%", scale: 100)
                SliderRow(title: "Riverbero", value: g.reverb, range: 0...1, step: 0.05, format: "%.0f%%", scale: 100)
            }
            Picker("Stile di compressione", selection: g.compStyle) {
                ForEach(CompStyle.allCases) { Text($0.title).tag($0) }
            }
            .font(.subheadline)
            if exploded {
                ForEach(tracks) { t in TrackStrip(id: t.id, color: color) }
            }
        }
        .padding(14)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(alignment: .top) {
            UnevenRoundedRectangle(topLeadingRadius: 18, topTrailingRadius: 18).fill(color).frame(height: 3)
        }
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(Theme.stroke))
        .tint(color)
    }
}

private struct TrackStrip: View {
    @Environment(MixSession.self) private var session
    let id: UUID
    let color: Color
    @State private var details = false

    private var track: Binding<MixTrack> {
        Binding(get: { session.state.tracks.first { $0.id == id } ?? MixTrack(name: "", file: "", role: .other) },
                set: { new in
                    if let i = session.state.tracks.firstIndex(where: { $0.id == id }) { session.state.tracks[i] = new }
                })
    }

    var body: some View {
        let t = track
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: t.wrappedValue.role.symbol).foregroundStyle(color)
                VStack(alignment: .leading, spacing: 1) {
                    Text(t.wrappedValue.name).font(.subheadline.weight(.semibold)).lineLimit(1)
                    Text(String(format: "auto %+.1f dB · picco %.1f dBFS", t.wrappedValue.autoGainDB, t.wrappedValue.peakDB ?? 0))
                        .font(.caption2.monospacedDigit()).foregroundStyle(Theme.textDim)
                }
                Spacer(minLength: 4)
                ToggleSquare(label: "M", on: t.wrappedValue.muted, color: Theme.coral) { t.wrappedValue.muted.toggle() }
                ToggleSquare(label: "S", on: t.wrappedValue.solo, color: Theme.gold) { t.wrappedValue.solo.toggle() }
            }
            SliderRow(title: "Regolazione", value: t.gainDB, range: -40...24, step: 0.5, format: "%+.1f dB")
            SliderRow(title: "Pan", value: t.pan, range: -1...1, step: 0.05, format: "%+.0f", scale: 100)
            DisclosureGroup(isExpanded: $details) {
                VStack(spacing: 8) {
                    Picker("Ruolo", selection: t.role) {
                        ForEach(MixTrack.Role.allCases) { Label($0.title, systemImage: $0.symbol).tag($0) }
                    }
                    SliderRow(title: "Passa-alto", value: t.highPassHz, range: 0...400, step: 5, format: "%.0f Hz")
                    SliderRow(title: "Passa-basso", value: t.lowPassHz, range: 2_000...20_000, step: 250, format: "%.0f Hz")
                    SliderRow(title: "Bassi (120 Hz)", value: t.lowDB, range: -12...12, step: 0.5, format: "%+.1f dB")
                    SliderRow(title: "Medi (500 Hz)", value: t.midDB, range: -12...12, step: 0.5, format: "%+.1f dB")
                    SliderRow(title: "Presenza (3 kHz)", value: t.presenceDB, range: -12...12, step: 0.5, format: "%+.1f dB")
                    SliderRow(title: "Aria (11 kHz)", value: t.airDB, range: -12...12, step: 0.5, format: "%+.1f dB")
                    SliderRow(title: "Compressione", value: t.comp, range: 0...1, step: 0.05, format: "%.0f%%", scale: 100)
                    SliderRow(title: "Mandata riverbero", value: t.reverbSend, range: 0...1, step: 0.05, format: "%.0f%%", scale: 100)
                    SliderRow(title: "Mandata delay (a tempo)", value: t.delaySend, range: 0...1, step: 0.05, format: "%.0f%%", scale: 100)
                    SliderRow(title: "Carattere analogico", value: t.saturation, range: 0...1, step: 0.05, format: "%.0f%%", scale: 100)
                    Toggle("Noise gate", isOn: t.gate)
                    SliderRow(title: "De-esser", value: t.deEss, range: 0...1, step: 0.05, format: "%.0f%%", scale: 100)
                    SliderRow(title: "Ampiezza (bassi al centro)", value: t.width, range: 0...2, step: 0.05, format: "%.0f%%", scale: 100)
                    Toggle("Inverti la fase", isOn: t.invertPhase)
                    Picker("Modulazione", selection: t.modulation) {
                        ForEach(ModulationType.allCases) { Text($0.title).tag($0) }
                    }
                    if t.wrappedValue.modulation != .none {
                        SliderRow(title: "Quantità", value: t.modMix, range: 0...1, step: 0.05, format: "%.0f%%", scale: 100)
                        SliderRow(title: "Velocità", value: t.modRate, range: 0.25...4, step: 0.05, format: "×%.2f")
                    }
                    SliderRow(title: "Si abbassa sulla cassa", value: t.duckByKick, range: 0...10, step: 0.5, format: "%.1f dB")
                    HStack {
                        Spacer()
                        Button("Rimuovi traccia", role: .destructive) { session.remove(id) }.font(.caption)
                    }
                }
                .padding(.top, 6)
            } label: {
                Text("EQ, dinamica ed effetti").font(.caption.weight(.semibold))
            }
        }
        .padding(12)
        .background(Theme.cardStrong, in: RoundedRectangle(cornerRadius: 14))
        .opacity(t.wrappedValue.muted ? 0.6 : 1)
    }
}

// MARK: - Intonazione

private struct PitchCard: View {
    @Environment(MixSession.self) private var session

    var body: some View {
        let vocals = session.state.tracks.filter { $0.role.group == .vocals }
        if !vocals.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Image(systemName: "tuningfork").foregroundStyle(Theme.cyan)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Correzione automatica del pitch").font(.headline)
                        Text("Porta \(vocals.count == 1 ? "la voce" : "le \(vocals.count) voci") sulla tonalità del brano.")
                            .font(.caption).foregroundStyle(Theme.textDim)
                    }
                }
                ForEach(vocals) { t in PitchRow(track: t) }
            }
            .card()
        }
    }
}

private struct PitchRow: View {
    @Environment(MixSession.self) private var session
    let track: MixTrack
    @State private var draft = PitchCorrection()
    @State private var loaded = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Toggle(isOn: Binding(get: { track.pitch.enabled }, set: { on in
                var p = draft
                p.enabled = on
                session.setPitch(track.id, p)
            })) {
                Text(track.name).font(.subheadline.weight(.semibold))
            }
            if track.pitch.enabled {
                Picker("Tonalità", selection: $draft.keyOverride) {
                    Text("Rilevata" + (session.state.key.map { ": \($0.name)" } ?? "")).tag(MusicalKey?.none)
                    ForEach(0..<12, id: \.self) { tonic in
                        Text(MusicalKey.name(tonic: tonic, minor: false)).tag(Optional(MusicalKey(tonic: tonic, minor: false, confidence: 1)))
                        Text(MusicalKey.name(tonic: tonic, minor: true)).tag(Optional(MusicalKey(tonic: tonic, minor: true, confidence: 1)))
                    }
                }
                Picker("Tipo di voce", selection: $draft.voice) {
                    ForEach(PitchCorrection.Voice.allCases) { Text($0.title).tag($0) }
                }
                SliderRow(title: "Intensità", value: $draft.strength, range: 0...1, step: 0.05, format: "%.0f%%", scale: 100)
                Text(draft.strength < 0.5 ? "Naturale" : (draft.strength < 0.85 ? "Moderna, controllata" : "Effetto marcato"))
                    .font(.caption2).foregroundStyle(Theme.textDim)
                SliderRow(title: "Fluidità", value: $draft.smoothness, range: 0...1, step: 0.05, format: "%.0f%%", scale: 100)
                FixSpotsEditor(spots: $draft.spots, defaultStrength: draft.strength)
                if draft != track.pitch {
                    Button("Applica l'intonazione") { session.setPitch(track.id, draft) }
                        .buttonStyle(.borderedProminent)
                }
            }
        }
        .onAppear {
            if !loaded { draft = track.pitch; loaded = true }
        }
    }
}

// MARK: - Extra: riverbero e preset

private struct MixExtrasCard: View {
    @Environment(MixSession.self) private var session
    @State private var presetName = ""
    @State private var askingName = false

    var body: some View {
        @Bindable var session = session
        VStack(alignment: .leading, spacing: 12) {
            Picker("Genere", selection: Binding(get: { session.state.genre }, set: { session.setGenre($0) })) {
                ForEach(Genre.allCases) { Text($0.title).tag($0) }
            }
            Toggle("Riverbero e delay si fanno da parte quando canta la voce", isOn: $session.state.duckReturns)
            Toggle("Controllo mono", isOn: $session.state.monoCheck)
            Picker("Stile del riverbero", selection: $session.state.reverbStyle) {
                ForEach(ReverbStyle.allCases) { Text($0.title).tag($0) }
            }
            if let bpm = session.state.bpm {
                Text("Delay sincronizzato a \(formatBPM(bpm)) BPM (croma puntata)").font(.caption).foregroundStyle(Theme.textDim)
            }
            Divider().overlay(Theme.stroke)
            HStack {
                Text("Preset").font(.headline)
                Spacer()
                Button { askingName = true } label: { Label("Salva il mix come preset", systemImage: "square.and.arrow.down") }
                    .font(.caption)
                    .buttonStyle(.bordered)
            }
            if session.presets.isEmpty {
                Text("Salva le regolazioni per riusarle sul prossimo brano: si applicano per ruolo (voce, batteria, basso…).")
                    .font(.caption).foregroundStyle(Theme.textDim)
            }
            ForEach(session.presets) { p in
                HStack {
                    Text(p.name)
                    Spacer()
                    Button("Applica") { session.applyPreset(p) }.font(.caption)
                    Button(role: .destructive) { session.deletePreset(p.id) } label: { Image(systemName: "trash") }.font(.caption)
                }
            }
        }
        .card()
        .alert("Nome del preset", isPresented: $askingName) {
            TextField("es. Rock chitarre larghe", text: $presetName)
            Button("Salva") {
                if !presetName.isEmpty { session.savePreset(name: presetName) }
                presetName = ""
            }
            Button("Annulla", role: .cancel) {}
        }
    }
}

// MARK: - Esportazione

private struct MixExportCard: View {
    @Environment(MixSession.self) private var session
    @Environment(Router.self) private var router
    @Binding var format: ExportFormat

    var body: some View {
        @Bindable var session = session
        VStack(alignment: .leading, spacing: 12) {
            SliderRow(title: "Bus master", value: $session.state.masterDB, range: -24...12, step: 0.5, format: "%+.1f dB")
            Picker("Formato", selection: $format) {
                ForEach(ExportFormat.allCases) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)
            ViewThatFits {
                HStack { buttons }
                VStack(alignment: .leading) { buttons }
            }
            .disabled(session.busy != nil)
            ForEach(session.exportedURLs, id: \.self) { url in
                HStack {
                    Image(systemName: "checkmark.circle.fill").foregroundStyle(Theme.mint)
                    Text(url.lastPathComponent).font(.caption).lineLimit(1)
                    Spacer()
                    Button { router.sendToMastering(url) } label: { Image(systemName: "dial.medium") }
                    ShareLink(item: url) { Image(systemName: "square.and.arrow.up") }
                }
            }
        }
        .card()
    }

    @ViewBuilder private var buttons: some View {
        Button { session.export(format: format) } label: {
            Label("Scarica «\(session.state.direction.title)»", systemImage: "square.and.arrow.down")
        }
        .buttonStyle(.bordered)
        Button { session.export(format: format, allDirections: true) } label: {
            Label("Scarica i 3 mix", systemImage: "square.stack.3d.down.right")
        }
        .buttonStyle(.bordered)
        Button {
            session.exportForMastering { url, version in router.sendToMastering(url, version: version) }
        } label: { Label("Masterizza «\(session.state.direction.title)»", systemImage: "dial.medium") }
            .buttonStyle(.borderedProminent)
    }
}

/// Punti da correggere con un'intensità propria (il resto della voce usa l'intensità generale).
private struct FixSpotsEditor: View {
    @Environment(MixSession.self) private var session
    @Binding var spots: [PitchCorrection.FixSpot]
    let defaultStrength: Double

    var body: some View {
        DisclosureGroup("Punti da correggere (\(spots.count))") {
            VStack(alignment: .leading, spacing: 8) {
                Text("Metti un loop A-B sulla frase e aggiungila: avrà la sua intensità.")
                    .font(.caption).foregroundStyle(Theme.textDim)
                ForEach($spots) { $spot in
                    VStack(alignment: .leading) {
                        HStack {
                            Text("\(spot.start.timeString) → \(spot.end.timeString)").font(.caption.monospacedDigit())
                            Spacer()
                            Button(role: .destructive) { spots.removeAll { $0.id == spot.id } } label: { Image(systemName: "trash") }
                                .font(.caption)
                        }
                        SliderRow(title: "Intensità", value: $spot.strength, range: 0...1, step: 0.05, format: "%.0f%%", scale: 100)
                    }
                }
                Button {
                    if let p = session.player {
                        let a = p.loopStart ?? max(0, p.position - 2)
                        let b = p.loopEnd ?? (a + 4)
                        spots.append(.init(start: a, end: b, strength: min(1, defaultStrength + 0.3)))
                    }
                } label: { Label("Aggiungi la sezione in loop", systemImage: "plus") }
                    .font(.caption)
            }
        }
        .font(.subheadline)
    }
}
