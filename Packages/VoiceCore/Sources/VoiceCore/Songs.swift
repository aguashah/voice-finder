import Foundation

public struct Genre: Codable, Identifiable, Hashable, Sendable {
    public let id: String
    public let name: String
    public let emoji: String
    /// Set for sections inside a bigger genre (e.g. Bachata inside Latin).
    public var parent: String? = nil
}

/// Metadata only. No lyrics, no audio.
public struct Song: Codable, Identifiable, Hashable, Sendable {
    public let id: String
    public let title: String
    public let artist: String
    public let genre: String
    /// Key of the original recording, e.g. "A♭ major".
    public let key: String
    /// Lowest / highest note of the lead vocal melody in the original recording, e.g. "A2".
    public let low: String
    public let high: String
    /// 1 = easy, 2 = medium, 3 = hard.
    public let difficulty: Int
    /// false = range not yet checked against a score; shown as approximate.
    public let verified: Bool
    public let source: String?

    public var lowMidi: Int { Pitch.midi(named: low) ?? 0 }
    public var highMidi: Int { Pitch.midi(named: high) ?? 0 }
    public var rangeName: String { Pitch.rangeName(lowMidi, highMidi) }

    public var appleMusicURL: URL? { Self.search("https://music.apple.com/search?term=", title + " " + artist) }
    public var spotifyURL: URL? { Self.search("https://open.spotify.com/search/", title + " " + artist) }

    static func search(_ base: String, _ q: String) -> URL? {
        let allowed = CharacterSet.alphanumerics
        return URL(string: base + (q.addingPercentEncoding(withAllowedCharacters: allowed) ?? ""))
    }
}

public struct SongCatalog: Codable, Sendable {
    public let genres: [Genre]
    public let songs: [Song]

    public init(genres: [Genre], songs: [Song]) { self.genres = genres; self.songs = songs }

    public static func decode(_ data: Data) throws -> SongCatalog {
        try JSONDecoder().decode(SongCatalog.self, from: data)
    }

    /// Problems in the dataset (bad note names, inverted ranges, unknown genres, duplicate ids).
    public func validate() -> [String] {
        var issues: [String] = []
        let genreIDs = Set(genres.map(\.id))
        var seen = Set<String>()
        for s in songs {
            if !seen.insert(s.id).inserted { issues.append("\(s.id): duplicate id") }
            if Pitch.midi(named: s.low) == nil || Pitch.midi(named: s.high) == nil { issues.append("\(s.id): bad note name") }
            else if s.lowMidi >= s.highMidi { issues.append("\(s.id): low >= high") }
            if !genreIDs.contains(s.genre) { issues.append("\(s.id): unknown genre \(s.genre)") }
            if !(1...3).contains(s.difficulty) { issues.append("\(s.id): difficulty out of 1...3") }
        }
        return issues
    }
}

public struct SongFit: Identifiable, Hashable, Sendable {
    public var id: String { song.id }
    public let song: Song
    /// Total semitones to shift the song (negative = lower), octave included. 0 = sing as recorded.
    public let transpose: Int
    /// −1 / +1 when the song is best sung an octave down / up (e.g. a man singing a woman's song).
    public var octave: Int { transpose == 0 ? 0 : Int((Double(transpose) / 12).rounded()) }
    /// The key change on top of any octave: what you'd set on a karaoke key control.
    public var keyShift: Int { transpose - 12 * octave }
    public let score: Int
    public let reason: String
    public let semitonesOutsideTessitura: Int
    public let semitonesOutsideRange: Int
}

public enum SongMatcher {
    public static let maxTranspose = 5
    /// Singing a song an octave away (a man singing a woman's song, or the other way round) is normal,
    /// so it's allowed for a small fixed cost: such a fit tops out at 95.
    public static let octaveCost = 1.0
    /// A song's lowest/highest notes are brief peaks, so they may go this far past the comfortable zone for free.
    public static let peakAllowance = 2

