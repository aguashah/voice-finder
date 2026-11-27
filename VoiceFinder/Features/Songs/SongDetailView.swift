import SwiftUI
import VoiceCore

struct SongDetailView: View {
    let fit: SongFit
    let profile: VoiceProfile
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL

    var body: some View {
        let s = fit.song
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                HStack {
                    Pill(text: SongStore.genre(s.genre).map { "\($0.emoji) \($0.name)" } ?? s.genre, color: .vfBlueLight)
                    Spacer()
                    Button { dismiss() } label: {
                        Image(systemName: "xmark").font(.vf(18, .heavy)).foregroundStyle(Color.vfTextDim)
                            .frame(width: 36, height: 36).background(Circle().fill(Color.vfCard))
                    }
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text(s.title).font(.vf(32, .heavy)).foregroundStyle(.white)
                    Text(s.artist).font(.vf(18, .bold)).foregroundStyle(Color.vfTextDim)
                }

                Card {
                    HStack(spacing: 16) {
                        ScoreRing(score: fit.score, size: 64)
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Why it fits").font(.vf(13, .heavy)).textCase(.uppercase).tracking(1).foregroundStyle(Color.vfTextDim)
                            Text(fit.reason).font(.vf(16, .bold)).foregroundStyle(.white)
                        }
                    }
                }

                if fit.transpose != 0 {
                    Card(fill: Color.vfGold.opacity(0.12)) {
                        Label {
                            Text(shiftAdvice)
                                .font(.vf(15, .bold)).foregroundStyle(.white)
                        } icon: {
                            Image(systemName: "arrow.up.arrow.down.circle.fill").foregroundStyle(Color.vfGold).font(.vf(22, .heavy))
                        }
                    }
                }

                VStack(alignment: .leading, spacing: 10) {
                    SectionTitle(text: "Melody vs your voice")
                    PianoStrip(range: profile.lowest...profile.highest,
                               highlight: profile.tessituraLow...profile.tessituraHigh,
                               overlay: (s.lowMidi + fit.transpose)...(s.highMidi + fit.transpose))
                    HStack(spacing: 14) {
                        legend(.vfBlue, "Comfortable")
                        legend(.vfOrange, "Song")
                        legend(.vfGold, "Overlap")
                    }
                }

                HStack(spacing: 10) {
                    fact("Original key", s.key)
                    fact("Melody", (s.verified ? "" : "≈ ") + s.rangeName)
                    fact("Level", ["", "Easy", "Medium", "Hard"][min(max(s.difficulty, 0), 3)])
                }

                if !s.verified {
                    Label("Range is approximate and not yet checked against a score.", systemImage: "exclamationmark.circle")
                        .font(.vf(13, .semibold)).foregroundStyle(Color.vfOrange)
                }

                VStack(spacing: 10) {
                    if let url = s.appleMusicURL {
                        Button { openURL(url) } label: { Label("Open in Apple Music", systemImage: "music.note") }
                            .buttonStyle(.chunky)
                    }
                    if let url = s.spotifyURL {
                        Button { openURL(url) } label: { Label("Open in Spotify", systemImage: "arrow.up.right.square") }
                            .buttonStyle(.chunky(.secondary))
                    }
                }
                .padding(.top, 6)
            }
            .padding(Metrics.gutter)
        }
        .screenBackground()
    }

    private func legend(_ c: Color, _ t: String) -> some View {
        HStack(spacing: 6) {
            RoundedRectangle(cornerRadius: 3).fill(c).frame(width: 14, height: 14)
            Text(t).font(.vf(12, .bold)).foregroundStyle(Color.vfTextDim)
        }
    }

    private func fact(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.vf(11, .heavy)).textCase(.uppercase).tracking(0.8).foregroundStyle(Color.vfTextDim)
            Text(notes: value, size: 16).foregroundStyle(.white).minimumScaleFactor(0.7).lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.vfCard))
    }

    private var shiftAdvice: String {
        let k = fit.keyShift
        let key = "\(abs(k)) semitone\(abs(k) == 1 ? "" : "s") \(k < 0 ? "lower" : "higher")"
        switch (fit.octave, k) {
        case (0, _): return "Try it \(key). Most karaoke apps and backing tracks have a key (♭/♯) control."
        case (let o, 0): return "Sing it an octave \(o < 0 ? "lower" : "higher") than the recording, in the same key. Totally normal for a song sung by the other voice range."
        case (let o, _): return "Sing it an octave \(o < 0 ? "lower" : "higher") than the recording, with the key set \(key)."
        }
    }
}