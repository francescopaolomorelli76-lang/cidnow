import SwiftUI
import UniformTypeIdentifiers

struct MasteringView: View {
    @Environment(MasteringSession.self) private var session
    @Environment(Router.self) private var router
    @State private var importing = false
    @State private var importingReference = false
    @AppStorage("masterFormat") private var format: ExportFormat = .wav24
    @State private var advanced = true
    @State private var askingName = false
    @State private var versionName = ""

    var body: some View {
        NavigationStack {
            ZStack {
                AppBackground()
                ScrollView {
                    VStack(spacing: 18) {
                        if session.audio == nil {
                            empty
                        } else {
                            playerCard
                            stylesCard
                            controlsCard
                            referenceCard
                            exportCard
                        }
                    }
                    .padding(16)
                    .frame(maxWidth: 820)
                    .frame(maxWidth: .infinity)
                }
            }
            .navigationTitle("Mastering")
            .toolbar {
                if session.audio != nil {
                    ToolbarItem(placement: .primaryAction) {
                        Button { importing = true } label: { Label("Altro brano", systemImage: "arrow.triangle.2.circlepath") }
                    }
                }
            }
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: ContentView.importTypes) { result in
            if case .success(let url) = result { session.load(url) }
        }
        .fileImporter(isPresented: $importingReference, allowedContentTypes: ContentView.importTypes) { result in
            if case .success(let url) = result { session.loadReference(url) }
        }
        .dropDestination(for: URL.self) { urls, _ in
            guard let url = urls.first(where: \.isFileURL) else { return false }
            session.load(url)
            return true
        }
        .onAppear(perform: consumeRoute)
        .onChange(of: router.masterInput) { _, _ in consumeRoute() }
        .alert("Errore", isPresented: Binding(get: { session.error != nil }, set: { if !$0 { session.error = nil } })) {
            Button("OK", role: .cancel) {}
        } message: { Text(session.error ?? "") }
    }

    private func consumeRoute() {
        if let url = router.masterInput {
            router.masterInput = nil
            if let v = router.masterVersion {
                router.masterVersion = nil
                session.selectVersion(v)
            }
            session.load(url)
        }
    }

    private var empty: some View {
        VStack(spacing: 20) {
            Image(systemName: "dial.medium")
                .font(.system(size: 60, weight: .light))
                .foregroundStyle(Theme.warm)
            Text("Mastering in tempo reale").font(.largeTitle.bold()).multilineTextAlignment(.center)
            Text("Loudness per Spotify, Apple Music o club, true peak sotto controllo, bassi, presenza, aria e ampiezza. Ascolti il risultato mentre muovi i cursori e confronti con l'originale allo stesso volume.")
                .multilineTextAlignment(.center)
                .foregroundStyle(Theme.textDim)
            if session.loading {
                ProgressView("Analisi del brano…")
            } else {
                Button { importing = true } label: { Label("Carica il brano da masterizzare", systemImage: "arrow.up.circle.fill") }
                    .buttonStyle(GradientButtonStyle())
                    .frame(maxWidth: 380)
            }
        }
        .padding(.vertical, 40)
    }

