import Foundation
import VoiceCore

/// Loads the curated song dataset bundled as `songs.json`.
enum SongStore {
    static let catalog: SongCatalog = {
        guard let url = Bundle.main.url(forResource: "songs", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let c = try? SongCatalog.decode(data) else {
            assertionFailure("songs.json missing or invalid")
            return SongCatalog(genres: [], songs: [])
        }
        return c
    }()

    static func genre(_ id: String) -> Genre? { catalog.genres.first { $0.id == id } }
}
