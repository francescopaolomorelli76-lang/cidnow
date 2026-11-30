import Foundation

/// Gruppi della console.
enum MixGroup: String, Codable, CaseIterable, Identifiable {
    case vocals, drums, bass, instruments, fx
    var id: String { rawValue }
    var title: String {
        switch self {
        case .vocals: return "Voci"
        case .drums: return "Batteria e percussioni"
        case .bass: return "Basso"
        case .instruments: return "Strumenti"
        case .fx: return "Effetti"
        }
    }
    var colorHex: UInt32 {
        switch self {
        case .vocals: return 0xFFC15E
        case .drums: return 0xFF5D73
        case .bass: return 0xB07CFF
        case .instruments: return 0xFF9B5E
        case .fx: return 0xE45CF0
        }
    }
}

/// Le tre direzioni del mix: cambiano il trattamento, non i tuoi livelli. Si passa dall'una all'altra mentre il brano suona.
enum MixDirection: String, Codable, CaseIterable, Identifiable {
    case clarity, punch, space
    var id: String { rawValue }
    var title: String {
        switch self {
        case .clarity: return "Chiarezza"
        case .punch: return "Punch"
        case .space: return "Spazio"
        }
    }
    var detail: String {
        switch self {
        case .clarity: return "Dettagli nitidi, base solida, spazio equilibrato. Ogni parola arriva."
        case .punch: return "Voce vicina, batteria compatta e incisiva, ambiente più asciutto."
        case .space: return "Dinamica aperta, strumenti più larghi, ambiente più profondo."
        }
    }
    var ideal: String {
        switch self {
        case .clarity: return "Pop, cantautorato, R&B"
        case .punch: return "Rock, hip hop, elettronica"
        case .space: return "Ballad, ambient, acustico, cinematico"
        }
    }
    var colorHex: UInt32 {
        switch self {
        case .clarity: return 0xF6C453
        case .punch: return 0xFF4D5E
        case .space: return 0xB07CFF
        }
    }
}

enum BalanceMode: String, Codable, CaseIterable, Identifiable {
    case yours, rebuilt
    var id: String { rawValue }
    var title: String { self == .yours ? "Il tuo bilanciamento" : "Ricostruito" }
    var detail: String {
        self == .yours
            ? "Tieni i livelli che hai impostato nella tua DAW: il mix si costruisce attorno al tuo bilanciamento."
            : "Ogni traccia riceve il livello di un mix finito, in base al suo ruolo."
    }
}

enum CompStyle: String, Codable, CaseIterable, Identifiable {
    case auto, gentle, punch, tight
    var id: String { rawValue }
    var title: String {
        switch self {
        case .auto: return "Auto"
        case .gentle: return "Morbida"
        case .punch: return "Punch"
        case .tight: return "Serrata"
        }
    }
}

enum ReverbStyle: String, Codable, CaseIterable, Identifiable {
    case auto, room, plate, hall, cathedral
    var id: String { rawValue }
    var title: String {
        switch self {
        case .auto: return "Auto"
        case .room: return "Stanza"
        case .plate: return "Plate"
        case .hall: return "Sala"
        case .cathedral: return "Cattedrale"
        }
    }
}

/// Generi: spostano i livelli di riferimento dei ruoli (Auto = nessuno spostamento).
enum Genre: String, Codable, CaseIterable, Identifiable {
    case auto, pop, rock, hiphop, trap, rnb, edm, house, techno, indie, metal, punk, folk, songwriter, jazz, blues, country, latin, ambient
    var id: String { rawValue }
    var title: String {
        switch self {
        case .auto: return "Auto"
        case .pop: return "Pop"
        case .rock: return "Rock"
        case .hiphop: return "Hip hop"
        case .trap: return "Trap"
        case .rnb: return "R&B"
        case .edm: return "EDM"
        case .house: return "House"
        case .techno: return "Techno"
        case .indie: return "Indie"
        case .metal: return "Metal"
        case .punk: return "Punk"
        case .folk: return "Folk / acustico"
        case .songwriter: return "Cantautorato"
        case .jazz: return "Jazz"
        case .blues: return "Blues"
        case .country: return "Country"
        case .latin: return "Reggaeton / latin"
        case .ambient: return "Ambient / cinematico"
        }
    }

