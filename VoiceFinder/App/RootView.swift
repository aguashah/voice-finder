import SwiftData
import SwiftUI
import VoiceCore

struct RootView: View {
    @Environment(\.modelContext) private var ctx
    @Query(sort: \UserProfile.createdAt) private var profiles: [UserProfile]
    @Environment(\.scenePhase) private var phase

    private var active: UserProfile? { profiles.first(where: \.isActive) ?? profiles.first }

    var body: some View {
        // The accent colours follow the active singer's tier.
        let tier = active?.themeTier ?? .beginner
        TierTheme.current = TierTheme.for(tier)
        return Group {
            if let p = active, !p.name.isEmpty {
                if p.hasOnboarded {
                    MainTabs().id(p.persistentModelID).transition(.opacity)
                } else {
                    OnboardingView().id(p.persistentModelID).transition(.opacity)
                }
            } else {
                NameSetupView(existing: active).transition(.opacity)
            }
        }
        .id(tier)
        .tint(.vfBlue)
        .animation(.easeInOut(duration: 0.35), value: stateKey)
        .screenBackground()
        .task {
            _ = ProgressStore.profile(ctx)
            ProgressStore.adoptOrphans(ctx)
            ProgressStore.syncTheme(ctx)
            SoundFX.preload()
            HomeMusic.play()
        }
        .onChange(of: phase) { _, p in
            if p == .active { HomeMusic.play() } else { HomeMusic.pause(fade: 0.1) }
        }
    }

    private var stateKey: String {
        guard let p = active else { return "none" }
        return "\(p.name.isEmpty)-\(p.hasOnboarded)-\(p.createdAt.timeIntervalSince1970)"
    }
}

enum AppTab: Hashable { case learn, songs, voice }

struct MainTabs: View {
    @State private var tab: AppTab = Self.initialTab

    static var initialTab: AppTab {
        let args = ProcessInfo.processInfo.arguments
        if args.contains("-tabSongs") { return .songs }
        if args.contains("-tabVoice") { return .voice }
        return .learn
    }

    var body: some View {
        TabView(selection: $tab) {
            Tab("Learn", systemImage: "point.topleft.down.to.point.bottomright.curvepath.fill", value: AppTab.learn) {
                LearnView()
            }
            Tab("Songs", systemImage: "music.note.list", value: AppTab.songs) {
                SongsView()
            }
            Tab("My Voice", systemImage: "waveform", value: AppTab.voice) {
                VoiceTabView()
            }
        }
        .onChange(of: tab) { Haptics.tick() }
    }
}

/// The user's current profile, or a neutral placeholder before the voice test.
struct CurrentVoice {
    let result: VoiceResult?
    var profile: VoiceProfile { result?.profile ?? .placeholder }
    var isPlaceholder: Bool { result == nil }
}
