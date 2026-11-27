#!/usr/bin/env python3
"""Synthesises Voice Finder's sound effects (original, no samples) into VoiceFinder/Resources/Sounds/.

Bright, bouncy game sounds in the spirit of language-learning apps: bell-like chimes for wins,
a soft low "bwomp" for misses, arpeggio fanfares for lesson complete and rank-ups.
Standard library only. Run:  python3 scripts/make_sounds.py
"""
import math, os, random, struct, wave

SR = 44100
OUT = os.path.join(os.path.dirname(__file__), "..", "VoiceFinder", "Resources", "Sounds")


def hz(midi):
    return 440.0 * 2 ** ((midi - 69) / 12)


def env(t, attack, decay, length):
    """Fast attack, exponential decay, gentle tail-off at the end."""
    if t < attack:
        a = t / attack
    else:
        a = math.exp(-(t - attack) / decay)
    fade = min(1.0, (length - t) / 0.02) if length - t < 0.02 else 1.0
    return a * fade


def bell(f, t):
    """Marimba/bell timbre: fundamental + a bright inharmonic partial that dies fast."""
    return (math.sin(2 * math.pi * f * t)
            + 0.35 * math.sin(2 * math.pi * f * 2.0 * t) * math.exp(-t * 6)
            + 0.18 * math.sin(2 * math.pi * f * 3.98 * t) * math.exp(-t * 14))


def soft(f, t):
    """Rounded triangle-ish tone for the gentle sounds."""
    return math.sin(2 * math.pi * f * t) + 0.12 * math.sin(2 * math.pi * f * 3 * t)


def render(notes, length, gain=0.5, timbre=bell, decay=0.18, attack=0.004, sparkle=0.0, glide=None):
    """notes: list of (start_s, midi, level). glide: (start_midi, end_midi) for a pitch sweep."""
    n = int(SR * length)
    buf = [0.0] * n
    for start, midi, level in notes:
        s0 = int(start * SR)
        for i in range(s0, n):
            t = (i - s0) / SR
            f = hz(midi)
            if glide:
                k = min(1.0, t / max(0.001, length - start))
                f = hz(glide[0] + (glide[1] - glide[0]) * k)
            buf[i] += level * timbre(f, t) * env(t, attack, decay, length - start)
    if sparkle:
        rnd = random.Random(4)
        for _ in range(int(40 * sparkle)):
            st = rnd.uniform(0.05, length * 0.7)
            f = rnd.choice([hz(96), hz(100), hz(103), hz(108)])
            s0 = int(st * SR)
            for i in range(s0, min(n, s0 + int(0.12 * SR))):
                t = (i - s0) / SR
                buf[i] += 0.05 * math.sin(2 * math.pi * f * t) * math.exp(-t * 40)
    peak = max(1e-9, max(abs(x) for x in buf))
    return [x / peak * gain for x in buf]


def write(name, samples):
    os.makedirs(OUT, exist_ok=True)
    path = os.path.join(OUT, name + ".wav")
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(b"".join(struct.pack("<h", int(max(-1, min(1, x)) * 32767)) for x in samples))
    print(path)


# Correct: quick rising major-third "ding-ding".
write("correct", render([(0.0, 84, 0.8), (0.085, 88, 1.0)], 0.55, gain=0.55))
# Almost: a single friendly ding.
write("almost", render([(0.0, 81, 1.0)], 0.4, gain=0.45))
# Wrong: soft, low, falling two-note "bwomp" (never harsh).
write("wrong", render([(0.0, 55, 1.0), (0.12, 51, 0.9)], 0.5, gain=0.45, timbre=soft, decay=0.12))
# Lesson complete: arpeggio up + sparkle.
write("complete", render([(0.0, 72, 0.8), (0.09, 76, 0.85), (0.18, 79, 0.9), (0.27, 84, 1.0), (0.27, 88, 0.5)],
                         1.3, gain=0.55, decay=0.32, sparkle=1.0))
# Try again (lesson not passed): gentle two-note, no sadness.
write("tryagain", render([(0.0, 72, 0.9), (0.14, 69, 0.8)], 0.6, gain=0.4, timbre=soft, decay=0.2))
# Streak: coin-like double blip.
write("streak", render([(0.0, 88, 0.7), (0.07, 95, 1.0)], 0.45, gain=0.45, decay=0.1, sparkle=0.4))
# Rank up: big fanfare, two arpeggios and a held chord with shimmer.
write("rankup", render([(0.0, 67, 0.7), (0.08, 71, 0.75), (0.16, 74, 0.8), (0.24, 79, 0.85),
                        (0.40, 72, 0.8), (0.48, 76, 0.85), (0.56, 79, 0.9), (0.64, 84, 1.0),
                        (0.64, 88, 0.6), (0.64, 91, 0.45)], 2.0, gain=0.6, decay=0.45, sparkle=2.0))
# Start: short upward "pop" sweep.
write("start", render([(0.0, 72, 1.0)], 0.18, gain=0.4, timbre=soft, decay=0.06, glide=(66, 84)))
# Tap: tiny wooden click for lesson nodes.
write("tap", render([(0.0, 90, 1.0)], 0.06, gain=0.3, timbre=soft, decay=0.012, attack=0.001))
# Select (opening a lesson): bubbly pop up into a bright two-note chime.
write("select", render([(0.0, 79, 0.7), (0.06, 86, 1.0), (0.06, 91, 0.35)], 0.42, gain=0.5, decay=0.11, sparkle=0.3))