    /// dB da aggiungere al livello di riferimento del ruolo.
    func offset(_ r: MixTrack.Role) -> Double {
        switch (self, r.group) {
        case (.hiphop, .drums), (.trap, .drums), (.latin, .drums): return r == .kick ? 2.5 : 1
        case (.hiphop, .bass), (.trap, .bass), (.latin, .bass): return 2.5
        case (.hiphop, .vocals), (.trap, .vocals), (.rnb, .vocals): return 1
        case (.edm, .drums), (.house, .drums), (.techno, .drums): return r == .kick ? 3 : 1
        case (.edm, .bass), (.house, .bass), (.techno, .bass): return 2
        case (.techno, .vocals): return -2
        case (.edm, .instruments), (.house, .instruments): return r == .synth ? 1.5 : 0
        case (.rock, .instruments), (.metal, .instruments), (.punk, .instruments): return r == .guitar ? 2 : 0
        case (.rock, .drums), (.metal, .drums), (.punk, .drums): return 1
        case (.metal, .vocals): return -1
        case (.folk, .drums), (.songwriter, .drums), (.jazz, .drums), (.country, .drums): return -2.5
        case (.folk, .vocals), (.songwriter, .vocals), (.country, .vocals): return 1.5
        case (.folk, .instruments), (.songwriter, .instruments), (.country, .instruments), (.blues, .instruments): return 1
        case (.jazz, .instruments): return 1.5
        case (.ambient, .instruments): return 2
        case (.ambient, .drums): return -3
        case (.ambient, .vocals): return -1
        default: return 0
        }
    }

    /// Direzione consigliata quando si sceglie il genere.
    var suggested: MixDirection {
        switch self {
        case .rock, .metal, .punk, .hiphop, .trap, .edm, .house, .techno, .latin: return .punch
        case .ambient, .folk, .jazz: return .space
        default: return .clarity
        }
    }
}

/// Regolazioni di gruppo (si sommano a quelle delle tracce).
struct GroupSettings: Codable, Hashable {
    var gainDB = 0.0
    var width = 1.0
    var comp = 0.5
    var reverb = 0.5
    var muted = false
    var solo = false
    var compStyle: CompStyle = .auto
}

struct MixTrack: Codable, Identifiable, Hashable {
    enum Role: String, Codable, CaseIterable, Identifiable {
        case vocals, backing, kick, snare, drums, bass, guitar, keys, synth, fx, other
        var id: String { rawValue }

        var title: String {
            switch self {
            case .vocals: return "Voce principale"
            case .backing: return "Cori"
            case .kick: return "Cassa"
            case .snare: return "Rullante"
            case .drums: return "Batteria"
            case .bass: return "Basso"
            case .guitar: return "Chitarra"
            case .keys: return "Tastiere"
            case .synth: return "Synth"
            case .fx: return "Effetti"
            case .other: return "Altro"
            }
        }

        var symbol: String {
            switch self {
            case .vocals: return "music.mic"
            case .backing: return "person.2"
            case .kick, .snare, .drums: return "burst.fill"
            case .bass: return "guitars"
            case .guitar: return "guitars.fill"
            case .keys: return "pianokeys"
            case .synth: return "waveform.path"
            case .fx: return "sparkles"
            case .other: return "waveform"
            }
        }

        /// Loudness di riferimento della traccia nel mix (prima del bus master).
        var target: Double {
            switch self {
            case .vocals: return -18
            case .backing: return -24
            case .kick, .drums, .bass: return -21
            case .snare: return -23
            case .guitar: return -24
            case .keys, .synth, .other: return -25
            case .fx: return -30
            }
        }

        var highPass: Double {
            switch self {
            case .kick, .bass: return 0
            case .drums: return 30
            case .vocals, .backing: return 100
            case .snare, .guitar, .keys, .synth: return 80
            case .fx, .other: return 60
            }
        }

        var presence: Double {
            switch self {
            case .vocals: return 2
            case .backing: return 0.5
            case .snare: return 1
            default: return 0
            }
        }