    public static func fit(_ song: Song, to p: VoiceProfile, allowTranspose: Bool = true) -> SongFit {
        // Free zone: comfortable zone plus a little room for peaks, never past the real range.
        let zoneLo = max(p.lowest, p.tessituraLow - peakAllowance)
        let zoneHi = min(p.highest, p.tessituraHigh + peakAllowance)
        func evaluate(_ t: Int) -> (cost: Double, tess: Int, range: Int) {
            let lo = song.lowMidi + t, hi = song.highMidi + t
            let tess = max(0, p.tessituraLow - lo) + max(0, hi - p.tessituraHigh)
            let zone = max(0, zoneLo - lo) + max(0, hi - zoneHi)
            let range = max(0, p.lowest - lo) + max(0, hi - p.highest)
            let oct = Int((Double(t) / 12).rounded())
            let shift = Double(abs(t - 12 * oct)) * 0.2 + (oct == 0 ? 0 : octaveCost)
            return (Double(zone) + Double(range) * 3 + shift, tess, range)
        }
        let candidates = allowTranspose
            ? [-12, 0, 12].flatMap { o in (-maxTranspose...maxTranspose).map { o + $0 } }
            : [0]
        let best = candidates.min { a, b in
            let ea = evaluate(a).cost, eb = evaluate(b).cost
            return ea == eb ? abs(a) < abs(b) : ea < eb
        } ?? 0
        let e = evaluate(best)
        let score = max(0, min(100, Int((100 - e.cost * 5).rounded())))

        let lo = song.lowMidi + best, hi = song.highMidi + best
        var reason: String
        if e.tess == 0 {
            reason = "The whole melody (\(Pitch.rangeName(lo, hi))) sits in your comfortable zone."
        } else if e.range == 0 && e.tess <= peakAllowance * 2 {
            reason = "Sits in your comfortable zone; only the highest/lowest moments reach a little past it."
        } else if e.range == 0 {
            let above = max(0, hi - p.tessituraHigh), below = max(0, p.tessituraLow - lo)
            var parts: [String] = []
            if above > 0 { parts.append("\(above) semitone\(above == 1 ? "" : "s") above") }
            if below > 0 { parts.append("\(below) below") }
            reason = "Inside your range; peaks go \(parts.joined(separator: " and ")) your comfort zone."
        } else {
            reason = "Goes \(e.range) semitone\(e.range == 1 ? "" : "s") past your current range. A stretch goal."
        }
        let oct = Int((Double(best) / 12).rounded()), key = best - 12 * oct
        var moves: [String] = []
        if oct != 0 { moves.append("an octave \(oct < 0 ? "down" : "up")") }
        if key != 0 { moves.append("\(abs(key)) semitone\(abs(key) == 1 ? "" : "s") \(key < 0 ? "down" : "up")") }
        if !moves.isEmpty { reason = "Sing it " + moves.joined(separator: ", then ") + ". " + reason }
        return SongFit(song: song, transpose: best, score: score, reason: reason,
                       semitonesOutsideTessitura: e.tess, semitonesOutsideRange: e.range)
    }

    /// Best fits overall. Songs that work as recorded rank above transposed ones at equal score.
    public static func ranked(_ songs: [Song], for p: VoiceProfile, genre: String? = nil) -> [SongFit] {
        ranked(songs, for: p, genres: genre.map { [$0] })
    }

    /// `genres`: nil = all songs; otherwise songs in any of these genre ids.
    public static func ranked(_ songs: [Song], for p: VoiceProfile, genres: Set<String>?) -> [SongFit] {
        songs.filter { genres == nil || genres!.contains($0.genre) }
            .map { fit($0, to: p) }
            .sorted { a, b in
                if a.score != b.score { return a.score > b.score }
                if abs(a.octave) != abs(b.octave) { return abs(a.octave) < abs(b.octave) }
                if abs(a.transpose) != abs(b.transpose) { return abs(a.transpose) < abs(b.transpose) }
                return a.song.title < b.song.title
            }
    }
}