    private var playerCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(session.title ?? "").font(.title2.bold()).lineLimit(2)
            if let player = session.player {
                MasterTransport(player: player)
            }
            if let input = session.inputReport, let player = session.player {
                HStack(spacing: 10) {
                    MeterTile(title: "Originale", value: String(format: "%.1f LUFS", input.integrated),
                              detail: String(format: "TP %.1f dB", input.truePeak))
                    MeterTile(title: "Ora", value: player.momentaryLUFS > -60 ? String(format: "%.1f LUFS", player.momentaryLUFS) : "—",
                              detail: String(format: "picco %.1f dB", player.peakDB), highlight: !player.bypass)
                    MeterTile(title: "Riduzione", value: String(format: "%.1f dB", min(0, player.reductionDB)),
                              detail: session.computing ? "calcolo…" : String(format: "guadagno %+.1f dB", session.makeupDB))
                }
            }
        }
        .card()
    }

    private var stylesCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("VERSIONI MASTER").font(.caption.weight(.semibold)).tracking(2).foregroundStyle(Theme.textDim)
            HStack(spacing: 8) {
                ForEach(MasterSettings.Version.allCases) { v in
                    let color = Color(hex: v.colorHex)
                    let on = session.version == v
                    Button { withAnimation(.snappy) { session.selectVersion(v) } } label: {
                        VStack(spacing: 6) {
                            Image(systemName: v == .open ? "waveform" : (v == .modern ? "waveform.path" : "chart.bar.fill"))
                                .foregroundStyle(color)
                            Text(v.title).font(.headline.weight(.heavy))
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(RoundedRectangle(cornerRadius: 16).fill(on ? color.opacity(0.18) : Theme.card))
                        .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(on ? color : Theme.stroke, lineWidth: on ? 2 : 1))
                    }
                    .buttonStyle(.plain)
                }
            }
            if let v = session.version {
                Text(v.detail).font(.subheadline).foregroundStyle(Theme.textDim)
            } else if let name = session.savedVersionName {
                Label("Versione salvata: \(name)", systemImage: "bookmark.fill").font(.subheadline).foregroundStyle(Theme.gold)
            }
            if !session.savedVersions.isEmpty {
                ScrollView(.horizontal) {
                    HStack {
                        ForEach(session.savedVersions) { m in
                            Chip(title: m.name, systemImage: "bookmark", selected: session.savedVersionName == m.name) { session.selectSaved(m) }
                                .contextMenu {
                                    Button(role: .destructive) { session.deleteSaved(m.id) } label: { Label("Elimina", systemImage: "trash") }
                                }
                        }
                    }
                }
                .scrollIndicators(.hidden)
            }
            HStack {
                Button { session.resetToVersion() } label: { Label("Reimposta", systemImage: "arrow.counterclockwise") }
                    .buttonStyle(.bordered)
                Button { askingName = true } label: { Label("Salva come nuova versione", systemImage: "square.and.arrow.down") }
                    .buttonStyle(.borderedProminent)
            }
            .font(.subheadline)
        }
        .card()
        .alert("Nome della versione", isPresented: $askingName) {
            TextField("es. Radio, Live, Demo", text: $versionName)
            Button("Salva") { session.saveVersion(name: versionName); versionName = "" }
            Button("Annulla", role: .cancel) {}
        }
    }

    private var controlsCard: some View {
        @Bindable var session = session
        return VStack(alignment: .leading, spacing: 14) {
            Picker("", selection: $advanced) {
                Text("Avanzato").tag(true)
                Text("Chat").tag(false)
            }
            .pickerStyle(.segmented)
            if advanced {
                Group {
                    Text("LIVELLO").sectionTitle()
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 8)], spacing: 8) {
                        ForEach(MasterSettings.loudnessTargets) { t in
                            let on = abs(session.settings.targetLUFS - t.value) < 0.05 && abs(session.settings.ceilingDB - t.ceiling) < 0.01
                            Button {
                                session.settings.targetLUFS = t.value
                                session.settings.ceilingDB = t.ceiling
                            } label: {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(t.name).font(.subheadline.weight(.bold))
                                    Text(String(format: "%.1f LUFS / %.2f dBTP", t.value, t.ceiling)).font(.caption2.monospacedDigit())
                                        .foregroundStyle(Theme.textDim)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(10)
                                .background(RoundedRectangle(cornerRadius: 12).fill(on ? Theme.gold.opacity(0.15) : Theme.cardStrong))
                                .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(on ? Theme.gold : Theme.stroke))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    SliderRow(title: "Loudness", value: $session.settings.targetLUFS, range: -20...(-6), step: 0.1, format: "%.1f LUFS")
                    SliderRow(title: "Soglia di picco", value: $session.settings.ceilingDB, range: -3...(-0.1), step: 0.05, format: "%.2f dBTP")
                }
                Group {
                    Text("TONO").sectionTitle()
                    SliderRow(title: "Calore", value: $session.settings.warmthDB, range: -4...4, step: 0.1, format: "%+.1f dB")
                    SliderRow(title: "Chiarezza del mix", value: $session.settings.presenceDB, range: -6...6, step: 0.1, format: "%+.1f dB")
                    SliderRow(title: "Aria", value: $session.settings.airDB, range: -6...6, step: 0.1, format: "%+.1f dB")
                    SliderRow(title: "Controllo asprezza", value: $session.settings.harshnessDB, range: 0...6, step: 0.1, format: "%.1f dB")
                }
                Group {
                    Text("VOCE").sectionTitle()
                    SliderRow(title: "Focus vocale", value: $session.settings.vocalFocusDB, range: -4...4, step: 0.1, format: "%+.1f dB")
                }
                Group {
                    Text("BASSI").sectionTitle()
                    SliderRow(title: "Peso dei bassi", value: $session.settings.bassDB, range: -6...6, step: 0.1, format: "%+.1f dB")
                    SliderRow(title: "Pulizia dei medio-bassi", value: $session.settings.lowMidCleanDB, range: 0...6, step: 0.1, format: "%.1f dB")
                    Toggle("Bassi al centro (sotto 120 Hz)", isOn: $session.settings.monoBass)
                    if session.settings.monoBass {
                        SliderRow(title: "Ampiezza dei bassi", value: $session.settings.bassWidth, range: 0...1, step: 0.05, format: "%.0f%%", scale: 100)
                    }
                }
                Group {
                    Text("SPAZIO / DINAMICA").sectionTitle()
                    SliderRow(title: "Ampiezza stereo", value: $session.settings.width, range: 0...2, step: 0.01, format: "%.0f%%", scale: 100)
                    SliderRow(title: "Intensità del mastering", value: $session.settings.compression, range: 0...1, step: 0.05, format: "%.0f%%", scale: 100)
                    SliderRow(title: "Recupero (rilascio del limiter)", value: $session.settings.recovery, range: 0...1, step: 0.05, format: "%.0f%%", scale: 100)
                    Text("Punch / coesione").font(.subheadline)
                    HStack {
                        ForEach(MasterPunch.allCases) { p in
                            Chip(title: p.title, selected: session.settings.punch == p) { session.settings.punch = p }
                        }
                    }
                }
            } else {
                MasterChatView()
            }
        }
        .card()
    }

    private var referenceCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("MASTERING CON RIFERIMENTO").font(.caption.weight(.semibold)).tracking(2).foregroundStyle(Theme.textDim)
            Text("Carica un brano che suona come vorresti: timbro, ampiezza e loudness del master lo seguiranno.")
                .font(.subheadline)
                .foregroundStyle(Theme.textDim)
            HStack {
                Button { importingReference = true } label: { Label("Carica riferimento", systemImage: "waveform.badge.magnifyingglass") }
                    .buttonStyle(.bordered)
                if let name = session.referenceName {
                    Label(name, systemImage: "checkmark.circle.fill").foregroundStyle(Theme.mint).lineLimit(1)
                }
            }
        }
        .card()
    }

    private var exportCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("SCARICA IL MASTER").font(.caption.weight(.semibold)).tracking(2).foregroundStyle(Theme.textDim)
            Picker("Formato", selection: $format) {
                ForEach(ExportFormat.allCases) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)
            if session.exporting {
                ProgressView(value: session.exportProgress)
            } else {
                Button { session.export(format: format) } label: { Label("Esporta il master", systemImage: "square.and.arrow.down") }
                    .buttonStyle(GradientButtonStyle())
            }
            if let result = session.exported {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(result.url.lastPathComponent).font(.subheadline.weight(.semibold)).lineLimit(1)
                        Text(String(format: "%.1f LUFS · true peak %.1f dBTP · LRA %.1f LU",
                                    result.report.integrated, result.report.truePeak, result.report.range))
                            .font(.caption)
                            .foregroundStyle(Theme.mint)
                    }
                    Spacer()
                    ShareLink(item: result.url) { Image(systemName: "square.and.arrow.up") }
                }
            }
        }
        .card()
    }
}

