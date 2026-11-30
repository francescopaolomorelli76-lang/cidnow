import Foundation

/// Interpreta richieste in italiano (anche alcune in inglese) e modifica lo stato del mix.
/// Restituisce l'elenco leggibile delle modifiche fatte.
enum MixInstructions {
    static func apply(_ text: String, to s: inout MixState) -> [String] {
        var changes: [String] = []
        let lower = " " + text.lowercased()
            .replacingOccurrences(of: "’", with: "'")
            .replacingOccurrences(of: "«", with: " ")
            .replacingOccurrences(of: "»", with: " ") + " "
        var parts = [lower]
        for sep in [",", ".", ";", " e poi ", " poi ", " e ", " and "] {
            parts = parts.flatMap { $0.components(separatedBy: sep) }
        }
        // «alza batteria e basso»: una parte senza un'azione si unisce alla precedente.
        var clauses: [String] = []
        for p in parts {
            if let last = clauses.last, !hasIntent(" " + p + " ") {
                clauses[clauses.count - 1] = last + " e " + p
            } else {
                clauses.append(p)
            }
        }
        for raw in clauses {
            let c = " " + raw.trimmingCharacters(in: .whitespaces) + " "
            guard c.trimmingCharacters(in: .whitespaces).count > 1 else { continue }
            if let change = applyClause(c, to: &s) { changes.append(change) }
        }
        return changes
    }

    private static func has(_ c: String, _ words: [String]) -> Bool { words.contains { c.contains($0) } }

    private static func hasIntent(_ c: String) -> Bool {
        has(c, ["più", "piu ", "meno", "alza", "abbass", "aument", "riduc", "togli", "senza", "muta", "rimetti", "solo ",
                "sinistra", "destra", "centr", "riverber", "delay", "eco", "ampi", "larg", "strett", "incisiv", "punch",
                "compress", "satur", "analogic", "gate", "brillant", "cald", "pulit", "intona", "stonat", "troppo",
                "si sente", "si perde", "copre", "nasal", "chiarezza", "spazio", "ricostru", "louder", "quieter", "more", "less"])
    }

