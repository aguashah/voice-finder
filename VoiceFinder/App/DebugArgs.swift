import Foundation

#if DEBUG
/// Debug-only launch arguments for screenshots and UI work:
/// -demoData [-demoXP n] · -inMemory · -tabSongs · -tabVoice · -openLesson <id> · -openDiscovery · -fakeVoice · -openRanks · -skipIntro
enum DebugArgs {
    static func has(_ flag: String) -> Bool { ProcessInfo.processInfo.arguments.contains(flag) }
    static func value(_ flag: String) -> String? {
        let a = ProcessInfo.processInfo.arguments
        guard let i = a.firstIndex(of: flag), i + 1 < a.count else { return nil }
        return a[i + 1]
    }
}
#endif
