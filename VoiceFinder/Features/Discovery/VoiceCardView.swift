import SwiftUI
import VoiceCore

/// The big "your voice" result card.
struct VoiceCardView: View {
    let result: VoiceResult
    var celebrate = false
    @State private var appeared = false

    var body: some View {
        let p = result.profile
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                Text("Your voice").font(.vf(14, .heavy)).textCase(.uppercase).tracking(1.4).foregroundStyle(Color.vfBlueLight)
                Spacer()
                Pill(text: "Estimate", icon: "info.circle.fill", color: .vfTextDim)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(result.voiceType.displayName)
                    .font(.vf(46, .heavy)).foregroundStyle(.white)
                    .minimumScaleFactor(0.6).lineLimit(1)
                Text(result.isLikely
                     ? "Most likely \(result.voiceType.displayName.lowercased())."
                     : "Somewhere between \(result.voiceType.displayName.lowercased()) and \(result.runnerUp.displayName.lowercased()).")
                    .font(.vf(15, .semibold)).foregroundStyle(Color.vfTextDim)
            }

            PianoStrip(range: p.lowest...p.highest, highlight: p.tessituraLow...p.tessituraHigh)
                .opacity(appeared ? 1 : 0)
                .scaleEffect(x: appeared ? 1 : 0.6, y: 1, anchor: .center)

            HStack(spacing: 16) {
                legend(color: .vfBlue, text: "Comfortable")
                legend(color: Color.vfBlue.opacity(0.42), text: "Full range")
            }

            HStack(spacing: 10) {
                stat("Range", Pitch.rangeName(p.lowest, p.highest), "\(p.span) semitones")
                stat("Comfortable", Pitch.rangeName(p.tessituraLow, p.tessituraHigh), "your sweet spot", highlight: true)
            }
            HStack(spacing: 10) {
                stat("Lowest", Pitch.name(p.lowest), "\(Int(Pitch.hz(fromMidi: Double(p.lowest)).rounded())) Hz")
                stat("Highest", Pitch.name(p.highest), "\(Int(Pitch.hz(fromMidi: Double(p.highest)).rounded())) Hz")
                stat("Speaking", p.speakingHz.map { "\(Int($0.rounded())) Hz" } ?? "–",
                     p.speakingMidi.map { Pitch.name(Int($0.rounded())) } ?? "")
            }

            Text(result.voiceType.blurb + " Voice types are a rough guide: your range will grow with practice.")
                .font(.vf(14, .medium)).foregroundStyle(Color.vfTextDim)
        }
        .padding(20)
        .background(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(LinearGradient(colors: [Color.vfBlueDeep, Color.vfCard], startPoint: .topLeading, endPoint: .bottomTrailing))
                .overlay(RoundedRectangle(cornerRadius: 28, style: .continuous).strokeBorder(Color.vfBlue.opacity(0.45), lineWidth: 2))
        )
        .scaleEffect(celebrate && !appeared ? 0.9 : 1)
        .onAppear {
            withAnimation(.spring(response: 0.6, dampingFraction: 0.65).delay(celebrate ? 0.15 : 0)) { appeared = true }
        }
    }

    private func legend(color: Color, text: String) -> some View {
        HStack(spacing: 6) {
            RoundedRectangle(cornerRadius: 3).fill(color).frame(width: 14, height: 14)
            Text(text).font(.vf(12, .bold)).foregroundStyle(Color.vfTextDim)
        }
    }

    private func stat(_ title: String, _ value: String, _ sub: String, highlight: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title).font(.vf(11, .heavy)).textCase(.uppercase).tracking(0.8).foregroundStyle(Color.vfTextDim)
            Text(notes: value, size: 22).foregroundStyle(highlight ? Color.vfBlueLight : .white)
                .minimumScaleFactor(0.7).lineLimit(1)
            Text(sub).font(.vf(12, .semibold)).foregroundStyle(Color.vfTextFaint).lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.black.opacity(0.35)))
    }
}