struct MasterTransport: View {
    @Bindable var player: MasterPlayer
    @State private var scrub: Double?

    var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: 14) {
                Button { player.togglePlay() } label: {
                    Image(systemName: player.isPlaying ? "pause.circle.fill" : "play.circle.fill")
                        .font(.system(size: 48))
                        .foregroundStyle(Theme.warm)
                }
                .buttonStyle(.plain)
                .keyboardShortcut(.space, modifiers: [])
                Picker("Ascolta", selection: $player.bypass) {
                    Text("Master").tag(false)
                    Text("Originale").tag(true)
                }
                .pickerStyle(.segmented)
            }
            Slider(value: Binding(get: { scrub ?? player.position }, set: { scrub = $0 }),
                   in: 0...max(0.1, player.duration),
                   onEditingChanged: { editing in
                       if !editing, let s = scrub {
                           player.seek(to: s)
                           scrub = nil
                       }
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
}

struct MeterTile: View {
    let title: String
    let value: String
    let detail: String
    var highlight = false

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title.uppercased()).font(.caption2.weight(.semibold)).foregroundStyle(Theme.textDim)
            Text(value).font(.headline.monospacedDigit()).foregroundStyle(highlight ? Theme.mint : .white)
                .minimumScaleFactor(0.7).lineLimit(1)
            Text(detail).font(.caption2.monospacedDigit()).foregroundStyle(Theme.textDim).lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(Theme.cardStrong, in: RoundedRectangle(cornerRadius: 12))
    }
}

