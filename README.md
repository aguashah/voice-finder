# 🎤 Voice Finder — find your singing voice, then train it

**▶ [See it in action](https://slicingreaper.github.io/voice-finder/)**: screenshots and a tour. Run it yourself with Xcode (below).

![iOS 18+](https://img.shields.io/badge/iOS-18%2B-2F80FF?style=flat-square&logo=apple&logoColor=white&labelColor=000000) ![SwiftUI](https://img.shields.io/badge/SwiftUI-native-2F80FF?style=flat-square&logo=swift&logoColor=white&labelColor=000000) ![Vibecoded](https://img.shields.io/badge/vibecoded-with%20Claude-ff5ad9?style=flat-square&labelColor=000000)

> 🤖 **Vibecoded.** This app was built by AI ([Claude](https://claude.ai)) from my prompts. I decided what to build and how it behaves, and I test it on my own iPhone, but I didn't type most of the code. Treat it as a well-used prototype, not production software.

A native iPhone app that measures your voice through the microphone, tells you where it sits, and trains it with short, game-like lessons tuned to **your** range. Blue on black, chunky buttons, streaks and confetti.

<p align="center">
  <img src="docs/screenshots/voice-card.png" width="230" alt="Your voice result card">
  <img src="docs/screenshots/learn.png" width="230" alt="Lesson path">
  <img src="docs/screenshots/songs.png" width="230" alt="Song picks">
</p>
<p align="center">
  <img src="docs/screenshots/exercise.png" width="230" alt="Exercise with live pitch">
  <img src="docs/screenshots/discovery.png" width="230" alt="Voice test step">
  <img src="docs/screenshots/onboarding.png" width="230" alt="Onboarding">
</p>

## What it does

| | Feature | Details |
|:-:|:--|:--|
| 🎙️ | **Voice discovery** | Speaking pitch → an easy hummed note → slide to your lowest → slide to your highest. Out comes your range (e.g. `G2–F♯4`), your comfortable zone (tessitura), and an estimated voice type. Retake any time; history is kept. |
| 🛤️ | **Lesson path** | 14 units, 84 lessons (6 per unit, each with a one-line goal), 12 exercise types. Three gentle starter units (any note → echo one note → tiny steps) come first, then match/hold, intervals, scales, arpeggios, melodies, a range builder, **loud & soft** (dynamics), longer melodies, fast agility runs, **vibrato**, big intervals and stamina holds. Every target is placed inside your own range. |
| 📈 | **Live feedback** | Target bars vs your live pitch line, cents sharp/flat, a 0–100 score per exercise (plus stability on held notes). Vibrato exercises measure wobble speed and width; dynamics exercises measure loud-vs-soft contrast from the mic level. |
| 🔥 | **Game loop** | XP, daily streak, pass threshold to unlock the next lesson, checkpoints, a "practice weak spots" review built from your lowest-scoring skills, confetti, haptics, original game sound effects and a home-screen music loop (toggles in My Voice). No energy or lives: you can always keep practising, with a friendly break nudge after a few lessons in a row. |
| 🏆 | **Ranks** | 8 tiers from Beginner to Vocal Legend (3 divisions each), earned with XP. Each tier recolours the whole app, and the badges get flashier as you climb: wings, rays, a shine sweep, and an animated aurora ring at the top. |
| 👥 | **Profiles** | Everyone on the phone picks a name and gets their own voice results, lessons, XP and streak. |
| 🎵 | **Song picks** | 1,331 songs: best overall fit plus 9 genres (100+ each), with Latin split into 8 sections. Each song shows key, melody range, difficulty, why it fits, and a transposition tip ("sing it 2 semitones down", or an octave down for a song by the other voice range). Opens in Apple Music or Spotify. |
| 🎚️ | **Tuner** | Live note, Hz and cents with a scrolling trace. |

No account, no backend, no tracking. Audio is analysed on the phone and never recorded or uploaded. **No lyrics or song audio are bundled**: the song list is metadata only.

## Stack

- **Swift 6 toolchain + SwiftUI**, iOS 18+, iPhone only, dark mode only.
- **AVAudioEngine** for mic input and a small built-in synth for reference tones.
- **YIN pitch detection** written in Swift with **Accelerate/vDSP**, plus a smoother (median filter, octave-jump and glitch rejection, dropout bridging).
- **SwiftData** for the profile, voice results, lesson records and skill stats.
- **`VoiceCore`** local Swift package: all the non-UI logic (pitch detection, voice analysis, exercise generation, scoring, song matching), unit-tested on macOS with `swift test`.
- **XcodeGen** (`project.yml`) generates the project. The generated `VoiceFinder.xcodeproj` is checked in so it opens with one click.

```
VoiceFinder/            the app (SwiftUI)
  Audio/                PitchEngine (mic → YIN → smoother), ToneGenerator
  Design/               colours, chunky buttons, piano strip, pitch graph, confetti
  Features/             Onboarding · Discovery · Learn · Songs · Voice
  Data/                 SwiftData models, progress + song stores
  Resources/songs.json  curated song dataset
Packages/VoiceCore/     pure logic + 58 unit tests
```

## Run it

```bash
git clone git@github.com:SlicingReaper/voice-finder.git
cd voice-finder
open VoiceFinder.xcodeproj
```

Pick an iPhone simulator and press ▶︎. The simulator uses your Mac's microphone.

- **On your iPhone:** see [docs/RUN_ON_IPHONE.md](docs/RUN_ON_IPHONE.md) (free Apple ID, 7-day signing).
- **Friends without a Mac/Xcode:** `scripts/make_ipa.sh` builds an unsigned `.ipa`; they install it with AltStore → [docs/INSTALL_FOR_FRIENDS.md](docs/INSTALL_FOR_FRIENDS.md).
- **Tests:** `cd Packages/VoiceCore && swift test`, or ⌘U in Xcode.
- **Sound effects and music** are synthesised (no samples): `python3 scripts/make_sounds.py` and `python3 scripts/make_music.py` rewrite `VoiceFinder/Resources/Sounds/`.
- **Regenerate the project** after adding files: `brew install xcodegen && xcodegen generate`.
- **Debug launch arguments** (Debug builds only): `-demoData` sample progress (`-demoXP 3000` to preview a rank), `-openRanks`, `-skipIntro`, `-fakeVoice` simulated singer with audio off, `-openLesson u2l2`, `-openDiscovery`, `-tabSongs`, `-tabVoice`, `-inMemory`. `scripts/sim.sh <args>` builds, installs and launches on the simulator.
- **Simulator mic:** if the app hangs or quits when it starts listening in the simulator, macOS hasn't given *Simulator* microphone access (System Settings → Privacy & Security → Microphone). Real iPhones aren't affected.

## The song dataset

`VoiceFinder/Resources/songs.json` holds title, artist, genre, original key, the lowest and highest note of the lead melody, and a difficulty. Every range not yet checked against a score has `"verified": false` and shows as **≈ approximate** in the app. Right now that’s all 1,331 of them: they are estimates, so expect some to be a few semitones off. Adding a genre or song is a JSON edit; `swift test` validates the file.

## Status

**v0.8, working prototype, running on my iPhone.** v0.8: Latin split into 8 sections (Reggaetón, Bachata, Cumbia & Vallenato, Salsa & Merengue, Latin Pop, Regional Mexicano, Boleros & Trova, Rock en Español) with 1,331 songs in total; songs can be suggested an octave down/up, so low and high voices get far more good picks. v0.7.1: home-screen music, lesson-select sound, no quit prompt before a lesson starts. v0.7: sound effects; vocal fry filtered out of the voice test; low notes no longer jump an octave. v0.6: vibrato and dynamics units (84 lessons), rank divisions shown in the ladder. v0.5: 4 advanced units. v0.4: ranks with tier themes. v0.3: 1,000+ songs and fairer song scores, 48 lessons with goals, longer holds, steadier cents meter. v0.2 after the first real-voice test: easier starter units, fairer scoring (a slow start or singing an octave away no longer counts against you), faster pitch tracking, named profiles and tidier note names. Builds clean with 0 warnings and all 60 tests pass. Next: verify the song ranges, keep tuning scoring on real voices, more units.

---

🤖 Vibecoded with [Claude](https://claude.ai): I designed, directed and tested it, the AI wrote most of the code. More projects in [`vibecoded`](https://github.com/SlicingReaper/vibecoded).
