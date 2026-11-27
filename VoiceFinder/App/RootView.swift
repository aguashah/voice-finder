import SwiftData
import SwiftUI
import VoiceCore

struct RootView: View {
    @Environment(\.modelContext) private var ctx
    @Query private var profiles: [UserProfile]

    var body: some View {
        Group {
            if let p = profiles.first, p.hasOnboarded {
                MainTabs()
                    .transition(.opacity)
            } else {
                OnboardingView()
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.35), value: profiles.first?.hasOnboarded)
        .screenBackground()
        .task { _ = ProgressStore.profile(ctx) }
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