        var group: MixGroup {
            switch self {
            case .vocals, .backing: return .vocals
            case .kick, .snare, .drums: return .drums
            case .bass: return .bass
            case .fx: return .fx
            default: return .instruments
            }
        }

        static func guess(_ name: String) -> Role {
            let n = name.lowercased()
            func has(_ words: [String]) -> Bool { words.contains { n.contains($0) } }
            if has(["cori", "coro", "backing", "bvox", "bv", "harmony", "armoni"]) { return .backing }
            if has(["vox", "voce", "vocal", "voc", "lead", "canto"]) { return .vocals }
            if has(["kick", "cassa", "bd"]) { return .kick }
            if has(["snare", "rullante", "sn"]) { return .snare }
            if has(["drum", "batteria", "perc", "hat", "tom", "overhead", "oh", "room", "piatti", "cymbal"]) { return .drums }
            if has(["bass", "basso", "sub", "808"]) { return .bass }
            if has(["gtr", "guitar", "chitarr"]) { return .guitar }
            if has(["piano", "keys", "tastier", "organ", "organo", "rhodes"]) { return .keys }
            if has(["synth", "pad", "lead synth", "arp"]) { return .synth }
            if has(["fx", "riser", "sweep", "effett"]) { return .fx }
            return .other
        }
    }

    var id = UUID()
    var name: String
    var file: String
    var role: Role
    /// Livello calcolato in automatico (dipende dal bilanciamento).
    var autoGainDB = 0.0
    /// La tua regolazione, sommata a quella automatica.
    var gainDB = 0.0
    var pan = 0.0
    var muted = false
    var solo = false
    var highPassHz = 0.0
    var lowPassHz = 20_000.0
    var lowDB = 0.0
    var midDB = 0.0
    var presenceDB = 0.0
    var airDB = 0.0
    var comp = 0.5
    var reverbSend = 0.0
    var delaySend = 0.0
    var saturation = 0.0
    var gate = false
    var width = 1.0
    var invertPhase = false
    var deEss = 0.0
    var modulation: ModulationType = .none
    var modMix = 0.3
    var modRate = 1.0
    /// dB di abbassamento a ogni colpo di cassa (sidechain)
    var duckByKick = 0.0
    var loudness: Double?
    var peakDB: Double?
    var pitch = PitchCorrection()
    var tunedFile: String?
}

/// Tutto lo stato del mix (serve anche per la cronologia: annulla / torna qui).
struct MixState: Codable, Hashable {
    var name = "Mix di stem"
    var tracks: [MixTrack] = []
    var groups: [MixGroup: GroupSettings] = Dictionary(uniqueKeysWithValues: MixGroup.allCases.map { ($0, GroupSettings()) })
    var direction: MixDirection = .clarity
    var balance: BalanceMode = .rebuilt
    var masterDB = 0.0
    var reverbStyle: ReverbStyle = .auto
    var genre: Genre = .auto
    /// Riverbero e delay si abbassano mentre canta la voce principale.
    var duckReturns = true
    /// Ascolto in mono (controllo di compatibilità).
    var monoCheck = false
    var bpm: Double?
    var key: MusicalKey?

    func group(_ g: MixGroup) -> GroupSettings { groups[g] ?? GroupSettings() }
}

/// Parametri effettivi di una traccia, dopo direzione, gruppo, bilanciamento.
struct ResolvedTrack {
    var audible: Bool
    var gainDB: Double
    var pan: Double
    var highPassHz: Double
    var lowPassHz: Double
    var lowDB: Double
    var midDB: Double
    var presenceDB: Double
    var airDB: Double
    var threshold: Double   // dB
    var headroom: Double    // dB (più bassa = più compressione)
    var attack: Double
    var release: Double
    var makeup: Double
    var compBypass: Bool
    var gate: Bool
    var saturation: Double  // 0…1
    var reverbSend: Double  // 0…1
    var delaySend: Double   // 0…1
    var fx: StripFXParams
}

struct ResolvedBus {
    var reverbStyle: ReverbStyle
    var delayTime: Double
    var delayFeedback: Double
    var masterDB: Double
}