struct SliderRow: View {
    let title: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    var step: Double = 0.1
    var format = "%.1f"
    var scale: Double = 1

    var body: some View {
        VStack(spacing: 2) {
            HStack {
                Text(title)
                Spacer()
                Text(String(format: format, value * scale)).monospacedDigit().foregroundStyle(Theme.textDim)
            }
            .font(.subheadline)
            Slider(value: $value, in: range, step: step)
        }
    }
}

extension Text {
    func sectionTitle() -> some View {
        self.font(.caption.weight(.heavy)).tracking(2).foregroundStyle(Theme.gold.opacity(0.85)).padding(.top, 4)
    }
}

private struct MasterChatView: View {
    @Environment(MasteringSession.self) private var session
    @State private var text = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Descrivi il suono che vuoi").font(.headline)
            Text("Per esempio più bassi, alte più morbide, una voce più chiara o un master più ampio. Senti subito il risultato.")
                .font(.caption).foregroundStyle(Theme.textDim)
            ForEach(session.chat, id: \.id) { e in
                VStack(alignment: .leading, spacing: 4) {
                    Text(e.request).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.gold)
                    HStack(alignment: .top) {
                        Text(e.reply).font(.caption)
                        Spacer()
                        Button("Annulla") { session.undoChat(e.id) }.font(.caption).buttonStyle(.bordered)
                    }
                }
                .padding(10)
                .background(Theme.cardStrong, in: RoundedRectangle(cornerRadius: 12))
            }
            ScrollView(.horizontal) {
                HStack {
                    ForEach(["Alza ancora un po' il basso", "Alte più morbide", "Voce più chiara", "Master più ampio", "Più punch", "Più dinamica"], id: \.self) { s in
                        Chip(title: s) { session.send(s) }
                    }
                }
            }
            .scrollIndicators(.hidden)
            HStack {
                TextField("Prova «alza ancora un po' il basso»", text: $text)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit(send)
                Button("Invia", action: send).buttonStyle(.borderedProminent).disabled(text.isEmpty)
            }
        }
    }

    private func send() {
        session.send(text)
        text = ""
    }
}