    private static func applyClause(_ c: String, to s: inout MixState) -> String? {
        let little = has(c, ["un po", "leggerment", "appena", " poco", "a little", "slightly"])
        let lot = has(c, ["molto", "tanto", "parecchio", "decisamente", " a lot", "much"])
        let k = little ? 0.5 : (lot ? 2.0 : 1.0)
        let roles = targetRoles(c)
        let label = roles.map { names($0) } ?? "tutto il mix"
        func each(_ body: (inout MixTrack) -> Void) {
            for i in s.tracks.indices where roles?.contains(s.tracks[i].role) ?? true { body(&s.tracks[i]) }
        }
        let more = has(c, ["più", "piu ", "alza", "aument", "aggiung", "more", "louder", "metti"])
        let less = has(c, ["meno", "abbass", "togli un po", "riduc", "diminu", "less", "quieter", "troppo"])

        // Direzione e bilanciamento
        if has(c, ["mix chiarezza", "direzione chiarezza", "versione chiarezza"]) { s.direction = .clarity; return "direzione: Chiarezza" }
        if has(c, ["mix punch", "direzione punch", "versione punch"]) { s.direction = .punch; return "direzione: Punch" }
        if has(c, ["mix spazio", "direzione spazio", "versione spazio"]) { s.direction = .space; return "direzione: Spazio" }
        if has(c, ["ricostru", "rebuilt", "rifai i livelli"]) {
            s.balance = .rebuilt; MixResolver.applyBalance(&s); return "bilanciamento: Ricostruito"
        }
        if has(c, ["mio bilanciamento", "miei livelli", "my balance"]) {
            s.balance = .yours; MixResolver.applyBalance(&s); return "bilanciamento: il tuo"
        }

        // Intonazione
        if has(c, ["intona", "autotune", "auto-tune", "stonat", "pitch"]) {
            if has(c, ["disattiva", "togli", "senza", "spegni"]) {
                for i in s.tracks.indices where s.tracks[i].role.group == .vocals { s.tracks[i].pitch.enabled = false }
                return "intonazione disattivata"
            }
            for i in s.tracks.indices where s.tracks[i].role.group == .vocals {
                s.tracks[i].pitch.enabled = true
                if lot { s.tracks[i].pitch.strength = 0.9; s.tracks[i].pitch.smoothness = 0.15 }
                if little { s.tracks[i].pitch.strength = 0.35 }
            }
            return "intonazione automatica sulle voci"
        }

        // Mute / solo
        if has(c, ["togli ", "senza ", "muta", "elimina", "spegni", "mute"]), roles != nil, !has(c, ["riverbero", "delay", "eco", "chorus", "flanger", "phaser", "tremolo", "gate", "fase", "satur"]) {
            each { $0.muted = true }
            return "silenziato: \(label)"
        }
        if has(c, ["rimetti", "riattiva", "unmute"]) {
            each { $0.muted = false; $0.solo = false }
            return "riattivato: \(label)"
        }
        if has(c, [" solo ", "ascolta solo", "isola"]), roles != nil, !has(c, ["assolo"]) {
            for i in s.tracks.indices { s.tracks[i].solo = roles!.contains(s.tracks[i].role) }
            return "solo: \(label)"
        }

        // Modulazioni e strumenti di controllo
        for m in ModulationType.allCases where m != .none && c.contains(m.rawValue) {
            let off = has(c, ["togli", "senza", "disattiva"])
            each { t in t.modulation = off ? .none : m; if !off { t.modMix = min(1, 0.3 * k) } }
            return (off ? "tolto \(m.title): " : "\(m.title): ") + label
        }
        if has(c, ["ascolta in mono", "controllo mono", "prova in mono"]) { s.monoCheck = true; return "ascolto in mono" }
        if has(c, ["torna stereo", "esci dal mono"]) { s.monoCheck = false; return "ascolto in stereo" }
        if has(c, ["fase"]) { each { $0.invertPhase.toggle() }; return "fase invertita: \(label)" }
        if has(c, ["sibilant", " esse ", "de-ess", "deess"]) {
            each { $0.deEss = min(1, $0.deEss + 0.25 * k) }
            return "de-esser più deciso: \(label)"
        }

        // Riverbero e delay
        if has(c, ["riverber", "reverb", "ambiente", "ambienza"]) {
            let sign = less || has(c, ["asciutt", "secc"]) ? -1.0 : 1.0
            each { $0.reverbSend = max(0, min(1, $0.reverbSend + sign * 0.1 * k)) }
            return (sign > 0 ? "più" : "meno") + " riverbero: \(label)"
        }
        if has(c, ["delay", " eco", "echo"]) {
            let sign = less ? -1.0 : 1.0
            each { $0.delaySend = max(0, min(1, $0.delaySend + sign * 0.08 * k)) }
            return (sign > 0 ? "più" : "meno") + " delay (a tempo): \(label)"
        }

        // Pan
        if has(c, ["sinistra", " left", " sx"]) {
            each { $0.pan = max(-1, $0.pan - 0.3 * k - ($0.pan > 0 ? $0.pan : 0)) }
            return "spostato a sinistra: \(label)"
        }
        if has(c, ["destra", " right", " dx"]) {
            each { $0.pan = min(1, $0.pan + 0.3 * k - ($0.pan < 0 ? $0.pan : 0)) }
            return "spostato a destra: \(label)"
        }
        if has(c, ["al centro", "centra"]) {
            each { $0.pan = 0 }
            return "al centro: \(label)"
        }

        // Stereo
        if has(c, ["ampi", "larg", "apert", "wider", "wide"]) {
            each { t in
                guard t.role != .bass && t.role != .kick else { return }
                t.pan = t.pan == 0 && roles != nil ? 0.25 : max(-1, min(1, t.pan * (1 + 0.35 * k)))
            }
            return "stereo più ampio: \(label) (bassi al centro)"
        }
        if has(c, ["strett", "centrat", " mono", "narrow"]) {
            each { $0.pan *= 0.6 }
            return "più centrato: \(label)"
        }

        // Carattere
        if has(c, ["incisiv", "punch", "pesta", "picchi", "grint", "energi", "aggressiv", "punchier"]) {
            each { t in
                t.comp = min(1, t.comp + 0.18 * k)
                t.gainDB = min(24, t.gainDB + 0.5 * k)
            }
            for g in Set((roles ?? Set(MixTrack.Role.allCases)).map(\.group)) {
                s.groups[g, default: GroupSettings()].compStyle = .punch
            }
            return "più incisivo: \(label) (compressione punch +\(Int(18 * k))%)"
        }
        if has(c, ["compress", "controllat", "compatt"]) {
            let sign = less ? -1.0 : 1.0
            each { $0.comp = max(0, min(1, $0.comp + sign * 0.15 * k)) }
            return (sign > 0 ? "più" : "meno") + " compressione: \(label)"
        }
        if has(c, ["satur", "analogic", "sporc", "vintage", "nastro", "tape"]) {
            let sign = less || has(c, ["pulito"]) ? -1.0 : 1.0
            each { $0.saturation = max(0, min(1, $0.saturation + sign * 0.2 * k)) }
            return (sign > 0 ? "più" : "meno") + " carattere analogico: \(label)"
        }
        if has(c, ["gate", "rumore di fondo", "fruscio", "rientri", "bleed"]) {
            let off = has(c, ["disattiva", "togli il gate", "senza gate"])
            each { $0.gate = !off }
            return (off ? "gate disattivato: " : "noise gate: ") + label
        }
        if has(c, ["brillant", "aria", "chiar", "present", "frizzant", "nitid", "brighter"]) {
            let sign = less ? -1.0 : 1.0
            each { t in
                t.presenceDB = max(-12, min(12, t.presenceDB + sign * 1.5 * k))
                t.airDB = max(-12, min(12, t.airDB + sign * 1.5 * k))
            }
            return (sign > 0 ? "più" : "meno") + " brillante: \(label)"
        }
        if has(c, ["cald", "scur", "morbid", "meno aspr", "pastos", "warmer"]) {
            each { t in
                t.presenceDB = max(-12, t.presenceDB - 1 * k)
                t.airDB = max(-12, t.airDB - 1 * k)
                t.lowDB = min(12, t.lowDB + 1 * k)
            }
            return "più caldo: \(label)"
        }
        if has(c, ["pulit", "fango", "rimbomb", "impast", "confus", "muddy", "cleaner"]) {
            each { t in
                guard t.role != .bass && t.role != .kick else { return }
                t.highPassHz = min(300, max(t.highPassHz, 60) + 30 * k)
                t.midDB = max(-12, t.midDB - 1.5 * k)
            }
            return "più pulito (meno fango sui medio-bassi): \(label)"
        }
        if has(c, ["nasal", "scatol", "boxy"]) {
            each { $0.midDB = max(-12, $0.midDB - 2 * k) }
            return "meno nasale: \(label)"
        }

        // Volume
        let upWords = has(c, ["alza", "più alt", "più fort", "aument", "in avanti", "in primo piano", "si sente poco", "non si sente",
                              "si perde", "louder", "più volume", "più presente"])
        let downWords = has(c, ["abbass", "più bass", "più pian", "meno fort", "diminu", "riduc", "indietro", "copre", "troppo fort", "troppo alt", "quieter", "meno"])
        if upWords || (more && !downWords) {
            let db = 1.5 * k
            if roles == nil { s.masterDB = min(12, s.masterDB + db) } else {
                each { t in
                    t.gainDB = min(24, t.gainDB + db)
                    // la voce in primo piano: un filo meno di riverbero per tenere chiare le parole
                    if t.role.group == .vocals { t.reverbSend = max(0, t.reverbSend * 0.85) }
                }
            }
            return String(format: "+%.1f dB: %@", db, label)
        }
        if downWords {
            let db = 1.5 * k
            if roles == nil { s.masterDB = max(-24, s.masterDB - db) } else { each { $0.gainDB = max(-40, $0.gainDB - db) } }
            return String(format: "−%.1f dB: %@", db, label)
        }
        return nil
    }

