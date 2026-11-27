import SwiftData
import SwiftUI
import VoiceCore

struct SongsView: View {
    @Query private var profiles: [UserProfile]
    private var results: [VoiceResult] { (profiles.first(where: \.isActive) ?? profiles.first)?.results ?? [] }
    @State private var genre: String? = nil
    @State private var selected: SongFit?

    private var profile: VoiceProfile { results.first?.profile ?? .placeholder }

    var body: some View {
        let catalog = SongStore.catalog
        let fits = SongMatcher.ranked(catalog.songs, for: profile, genre: genre)
        let shown = genre == nil ? Array(fits.prefix(30)) : fits

        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    header
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            chip(nil, "⭐️", "Best fit")
                            ForEach(catalog.genres) { g in chip(g.id, g.emoji, g.name) }
                        }
                        .padding(.horizontal, Metrics.gutter)
                    }
                    .padding(.horizontal, -Metrics.gutter)

                    if results.isEmpty {
                        Text("Take the voice test for picks matched to your range. Showing picks for a middle range.")
                            .font(.vf(14, .semibold)).foregroundStyle(Color.vfOrange)
                    }

                    if shown.isEmpty {
                        Text("No songs in this genre yet.").font(.vf(16, .bold)).foregroundStyle(Color.vfTextDim)
                            .frame(maxWidth: .infinity).padding(.vertical, 40)
                    }
                    ForEach(shown) { fit in
                        Button { selected = fit } label: { SongRow(fit: fit, profile: profile) }
                            .buttonStyle(.plain)
                    }

                    Text("Metadata only: no lyrics or audio. Ranges marked ≈ are approximate and still being checked.")
                        .font(.vf(12, .semibold)).foregroundStyle(Color.vfTextFaint).padding(.top, 8)
                }
                .padding(.horizontal, Metrics.gutter)
                .padding(.bottom, 24)
            }
            .screenBackground()
            .sheet(item: $selected) { fit in
                SongDetailView(fit: fit, profile: profile)
                    .presentationDetents([.large])
                    .presentationBackground(Color.vfBackground)
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Songs for you").font(.vf(32, .heavy)).foregroundStyle(.white)
            Text(notes: "Your comfortable zone: \(Pitch.rangeName(profile.tessituraLow, profile.tessituraHigh))", size: 15, weight: .bold).foregroundStyle(Color.vfBlueLight)
        }
        .padding(.top, 8)
    }

    private func chip(_ id: String?, _ emoji: String, _ name: String) -> some View {
        let on = genre == id
        return Button {
            Haptics.tick()
            withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) { genre = id }
        } label: {
            Text("\(emoji) \(name)")
                .font(.vf(15, .heavy))
                .foregroundStyle(on ? .white : Color.vfTextDim)
                .padding(.horizontal, 14).padding(.vertical, 10)
                .background(
                    ZStack {
                        Capsule().fill(on ? Color.vfBlueDark : Color.vfStroke).offset(y: 3)
                        Capsule().fill(on ? Color.vfBlue : Color.vfCard)
                    }
                )
                .padding(.bottom, 3)
        }
        .buttonStyle(.plain)
    }
}

struct SongRow: View {
    let fit: SongFit
    let profile: VoiceProfile

    var body: some View {
        let s = fit.song
        HStack(spacing: 14) {
            ScoreRing(score: fit.score)
            VStack(alignment: .leading, spacing: 5) {
                Text(s.title).font(.vf(17, .heavy)).foregroundStyle(.white).lineLimit(1)
                Text(s.artist).font(.vf(14, .semibold)).foregroundStyle(Color.vfTextDim).lineLimit(1)
                HStack(spacing: 6) {
                    Text(notes: (s.verified ? "" : "≈ ") + s.rangeName, size: 12).foregroundStyle(Color.vfBlueLight)
                    if fit.transpose != 0 {
                        Pill(text: "\(fit.transpose > 0 ? "+" : "−")\(abs(fit.transpose)) st", icon: "arrow.up.arrow.down", color: .vfGold)
                    }
                    DifficultyDots(level: s.difficulty)
                }
            }
            Spacer(minLength: 0)
            MiniRangeBar(song: s.lowMidi + fit.transpose...s.highMidi + fit.transpose, profile: profile)
                .frame(width: 18, height: 56)
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: Metrics.corner, style: .continuous).fill(Color.vfCard)
            .overlay(RoundedRectangle(cornerRadius: Metrics.corner, style: .continuous).strokeBorder(Color.vfStroke, lineWidth: 1.5)))
    }
}

struct ScoreRing: View {
    let score: Int
    var size: CGFloat = 50
    var body: some View {
        ZStack {
            Circle().stroke(Color.vfCardRaised, lineWidth: 5)
            Circle().trim(from: 0, to: Double(score) / 100)
                .stroke(score >= 80 ? Color.vfBlue : (score >= 55 ? Color.vfGold : Color.vfOrange),
                        style: StrokeStyle(lineWidth: 5, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Text("\(score)").font(.vf(size * 0.34, .heavy)).foregroundStyle(.white)
        }
        .frame(width: size, height: size)
    }
}

struct DifficultyDots: View {
    let level: Int
    var body: some View {
        HStack(spacing: 3) {
            ForEach(1...3, id: \.self) { i in
                Circle().fill(i <= level ? Color.vfTextDim : Color.vfStroke).frame(width: 6, height: 6)
            }
        }
        .accessibilityLabel(["", "Easy", "Medium", "Hard"][min(max(level, 0), 3)])
    }
}

/// Vertical bar: user's range (dim), comfortable zone (blue) and the song (gold).
struct MiniRangeBar: View {
    let song: ClosedRange<Int>
    let profile: VoiceProfile

    var body: some View {
        GeometryReader { geo in
            let lo = Double(min(profile.lowest, song.lowerBound) - 1)
            let hi = Double(max(profile.highest, song.upperBound) + 1)
            let h = geo.size.height
            let y: (Int) -> CGFloat = { m in h * CGFloat(1 - (Double(m) - lo) / (hi - lo)) }
            ZStack(alignment: .top) {
                Capsule().fill(Color.vfCardRaised).frame(width: 8)
                Capsule().fill(Color.vfBlue.opacity(0.42)).frame(width: 8, height: y(profile.lowest) - y(profile.highest))
                    .offset(y: y(profile.highest))
                Capsule().fill(Color.vfBlue).frame(width: 8, height: y(profile.tessituraLow) - y(profile.tessituraHigh))
                    .offset(y: y(profile.tessituraHigh))
                Capsule().fill(Color.vfGold).frame(width: 4, height: max(4, y(song.lowerBound) - y(song.upperBound)))
                    .offset(y: y(song.upperBound))
            }
            .frame(maxWidth: .infinity)
        }
    }
}
