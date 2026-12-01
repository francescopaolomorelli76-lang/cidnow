import SwiftUI
#if os(iOS)
import UIKit
#else
import AppKit
#endif

/// Accordi del brano, sincronizzati con la riproduzione, con capotasto e trasposizione.
struct ChordsCard: View {
    let chords: [ChordSegment]
    @ObservedObject var mixer: MixerEngine
    @State private var expanded = false
    @State private var detailed = false
    @State private var capo = 0
    @State private var showAll = false
    @State private var copied = false

    private var shift: Int { mixer.semitones - capo }

    private var current: Int? {
        chords.firstIndex { mixer.position >= $0.start && mixer.position < $0.end }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                Image(systemName: "pianokeys")
                    .foregroundStyle(Theme.gold)
                    .frame(width: 40, height: 40)
                    .background(Circle().fill(Theme.gold.opacity(0.12)))
                VStack(alignment: .leading, spacing: 2) {
                    Text("Accordi").font(.headline)
                    upcoming
                }
                Spacer()
                Button { withAnimation(.smooth25) { expanded.toggle() } } label: {
                    Image(systemName: expanded ? "chevron.up" : "chevron.down")
                }
                .buttonStyle(.bordered)
            }
            if expanded {
                HStack {
                    Picker("", selection: $detailed) {
                        Text("Semplice").tag(false)
                        Text("Dettagliato").tag(true)
                    }
                    .pickerStyle(.segmented)
                    .frame(maxWidth: 240)
                    Spacer()
                    Picker("Capotasto", selection: $capo) {
                        Text("Nessun capo").tag(0)
                        ForEach(1..<10, id: \.self) { Text("Capo \($0)").tag($0) }
                    }
                }
                HStack {
                    Spacer()
                    Button(copied ? "Copiato" : "Copia") { copy() }.buttonStyle(.bordered)
                    Button(showAll ? "Mostra meno" : "Mostra tutto") { showAll.toggle() }.buttonStyle(.bordered)
                }
                .font(.caption)
                let list = Array(chords.enumerated()).filter { $0.element.root != nil || detailed }
                LazyVGrid(columns: [GridItem(.adaptive(minimum: detailed ? 110 : 70), spacing: 8)], spacing: 8) {
                    ForEach(showAll ? list : Array(list.prefix(24)), id: \.offset) { item in
                        let on = item.offset == current
                        Button { mixer.seek(to: item.element.start) } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.element.name(transpose: shift)).font(.headline)
                                if detailed {
                                    Text(item.element.start.timeString).font(.caption2.monospacedDigit()).foregroundStyle(Theme.textDim)
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(10)
                            .background(RoundedRectangle(cornerRadius: 12).fill(on ? Theme.gold.opacity(0.18) : Theme.cardStrong))
                            .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(on ? Theme.gold : Theme.stroke))
                            .foregroundStyle(on ? Theme.gold : .white)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .card()
    }

    private var upcoming: some View {
        let start = current ?? 0
        let next = chords[min(start, chords.count)...].filter { $0.root != nil }.prefix(6)
        return HStack(spacing: 10) {
            ForEach(Array(next.enumerated()), id: \.offset) { i, c in
                Text(c.name(transpose: shift))
                    .font(i == 0 ? .title3.weight(.heavy) : .subheadline)
                    .foregroundStyle(i == 0 ? Theme.gold : Theme.textDim)
            }
        }
        .lineLimit(1)
    }

    private func copy() {
        let text = chords.filter { $0.root != nil }.map { $0.name(transpose: shift) }.joined(separator: " ")
        #if os(iOS)
        UIPasteboard.general.string = text
        #else
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        #endif
        copied = true
    }
}
