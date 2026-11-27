import SwiftData
import SwiftUI
import VoiceCore

struct VoiceTabView: View {
    @Environment(\.modelContext) private var ctx
    @Query(sort: \VoiceResult.date, order: .reverse) private var results: [VoiceResult]
    @Query private var profiles: [UserProfile]
    @State private var showDiscovery = false
    @State private var confirmReset = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    Text("My voice").font(.vf(32, .heavy)).foregroundStyle(.white).padding(.top, 8)

                    if let latest = results.first {
                        VoiceCardView(result: latest)
                    } else {
                        Card(fill: .vfBlueDeep) {
                            VStack(alignment: .leading, spacing: 10) {
                                Text("No voice test yet").font(.vf(22, .heavy)).foregroundStyle(.white)
                                Text("Find your range, comfortable zone and voice type in about two minutes.")
                                    .font(.vf(15, .semibold)).foregroundStyle(Color.vfTextDim)
                            }
                        }
                    }

                    Button { showDiscovery = true } label: {
                        Label(results.isEmpty ? "Find my voice" : "Retake the test", systemImage: "waveform")
                    }
                    .buttonStyle(.chunky)

                    NavigationLink { TunerView() } label: {
                        HStack(spacing: 14) {
                            Image(systemName: "tuningfork").font(.vf(22, .heavy)).foregroundStyle(.white)
                                .frame(width: 48, height: 48).background(Circle().fill(Color.vfBlue))
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Pitch tuner").font(.vf(18, .heavy)).foregroundStyle(.white)
                                Text("Live note, Hz and cents").font(.vf(14, .semibold)).foregroundStyle(Color.vfTextDim)
                            }
                            Spacer()
                            Image(systemName: "chevron.right").font(.vf(16, .heavy)).foregroundStyle(Color.vfTextFaint)
                        }
                        .padding(14)
                        .background(RoundedRectangle(cornerRadius: Metrics.corner, style: .continuous).fill(Color.vfCard))
                    }

                    if let p = profiles.first { statsRow(p) }

                    if results.count > 1 {
                        SectionTitle(text: "History")
                        VStack(spacing: 10) {
                            ForEach(results) { r in historyRow(r) }
                        }
                    }

                    SectionTitle(text: "About")
                    Text("Voice Finder estimates pitch from your microphone on-device. Nothing is recorded or uploaded. Voice types are an estimate from range and speaking pitch, not a diagnosis. Training trumps labels.")
                        .font(.vf(13, .medium)).foregroundStyle(Color.vfTextDim)

                    Button("Reset progress") { confirmReset = true }
                        .font(.vf(15, .bold)).foregroundStyle(Color.vfRed)
                        .padding(.top, 4)
                }
                .padding(.horizontal, Metrics.gutter)
                .padding(.bottom, 30)
            }
            .screenBackground()
            .fullScreenCover(isPresented: $showDiscovery) {
                DiscoveryFlowView(onFinish: { _ in showDiscovery = false })
            }
            .confirmationDialog("Reset XP, streak and lesson progress? Your voice results are kept.",
                                isPresented: $confirmReset, titleVisibility: .visible) {
                Button("Reset progress", role: .destructive) { ProgressStore.resetProgress(ctx) }
                Button("Cancel", role: .cancel) {}
            }
        }
    }

    private func statsRow(_ p: UserProfile) -> some View {
        HStack(spacing: 10) {
            statTile("flame.fill", "\(p.currentStreak)", "Day streak", .vfOrange)
            statTile("bolt.fill", "\(p.xp)", "Total XP", .vfGold)
            statTile("checkmark.seal.fill", "\(p.lessonsCompleted)", "Lessons", .vfBlue)
        }
    }

    private func statTile(_ icon: String, _ value: String, _ label: String, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Image(systemName: icon).font(.vf(20, .heavy)).foregroundStyle(color)
            Text(value).font(.vf(24, .heavy)).foregroundStyle(.white)
            Text(label).font(.vf(12, .bold)).foregroundStyle(Color.vfTextDim)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(RoundedRectangle(cornerRadius: Metrics.corner, style: .continuous).fill(Color.vfCard))
    }

    private func historyRow(_ r: VoiceResult) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(r.voiceType.displayName).font(.vf(16, .heavy)).foregroundStyle(.white)
                Text(r.date.formatted(date: .abbreviated, time: .shortened)).font(.vf(12, .semibold)).foregroundStyle(Color.vfTextDim)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                Text(Pitch.rangeName(r.lowest, r.highest)).font(.vf(15, .heavy)).foregroundStyle(Color.vfBlueLight)
                Text("comfy \(Pitch.rangeName(r.tessituraLow, r.tessituraHigh))").font(.vf(12, .semibold)).foregroundStyle(Color.vfTextDim)
            }
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color.vfCard))
    }
}
