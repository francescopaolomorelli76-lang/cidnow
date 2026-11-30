import Foundation

/// Richieste a parole per il mastering («alza ancora un po' il basso», «alte più morbide»…).
enum MasterInstructions {
    static func apply(_ text: String, to s: inout MasterSettings) -> [String] {
        var parts = [" " + text.lowercased().replacingOccurrences(of: "’", with: "'") + " "]
        for sep in [",", ".", ";", " e poi ", " e "] { parts = parts.flatMap { $0.components(separatedBy: sep) } }
        return parts.compactMap { clause(" " + $0.trimmingCharacters(in: .whitespaces) + " ", &s) }
    }

    private static func has(_ c: String, _ w: [String]) -> Bool { w.contains { c.contains($0) } }

    private static func clause(_ c: String, _ s: inout MasterSettings) -> String? {
        guard c.trimmingCharacters(in: .whitespaces).count > 1 else { return nil }
        let k = has(c, ["un po", "leggerment", "appena", "poco"]) ? 0.5 : (has(c, ["molto", "tanto", "decisamente"]) ? 2.0 : 1.0)
        let down = has(c, ["meno", "abbass", "riduc", "togli", "troppo", "più morbid", "ammorbid", "addolc"])
        let sign = down ? -1.0 : 1.0
        func clamp(_ v: Double, _ r: ClosedRange<Double>) -> Double { min(r.upperBound, max(r.lowerBound, v)) }

        if has(c, ["open", "aperto", "respiro"]) && has(c, ["versione", "stile", "master"]) {
            s = MasterSettings.Version.open.settings; return "versione Open"
        }
        if has(c, ["impact"]) { s = MasterSettings.Version.impact.settings; return "versione Impact" }
        if has(c, ["modern"]) { s = MasterSettings.Version.modern.settings; return "versione Modern" }
        if has(c, ["spotify", "streaming"]) { s.targetLUFS = -14; s.ceilingDB = -1; return "loudness −14 LUFS (streaming)" }
        if has(c, ["club", " dj"]) { s.targetLUFS = -8; s.ceilingDB = -0.75; return "loudness −8 LUFS (club)" }
        if has(c, ["asciutt", "aspr", "pungent", "fastidi", "frizz"]) || (has(c, ["alte", "acuti"]) && has(c, ["morbid", "dolc", "meno"])) {
            s.harshnessDB = clamp(s.harshnessDB + 1.5 * k, 0...6); return String(format: "asprezza −%.1f dB", s.harshnessDB)
        }
        if has(c, ["bass", "sub", "peso"]) && !has(c, ["medio-bass", "medio bass", "fango"]) {
            if has(c, ["mono", "centr"]) { s.monoBass = true; s.bassWidth = 0; return "bassi in mono" }
            s.bassDB = clamp(s.bassDB + sign * 1 * k, -6...6); return String(format: "peso dei bassi %+.1f dB", s.bassDB)
        }
        if has(c, ["fango", "medio-bass", "medio bass", "impast", "rimbomb", "pulit"]) {
            s.lowMidCleanDB = clamp(s.lowMidCleanDB + sign * 1 * k, 0...6); return String(format: "pulizia medio-bassi %.1f dB", s.lowMidCleanDB)
        }
        if has(c, ["voce", "vocal", "parole"]) {
            s.vocalFocusDB = clamp(s.vocalFocusDB + sign * 1 * k, -4...4); return String(format: "focus vocale %+.1f dB", s.vocalFocusDB)
        }
        if has(c, ["cald", "pieno", "corpo"]) {
            s.warmthDB = clamp(s.warmthDB + sign * 1 * k, -4...4); return String(format: "calore %+.1f dB", s.warmthDB)
        }
        if has(c, ["aria", "arios", "luminos", "brillant"]) {
            s.airDB = clamp(s.airDB + sign * 1 * k, -6...6); return String(format: "aria %+.1f dB", s.airDB)
        }
        if has(c, ["chiar", "nitid", "present", "definit"]) {
            s.presenceDB = clamp(s.presenceDB + sign * 1 * k, -6...6); return String(format: "chiarezza %+.1f dB", s.presenceDB)
        }
        if has(c, ["ampi", "larg", "stereo", "apert"]) {
            s.width = clamp(s.width + sign * 0.08 * k, 0...2); return String(format: "ampiezza %.0f%%", s.width * 100)
        }
        if has(c, ["strett", "mono"]) { s.width = clamp(s.width - 0.08 * k, 0...2); return String(format: "ampiezza %.0f%%", s.width * 100) }
        if has(c, ["punch", "incisiv", "energi", "grint"]) { s.punch = down ? .open : .punchy; return "dinamica: \(s.punch.title)" }
        if has(c, ["denso", "compatt", "compress"]) {
            s.compression = clamp(s.compression + sign * 0.1 * k, 0...1)
            return String(format: "intensità del mastering %.0f%%", s.compression * 100)
        }
        if has(c, ["dinamic", "respir", "natural"]) {
            s.compression = clamp(s.compression - 0.1 * k, 0...1); s.punch = .open
            return "più dinamica"
        }
        if has(c, ["fort", "loud", "volume", "alza", "spingi"]) || (has(c, ["piano", "basso volume"]) && down) {
            s.targetLUFS = clamp(s.targetLUFS + sign * 1 * k, -20...(-6)); return String(format: "loudness %.1f LUFS", s.targetLUFS)
        }
        if has(c, ["piano", "silenzios", "delicat"]) {
            s.targetLUFS = clamp(s.targetLUFS - 1 * k, -20...(-6)); return String(format: "loudness %.1f LUFS", s.targetLUFS)
        }
        return nil
    }
}
