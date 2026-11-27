import SwiftData
import SwiftUI

struct OnboardingView: View {
    @Environment(\.modelContext) private var ctx
    @State private var page = 0
    @State private var micDenied = false
    @State private var showDiscovery = false

    private let pages: [(String, String, String)] = [
        ("waveform", "Find your voice", "A two-minute check finds your range, your comfortable zone and your likely voice type."),
        ("point.topleft.down.to.point.bottomright.curvepath.fill", "Train it daily", "Bite-size lessons, tuned to your range, that get harder as you improve."),
        ("music.note.list", "Sing songs that fit", "Get song picks whose melodies sit right where your voice is happiest."),
    ]

    var body: some View {
        VStack(spacing: 0) {
            TabView(selection: $page) {
                ForEach(pages.indices, id: \.self) { i in
                    VStack(spacing: 28) {
                        Spacer()
                        HeroIcon(symbol: pages[i].0, color: i == 2 ? .vfGold : .vfBlue)
                        VStack(spacing: 12) {
                            Text(pages[i].1).font(.vf(34, .heavy)).foregroundStyle(.white)
                            Text(pages[i].2).font(.vf(18, .semibold)).foregroundStyle(Color.vfTextDim)
                                .multilineTextAlignment(.center).padding(.horizontal, 28)
                        }
                        Spacer()
                        Spacer()
                    }
                    .tag(i)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))

            HStack(spacing: 8) {
                ForEach(pages.indices, id: \.self) { i in
                    Capsule().fill(i == page ? Color.vfBlue : Color.vfCardRaised)
                        .frame(width: i == page ? 26 : 10, height: 10)
                }
            }
            .animation(.spring(response: 0.35, dampingFraction: 0.7), value: page)
            .padding(.bottom, 26)

            VStack(spacing: 12) {
                if micDenied {
                    Text("Microphone access is off. Turn it on in Settings → Voice Finder to measure your voice.")
                        .font(.vf(14, .semibold)).foregroundStyle(Color.vfOrange).multilineTextAlignment(.center)
                    Button("Open Settings") {
                        if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
                    }
                    .buttonStyle(.chunky(.secondary))
                }
                Button(page < pages.count - 1 ? "Continue" : "Find my voice") {
                    if page < pages.count - 1 { withAnimation { page += 1 } } else { Task { await begin() } }
                }
                .buttonStyle(.chunky)
            }
            .padding(.horizontal, Metrics.gutter)
            .padding(.bottom, 12)
        }
        .screenBackground()
        .fullScreenCover(isPresented: $showDiscovery) {
            // hasOnboarded flips only after the cover closes, so the result card isn't torn down mid-celebration.
            DiscoveryFlowView(onFinish: { _ in
                finishOnboarding()
            }, onSkip: {
                finishOnboarding()
            })
        }
    }

    private func finishOnboarding() {
        showDiscovery = false
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
            ProgressStore.profile(ctx).hasOnboarded = true
            try? ctx.save()
        }
    }

    private func begin() async {
        switch MicPermission.state {
        case .granted: showDiscovery = true
        case .denied: micDenied = true; Haptics.warning()
        case .undetermined:
            if await MicPermission.request() { showDiscovery = true } else { micDenied = true; Haptics.warning() }
        }
    }
}