enum MixResolver {
    static func resolve(_ t: MixTrack, in s: MixState) -> ResolvedTrack {
        let g = s.group(t.role.group)
        let anySolo = s.tracks.contains { $0.solo } || s.groups.values.contains { $0.solo }
        let soloed = t.solo || g.solo
        let audible = (anySolo ? soloed : true) && !t.muted && !g.muted

        var comp = min(1, max(0, t.comp * (0.5 + g.comp)))
        var reverb = min(1, t.reverbSend * (0.5 + g.reverb) * 2)
        var delay = t.delaySend
        var pan = t.pan
        var presence = t.presenceDB
        var air = t.airDB
        var low = t.lowDB
        var hp = t.highPassHz
        var sat = t.saturation
        var style = g.compStyle
        let drums = t.role.group == .drums
        let vocal = t.role.group == .vocals

        switch s.direction {
        case .clarity:
            hp = hp > 0 ? hp + 15 : hp
            if vocal { presence += 1.5; air += 1 }
            reverb *= 0.8
            delay *= 0.7
        case .punch:
            if drums || t.role == .bass { comp = min(1, comp + 0.25); sat = min(1, sat + 0.2) }
            if t.role == .kick { low += 1.5 }
            if drums && style == .auto { style = .punch }
            if vocal { comp = min(1, comp + 0.15); reverb *= 0.5; delay *= 0.6; presence += 1 }
            else { reverb *= 0.6 }
        case .space:
            comp *= 0.7
            reverb = min(1, reverb * 1.6 + (vocal ? 0.05 : 0.03))
            delay = min(1, delay * 1.4 + (vocal ? 0.04 : 0))
            pan = max(-1, min(1, pan * 1.25))
            air += 1
        }

        var attack = 0.01, release = 0.15
        switch style {
        case .auto: break
        case .gentle: comp *= 0.7; attack = 0.02; release = 0.3
        case .punch: attack = 0.03; release = 0.1
        case .tight: comp = min(1, comp + 0.2); attack = 0.003; release = 0.08
        }

        // Livello di riferimento: picco tipico della traccia dopo il guadagno.
        let peak = (t.peakDB ?? -6) + t.autoGainDB + t.gainDB + g.gainDB
        let threshold = max(-40, min(0, peak - 4 - 18 * comp))
        let headroom = max(1, 14 - 11 * comp)

        return ResolvedTrack(
            audible: audible,
            gainDB: t.autoGainDB + t.gainDB + g.gainDB,
            pan: pan,
            highPassHz: hp,
            lowPassHz: t.lowPassHz,
            lowDB: low,
            midDB: t.midDB,
            presenceDB: presence,
            airDB: air,
            threshold: threshold,
            headroom: headroom,
            attack: attack,
            release: release,
            makeup: 3 * comp,
            compBypass: comp < 0.02,
            gate: t.gate,
            saturation: sat,
            reverbSend: reverb,
            delaySend: delay,
            fx: StripFXParams(
                invertPhase: t.invertPhase,
                width: max(0, min(2, t.width * g.width * (s.direction == .space && t.role.group != .bass ? 1.15 : 1))),
                deEss: t.deEss,
                modulation: t.modulation,
                modMix: t.modMix,
                modRate: t.modRate,
                duckKey: t.duckByKick > 0 ? .kick : .none,
                duckDB: t.duckByKick * (s.direction == .punch ? 1.4 : 1),
                publishKey: .none))
    }

    static func bus(_ s: MixState) -> ResolvedBus {
        var style = s.reverbStyle
        if style == .auto {
            switch s.direction {
            case .clarity: style = .plate
            case .punch: style = .room
            case .space: style = .hall
            }
        }
        let beat = 60 / max(40, min(240, s.bpm ?? 100))
        // Croma puntata (3/4 di battito): il delay classico che segue il tempo.
        var time = beat * 0.75
        while time > 1.5 { time /= 2 }
        return ResolvedBus(reverbStyle: style, delayTime: time,
                           delayFeedback: s.direction == .space ? 40 : 25, masterDB: s.masterDB)
    }

