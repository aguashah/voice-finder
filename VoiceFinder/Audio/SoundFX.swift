import AVFoundation
import SwiftUI

/// Short game sounds (original, synthesised by scripts/make_sounds.py). Toggle in My Voice → Sound effects.
/// Outside the mic they play with the silent switch on while background music is enabled (see `idleSession`).
@MainActor
enum SoundFX {
    enum Sound: String, CaseIterable {
        case correct, almost, wrong, complete, tryagain, streak, rankup, start, tap, select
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

    /// Plays over whatever is running, mixed with your own music. In lessons the mic's session is active;
    /// sounds only play when not listening.
    static func play(_ s: Sound, after delay: Double = 0) {
        guard enabled, let p = players[s] else { return }
        if !PitchEngine.shared.isRunning { idleSession() }
        if delay > 0 {
            p.play(atTime: p.deviceCurrentTime + delay)
        } else {
            p.currentTime = 0
            p.play()
        }
    }

    /// Session when the mic is off. With music on it's `.playback` (plays even with the silent switch on,
    /// still mixed under your own music); with music off, sounds follow the silent switch (`.ambient`).
    static func idleSession() {
        let s = AVAudioSession.sharedInstance()
        try? s.setCategory(HomeMusic.enabled ? .playback : .ambient, options: [.mixWithOthers])
        try? s.setActive(true)
    }

    /// Warm up the players so the first sound has no lag.
    static func preload() { _ = players.count }
}

/// Looping home-screen music (original, scripts/make_music.py). Plays on the main tabs only:
/// it fades out whenever the mic is in use (lessons, voice test, tuner) and comes back afterwards.
@MainActor
enum HomeMusic {
    static let enabledKey = "homeMusicOn"
    static var enabled: Bool { UserDefaults.standard.object(forKey: enabledKey) as? Bool ?? true }

    private static let player: AVAudioPlayer? = {
        guard let url = Bundle.main.url(forResource: "home_music", withExtension: "m4a"),
              let p = try? AVAudioPlayer(contentsOf: url) else { return nil }
        p.numberOfLoops = -1
        p.volume = 0
        p.prepareToPlay()
        return p
    }()
    private static let level: Float = 0.32
    /// Something (a lesson, the voice test) has the screen and wants silence.
    private static var holds = 0
    // Note: it fades out (not just ducks) while the mic listens, since anything from the speaker
    // would leak into the pitch detector.
    /// Bumped on every play/pause so a late "pause after fade" doesn't stop a newer play.
    private static var generation = 0

    /// Starts or resumes the loop if it's allowed right now.
    static func play() {
        guard enabled, holds == 0, !PitchEngine.shared.isRunning, let p = player else { return }
        SoundFX.idleSession()
        generation += 1
        if !p.isPlaying { p.play() }
        p.setVolume(level, fadeDuration: 0.8)
    }

    /// Fades out and pauses (keeps the position, so it picks up where it left off).
    static func pause(fade: Double = 0.4) {
        guard let p = player, p.isPlaying else { return }
        generation += 1
        let g = generation
        p.setVolume(0, fadeDuration: fade)
        DispatchQueue.main.asyncAfter(deadline: .now() + fade) {
            if g == generation { p.pause() }
        }
    }

    /// A screen that needs quiet (lesson, voice test) calls hold on appear and release on disappear.
    static func hold() { holds += 1; pause() }
    static func release() {
        holds = max(0, holds - 1)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { play() }
    }
}