    private static func names(_ roles: Set<MixTrack.Role>) -> String {
        let groups = Set(roles.map(\.group))
        if roles.count > 1 && groups.count == 1, let g = groups.first { return g.title.lowercased() }
        return roles.map { $0.title.lowercased() }.sorted().joined(separator: ", ")
    }

    /// Strumenti nominati in una frase (nil = tutto il mix).
    static func targetRoles(_ c: String) -> Set<MixTrack.Role>? {
        var r = Set<MixTrack.Role>()
        if has(c, ["cori", "coro", "backing", "armoni"]) { r.insert(.backing) }
        if has(c, ["voce", "voci", "cantant", "vocal", "cantato", "lead"]) {
            r.insert(.vocals)
            if has(c, ["voci", "vocals"]) && !has(c, ["voce principale", "lead"]) { r.insert(.backing) }
        }
        if has(c, ["cassa", "kick"]) { r.insert(.kick) }
        if has(c, ["rullant", "snare"]) { r.insert(.snare) }
        if has(c, ["batteri", "drum", "percussion"]) { r.formUnion([.drums, .kick, .snare]) }
        if has(c, [" basso", " bass ", "bassline", " il basso", " sub"]) && !has(c, ["più basso", "più bassa", "abbassa"]) || c.contains("abbassa il basso") || c.contains("abbassa un po' il basso") {
            r.insert(.bass)
        }
        if has(c, ["chitarr", "guitar"]) { r.insert(.guitar) }
        if has(c, ["piano", "tastier", "organo", "keys", "rhodes"]) && !c.contains("più piano") { r.insert(.keys) }
        if has(c, ["synth", " pad", "sintetizz"]) { r.insert(.synth) }
        if has(c, ["effett", " fx"]) { r.insert(.fx) }
        if has(c, ["strumenti", "instruments", "base"]) && r.isEmpty { r.formUnion([.guitar, .keys, .synth, .other]) }
        return r.isEmpty ? nil : r
    }
}
