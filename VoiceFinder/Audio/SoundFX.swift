import AVFoundation
import SwiftUI

/// Short game sounds (original, synthesised by scripts/make_sounds.py). Toggle in My Voice → Sound effects.
@MainActor
enum SoundFX {
    enum Sound: String, CaseIterable {
        case correct, almost, wrong, complete, tryagain, streak, rankup, start, tap
    }

    static let enabledKey = "soundEffectsOn"
    static var enabled: Bool { UserDefaults.standard.object(forKey: enabledKey) as? Bool ?? true }

    private static var players: [Sound: AVAudioPlayer] = {
        var p: [Sound: AVAudioPlayer] = [:]
        for s in Sound.allCases {
            guard let url = Bundle.main.url(forResource: s.rawValue, withExtension: "wav"),
                  let player = try? AVAudioPlayer(contentsOf: url) else { continue }
            player.volume = s == .tap ? 0.35 : 0.7
            player.prepareToPlay()
            p[s] = player
        }
        return p
    }()

    /// Plays over whatever is running. Outside lessons the session is `.ambient`, so the silent switch mutes it
    /// and it mixes with your music. In lessons the mic's session is active; sounds only play when not listening.
    static func play(_ s: Sound, after delay: Double = 0) {
        guard enabled, let p = players[s] else { return }
        if !PitchEngine.shared.isRunning {
            try? AVAudioSession.sharedInstance().setCategory(.ambient, options: [.mixWithOthers])
            try? AVAudioSession.sharedInstance().setActive(true)
        }
        if delay > 0 {
            p.play(atTime: p.deviceCurrentTime + delay)
        } else {
            p.currentTime = 0
            p.play()
        }
    }

    /// Warm up the players so the first sound has no lag.
    static func preload() { _ = players.count }
}
