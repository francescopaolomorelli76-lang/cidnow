import Foundation

/// Uno stem (traccia separata) del brano.
enum StemKind: String, Codable, CaseIterable, Identifiable, Hashable {
    case vocals, drums, bass, guitar, piano, other, instrumental, click

    var id: String { rawValue }

    var title: String {
        switch self {
        case .vocals: return "Voce"
        case .drums: return "Batteria"
        case .bass: return "Basso"
        case .guitar: return "Chitarra"
        case .piano: return "Piano"
        case .other: return "Altro"
        case .instrumental: return "Strumentale"
        case .click: return "Clic"
        }
    }

    var symbol: String {
        switch self {
        case .vocals: return "music.mic"
        case .drums: return "burst.fill"
        case .bass: return "guitars"
        case .guitar: return "guitars.fill"
        case .piano: return "pianokeys"
        case .other: return "waveform"
        case .instrumental: return "music.note.list"
        case .click: return "metronome"
        }
    }

    /// Stem da cui ha senso estrarre note MIDI.
    var supportsMIDI: Bool { self == .vocals || self == .bass || self == .drums }
}

/// Regolazioni del mixer per uno stem.
struct StemMix: Codable, Hashable {
    var volume: Float = 1
    var pan: Float = 0
    var muted = false
    var solo = false
}

/// Tonalità stimata del brano.
struct MusicalKey: Codable, Hashable {
    /// 0 = Do, 1 = Do#, ... 11 = Si
    var tonic: Int
    var minor: Bool
    var confidence: Double

    static let names = ["Do", "Do♯", "Re", "Mi♭", "Mi", "Fa", "Fa♯", "Sol", "La♭", "La", "Si♭", "Si"]
    static let letters = ["C", "C♯", "D", "E♭", "E", "F", "F♯", "G", "A♭", "A", "B♭", "B"]

    var name: String { MusicalKey.name(tonic: tonic, minor: minor) }
    var shortName: String { MusicalKey.letters[((tonic % 12) + 12) % 12] + (minor ? "m" : "") }

    static func name(tonic: Int, minor: Bool) -> String {
        names[((tonic % 12) + 12) % 12] + (minor ? " minore" : " maggiore")
    }

    /// Codice della ruota Camelot (es. 8B = Do maggiore, 8A = La minore).
    var camelot: String { MusicalKey.camelot(tonic: tonic, minor: minor) }

    static func camelot(tonic: Int, minor: Bool) -> String {
        let t = ((tonic % 12) + 12) % 12
        let majorTonic = minor ? (t + 3) % 12 : t
        let number = ((majorTonic * 7) % 12 + 7) % 12 + 1
        return "\(number)\(minor ? "A" : "B")"
    }

    func transposed(by semitones: Int) -> MusicalKey {
        MusicalKey(tonic: ((tonic + semitones) % 12 + 12) % 12, minor: minor, confidence: confidence)
    }
}

/// Opzioni scelte prima della separazione.
struct SeparationSettings: Codable, Hashable {
    enum Mode: String, Codable, CaseIterable, Identifiable {
        case four, two
        var id: String { rawValue }
        var title: String { self == .four ? "4 stem" : "2 stem" }
        var detail: String {
            self == .four ? "Voce, batteria, basso, altro" : "Voce e base strumentale"
        }
    }

    enum Engine: String, Codable, CaseIterable, Identifiable {
        case dsp, neural
        var id: String { rawValue }
        var title: String { self == .dsp ? "Spettrale (veloce, qualità base)" : "Neurale HTDemucs (qualità studio)" }
    }

    var mode: Mode = .four
    var engine: Engine = .dsp
    /// 0…1: quanto aggressivamente la voce viene estratta dal centro dell'immagine stereo.
    var vocalFocus: Double = 0.5
}

struct Project: Codable, Identifiable, Hashable {
    enum Status: String, Codable { case processing, ready, failed }

    var id: UUID
    var title: String
    var artist: String?
    var createdAt: Date
    var duration: Double
    var sampleRate: Double
    var frameCount: Int64
    var stems: [StemKind]
    var settings: SeparationSettings
    var engineUsed: SeparationSettings.Engine
    var bpm: Double?
    var beatOffset: Double?
    var key: MusicalKey?
    var isMono: Bool
    var mix: [StemKind: StemMix]
    var status: Status
    var errorMessage: String?
    var hasClick: Bool
    var chords: [ChordSegment]?

    init(id: UUID = UUID(), title: String, artist: String?, settings: SeparationSettings) {
        self.id = id
        self.title = title
        self.artist = artist
        self.createdAt = Date()
        self.duration = 0
        self.sampleRate = 44_100
        self.frameCount = 0
        self.stems = []
        self.settings = settings
        self.engineUsed = settings.engine
        self.isMono = false
        self.mix = [:]
        self.status = .processing
        self.hasClick = false
    }
}

extension Double {
    /// 3:07, 1:02:03
    var timeString: String {
        guard isFinite, self >= 0 else { return "0:00" }
        let total = Int(self.rounded(.down))
        let h = total / 3600, m = (total % 3600) / 60, s = total % 60
        return h > 0 ? String(format: "%d:%02d:%02d", h, m, s) : String(format: "%d:%02d", m, s)
    }
}
