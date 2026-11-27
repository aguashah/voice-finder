import SwiftUI
import VoiceCore

struct CelebrationView: View {
    let outcome: LessonOutcome
    let onContinue: () -> Void
    let onRetry: () -> Void
    var suggestBreak = false

    @State private var shownScore = 0
    @State private var pop = false
    @State private var promotionDismissed = false

    var body: some View {
        ZStack {
            VStack(spacing: 26) {
                Spacer()
                HeroIcon(symbol: outcome.passed ? (outcome.lesson.isCheckpoint ? "trophy.fill" : "star.fill") : "arrow.clockwise",
                         color: outcome.passed ? .vfGold : .vfBlue, size: 110)
                    .scaleEffect(pop ? 1 : 0.4)

                VStack(spacing: 8) {
                    Text(outcome.passed ? "Lesson complete!" : "Almost there")
                        .font(.vf(34, .heavy)).foregroundStyle(.white)
                    Text(outcome.passed
                         ? (outcome.isNewBest ? "New personal best." : "Your voice is getting stronger.")
                         : "Score \(outcome.lesson.passThreshold)+ to unlock the next lesson.")
                        .font(.vf(17, .semibold)).foregroundStyle(Color.vfTextDim)
                }

                HStack(spacing: 12) {
                    tile("Score", "\(shownScore)", .vfBlue, "target")
                    tile("XP", "+\(outcome.xpGained)", .vfGold, "star.fill")
                    tile("Streak", "\(outcome.streakAfter)", .vfOrange, "flame.fill")
                }
                .padding(.horizontal, Metrics.gutter)

                if outcome.streakAfter > outcome.streakBefore && outcome.streakAfter > 1 {
                    Text("🔥 \(outcome.streakAfter)-day streak!").font(.vf(18, .heavy)).foregroundStyle(Color.vfOrange)
                }
                if suggestBreak { breakCard.padding(.horizontal, Metrics.gutter) }
                Spacer()
                VStack(spacing: 10) {
                    if !outcome.passed {
                        Button("Try again", action: onRetry).buttonStyle(.chunky)
                    }
                    Button("Continue", action: onContinue).buttonStyle(.chunky(outcome.passed ? .primary : .secondary))
                }
                .padding(.horizontal, Metrics.gutter).padding(.bottom, 12)
            }
            if outcome.passed { ConfettiView() }
            if outcome.promoted && !promotionDismissed {
                PromotionView(from: outcome.rankBefore, to: outcome.rankAfter) {
                    withAnimation(.easeOut(duration: 0.3)) { promotionDismissed = true }
                    SoundFX.play(outcome.passed ? .complete : .tryagain)
                }
                .transition(.opacity)
                .zIndex(2)
            }
        }
        .onAppear {
            // A promotion screen brings its own fanfare.
            if !outcome.promoted {
                SoundFX.play(outcome.passed ? .complete : .tryagain)
                if outcome.streakAfter > outcome.streakBefore && outcome.streakAfter > 1 { SoundFX.play(.streak, after: 1.1) }
            }
            withAnimation(.spring(response: 0.5, dampingFraction: 0.55)) { pop = true }
            withAnimation(.easeOut(duration: 0.9).delay(0.2)) { shownScore = outcome.average }
        }
    }

    /// A friendly nudge after several lessons in a row. Just advice: every button still works.
    private var breakCard: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "cup.and.saucer.fill").font(.vf(22, .heavy)).foregroundStyle(Color.vfBlueLight)
            VStack(alignment: .leading, spacing: 4) {
                Text("Nice session! Time for a sip of water?").font(.vf(16, .heavy)).foregroundStyle(.white)
                Text("Voices tire quietly. A 5-minute break now keeps the next lessons sounding good. Keep going if you feel fresh.")
                    .font(.vf(13, .semibold)).foregroundStyle(Color.vfTextDim)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color.vfBlueDeep))
    }

    private func tile(_ title: String, _ value: String, _ color: Color, _ icon: String) -> some View {
        VStack(spacing: 6) {
            Text(title).font(.vf(12, .heavy)).textCase(.uppercase).tracking(1).foregroundStyle(.black.opacity(0.7))
            HStack(spacing: 4) {
                Image(systemName: icon).font(.vf(18, .heavy))
                Text(value).font(.vf(24, .heavy)).contentTransition(.numericText())
            }
            .foregroundStyle(color)
            .frame(maxWidth: .infinity).padding(.vertical, 14)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.vfBackground))
            .padding(.horizontal, 3).padding(.bottom, 3)
        }
        .padding(.top, 6)
        .background(RoundedRectangle(cornerRadius: 15, style: .continuous).fill(color))
    }
}
