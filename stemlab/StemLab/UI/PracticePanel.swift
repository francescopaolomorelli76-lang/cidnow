import SwiftUI

/// Strumenti per esercitarsi: velocità, tonalità, metronomo e tap tempo.
struct PracticePanel: View {
    @EnvironmentObject private var library: Library
    let project: Project
    @ObservedObject var mixer: MixerEngine

    @State private var editBPM: Double = 120
    @State private var editOffset: Double = 0
    @State private var taps: [Date] = []
    @State private var applying = false

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("ESERCITATI")
                .font(.caption.weight(.semibold))
                .tracking(2)
                .foregroundStyle(Theme.textDim)

            // Velocità
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Label("Velocità", systemImage: "gauge.with.dots.needle.33percent")
                    Spacer()
                    Text("\(Int((mixer.rate * 100).rounded()))%")
                        .monospacedDigit()
                        .foregroundStyle(mixer.rate == 1 ? .white : Theme.gold)
                    if let bpm = project.bpm, mixer.rate != 1 {
                        Text("· \(formatBPM(bpm * Double(mixer.rate))) BPM")
                            .font(.caption)
                            .foregroundStyle(Theme.textDim)
                    }
                }
                Slider(value: $mixer.rate, in: 0.5...1.5, step: 0.05)
                HStack(spacing: 8) {
                    ForEach([0.5, 0.75, 0.9, 1.0], id: \.self) { r in
                        Chip(title: "\(Int(r * 100))%", selected: abs(Double(mixer.rate) - r) < 0.001) {
                            mixer.rate = Float(r)
                        }
                    }
                }
            }

            Divider().overlay(Theme.stroke)

            // Tonalità
            HStack {
                Label("Tonalità", systemImage: "tuningfork")
                Spacer()
                Button { mixer.semitones = max(-12, mixer.semitones - 1) } label: { Image(systemName: "minus.circle.fill") }
                    .buttonStyle(.plain)
                Text(mixer.semitones == 0 ? "originale" : String(format: "%+d st", mixer.semitones))
                    .monospacedDigit()
                    .frame(minWidth: 84)
                    .foregroundStyle(mixer.semitones == 0 ? .white : Theme.gold)
                Button { mixer.semitones = min(12, mixer.semitones + 1) } label: { Image(systemName: "plus.circle.fill") }
                    .buttonStyle(.plain)
            }
            .font(.body)
            if let key = project.key, mixer.semitones != 0 {
                let k = key.transposed(by: mixer.semitones)
                Text("\(key.name) → \(k.name) (\(k.camelot))")
                    .font(.caption)
                    .foregroundStyle(Theme.textDim)
            }
            if mixer.rate != 1 || mixer.semitones != 0 {
                Button("Ripristina velocità e tonalità") {
                    mixer.rate = 1
                    mixer.semitones = 0
                }
                .font(.caption)
            }

            Divider().overlay(Theme.stroke)

            // Metronomo
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Label("Tempo", systemImage: "metronome")
                    Spacer()
                    Button { editBPM = max(40, (editBPM - 1).rounded()) } label: { Image(systemName: "minus.circle.fill") }
                        .buttonStyle(.plain)
                    Text("\(formatBPM(editBPM)) BPM")
                        .monospacedDigit()
                        .frame(minWidth: 84)
                    Button { editBPM = min(240, (editBPM + 1).rounded()) } label: { Image(systemName: "plus.circle.fill") }
                        .buttonStyle(.plain)
                }
                HStack(spacing: 8) {
                    Chip(title: "÷2") { editBPM = max(40, editBPM / 2) }
                    Chip(title: "×2") { editBPM = min(240, editBPM * 2) }
                    Chip(title: "Batti il tempo", systemImage: "hand.tap") { tap() }
                }
                HStack {
                    Text("Allineamento").font(.caption).foregroundStyle(Theme.textDim)
                    Slider(value: $editOffset, in: 0...max(0.25, 60 / editBPM))
                    Text("\(Int(editOffset * 1000)) ms").font(.caption.monospacedDigit()).frame(width: 60, alignment: .trailing)
                }
                if changed {
                    Button {
                        apply()
                    } label: {
                        HStack {
                            if applying { ProgressView().controlSize(.small) }
                            Text(project.hasClick ? "Aggiorna il metronomo" : "Crea il metronomo")
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(applying)
                }
            }
        }
        .card()
        .onAppear {
            editBPM = project.bpm ?? 120
            editOffset = project.beatOffset ?? 0
        }
    }

    private var changed: Bool {
        !project.hasClick || abs(editBPM - (project.bpm ?? 0)) > 0.01 || abs(editOffset - (project.beatOffset ?? 0)) > 0.001
    }

    private func tap() {
        let now = Date()
        taps = taps.filter { now.timeIntervalSince($0) < 3 } + [now]
        guard taps.count >= 3 else { return }
        let intervals = zip(taps.dropFirst(), taps).map { $0.timeIntervalSince($1) }
        let avg = intervals.reduce(0, +) / Double(intervals.count)
        if avg > 0 { editBPM = min(240, max(40, (60 / avg * 10).rounded() / 10)) }
    }

    private func apply() {
        applying = true
        let bpm = editBPM, offset = editOffset
        Task {
            do {
                try await library.regenerateClick(project.id, bpm: bpm, offset: offset)
                mixer.reloadClick(from: library.folder(for: project.id).appendingPathComponent("click.caf"))
                mixer.clickEnabled = true
            } catch {
                library.lastError = error.localizedDescription
            }
            applying = false
        }
    }
}