    /// Livelli automatici per ruolo (Ricostruito) o neutri (Il tuo bilanciamento).
    static func applyBalance(_ s: inout MixState) {
        let audible = s.tracks.filter { ($0.loudness ?? -70) > -60 }
        switch s.balance {
        case .rebuilt:
            for i in s.tracks.indices {
                let l = s.tracks[i].loudness ?? -70
                let target = s.tracks[i].role.target + s.genre.offset(s.tracks[i].role)
                s.tracks[i].autoGainDB = l > -60 ? max(-24, min(18, target - l)) : 0
            }
            let energy = audible.reduce(0.0) { $0 + pow(10, ($1.role.target + s.genre.offset($1.role)) / 10) }
            let predicted = energy > 0 ? 10 * log10(energy) : -16
            s.masterDB = max(-12, min(6, -16 - predicted))
        case .yours:
            for i in s.tracks.indices { s.tracks[i].autoGainDB = 0 }
            let energy = audible.reduce(0.0) { $0 + pow(10, ($1.loudness ?? -70) / 10) }
            let predicted = energy > 0 ? 10 * log10(energy) : -16
            s.masterDB = max(-18, min(12, -16 - predicted))
        }
    }

    /// Trattamento iniziale per ruolo (filtri, presenza, compressione, mandate, stereo).
    static func autoTreat(_ s: inout MixState) {
        var guitarSide = -1.0, backingSide = -1.0, keysSide = 1.0
        for i in s.tracks.indices {
            var t = s.tracks[i]
            t.gainDB = 0
            t.highPassHz = t.role.highPass
            t.lowPassHz = t.role == .bass || t.role == .kick ? 12_000 : 20_000
            t.presenceDB = t.role.presence
            t.lowDB = t.role == .kick || t.role == .bass ? 1 : 0
            t.airDB = t.role.group == .vocals ? 1 : 0
            t.muted = false
            t.solo = false
            switch t.role.group {
            case .vocals: t.comp = 0.6; t.reverbSend = 0.25; t.delaySend = t.role == .vocals ? 0.12 : 0.05
            case .drums: t.comp = 0.5; t.reverbSend = t.role == .snare ? 0.15 : 0.05
            case .bass: t.comp = 0.6; t.reverbSend = 0
            case .instruments: t.comp = 0.35; t.reverbSend = 0.15
            case .fx: t.comp = 0.1; t.reverbSend = 0.2
            }
            t.deEss = t.role.group == .vocals ? 0.4 : 0
            t.invertPhase = false
            t.modulation = .none
            switch t.role {
            case .backing: t.width = 1.25
            case .guitar, .keys, .synth, .other: t.width = 1.15
            case .bass, .kick: t.width = 0.6
            default: t.width = 1
            }
            t.duckByKick = 0
            let words = Set(t.name.lowercased().components(separatedBy: CharacterSet.alphanumerics.inverted))
            if !words.isDisjoint(with: ["l", "left", "sx", "sinistra"]) {
                t.pan = -0.6
            } else if !words.isDisjoint(with: ["r", "right", "dx", "destra"]) {
                t.pan = 0.6
            } else {
                switch t.role {
                case .guitar: t.pan = 0.35 * guitarSide; guitarSide *= -1
                case .backing: t.pan = 0.4 * backingSide; backingSide *= -1
                case .keys, .synth: t.pan = 0.25 * keysSide; keysSide *= -1
                default: t.pan = 0
                }
            }
            s.tracks[i] = t
        }
        // Il basso cede il passo a ogni colpo di cassa (se c'è una cassa o una batteria da cui ascoltarla).
        if s.tracks.contains(where: { $0.role == .kick || $0.role == .drums }) {
            for i in s.tracks.indices where s.tracks[i].role == .bass { s.tracks[i].duckByKick = 3 }
        }
        applyBalance(&s)
    }

    /// Quale traccia fa da sorgente per la cassa e per la voce principale.
    static func sidechainSources(_ s: MixState) -> (kick: UUID?, vocal: UUID?) {
        let kick = s.tracks.first { $0.role == .kick }?.id ?? s.tracks.first { $0.role == .drums }?.id
        let vocal = s.tracks.first { $0.role == .vocals }?.id
        return (kick, vocal)
    }
}
