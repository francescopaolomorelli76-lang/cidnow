import SwiftUI
import UniformTypeIdentifiers

struct MasteringView: View {
    @Environment(MasteringSession.self) private var session
    @Environment(Router.self) private var router
    @State private var importing = false
    @State private var importingReference = false
    @AppStorage("masterFormat") private var format: ExportFormat = .wav24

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
        @Bindable var session = session
        return VStack(alignment: .leading, spacing: 12) {
            Text("STILE").font(.caption.weight(.semibold)).tracking(2).foregroundStyle(Theme.textDim)
            ScrollView(.horizontal) {
                HStack {
                    ForEach(MasterSettings.styles) { style in
                        Chip(title: style.id, selected: isStyle(style.settings)) {
                            var s = style.settings
                            s.ceilingDB = session.settings.ceilingDB
                            session.settings = s
                        }
                    }
                }
            }
            .scrollIndicators(.hidden)
            Text("LOUDNESS").font(.caption.weight(.semibold)).tracking(2).foregroundStyle(Theme.textDim)
            ScrollView(.horizontal) {
                HStack {
                    ForEach(MasterSettings.loudnessTargets) { item in
                        Chip(title: item.name, selected: session.settings.targetLUFS == item.value) {
                            session.settings.targetLUFS = item.value
                        }
                    }
                }
            }
            .scrollIndicators(.hidden)
        }
        .card()
    }

    private func isStyle(_ s: MasterSettings) -> Bool {
        var a = s
        a.ceilingDB = session.settings.ceilingDB
        a.targetLUFS = session.settings.targetLUFS
        var b = session.settings
        b.targetLUFS = a.targetLUFS
        return a == b
    }

    private var controlsCard: some View {
        @Bindable var session = session
        return VStack(alignment: .leading, spacing: 12) {
            Text("REGOLAZIONI").font(.caption.weight(.semibold)).tracking(2).foregroundStyle(Theme.textDim)
            SliderRow(title: "Loudness", value: $session.settings.targetLUFS, range: -20...(-6), step: 0.5, format: "%.1f LUFS")
            SliderRow(title: "Bassi", value: $session.settings.bassDB, range: -6...6, step: 0.5, format: "%+.1f dB")
            SliderRow(title: "Presenza", value: $session.settings.presenceDB, range: -6...6, step: 0.5, format: "%+.1f dB")
            SliderRow(title: "Aria", value: $session.settings.airDB, range: -6...6, step: 0.5, format: "%+.1f dB")
            SliderRow(title: "Ampiezza", value: $session.settings.width, range: 0...2, step: 0.05, format: "%.0f%%", scale: 100)
            SliderRow(title: "Compressione", value: $session.settings.compression, range: 0...1, step: 0.05, format: "%.0f%%", scale: 100)
            SliderRow(title: "True peak max", value: $session.settings.ceilingDB, range: -3...(-0.1), step: 0.1, format: "%.1f dBTP")
            Toggle("Bassi in mono (sotto 120 Hz)", isOn: $session.settings.monoBass)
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
