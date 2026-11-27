#!/usr/bin/env python3
"""Synthesises Voice Finder's home-screen music loop (original composition, no samples).

A light, bouncy 8-bar loop at 100 BPM in C major: soft pad, round bass, marimba arpeggios,
a bell melody and gentle drums. Note tails wrap around, so the loop is seamless.
Standard library only. Writes VoiceFinder/Resources/Sounds/home_music.m4a (via macOS afconvert).
Run:  python3 scripts/make_music.py
"""
import math, os, random, struct, subprocess, wave

SR = 44100
BPM = 100
BEAT = 60 / BPM
BARS = 8
N = int(SR * BEAT * 4 * BARS)
OUT = os.path.join(os.path.dirname(__file__), "..", "VoiceFinder", "Resources", "Sounds")
buf = [0.0] * N
TAU = 2 * math.pi


def hz(m):
    return 440.0 * 2 ** ((m - 69) / 12)


def add(start_beat, length_s, fn, level):
    """Adds fn(t) for length_s seconds, wrapping past the end so the loop is seamless."""
    s0 = int(start_beat * BEAT * SR)
    for i in range(int(length_s * SR)):
        buf[(s0 + i) % N] += level * fn(i / SR)


def pad(m, beat, beats, level=0.05):
    f, L = hz(m), beats * BEAT
    def fn(t):
        a = min(1, t / 0.35) * min(1, max(0, (L + 0.4 - t) / 0.6))
        return a * (math.sin(TAU * f * t) + 0.6 * math.sin(TAU * f * 1.003 * t + 1)
                    + 0.15 * math.sin(TAU * f * 2 * t))
    add(beat, L + 0.4, fn, level)


def bass(m, beat, beats, level=0.22):
    f, L = hz(m), beats * BEAT * 0.9
    def fn(t):
        a = min(1, t / 0.01) * math.exp(-t * 2.2) * min(1, max(0, (L - t) / 0.03))
        return a * (math.sin(TAU * f * t) + 0.25 * math.sin(TAU * f * 2 * t))
    add(beat, L, fn, level)


def marimba(m, beat, level=0.09):
    f = hz(m)
    def fn(t):
        return math.exp(-t * 9) * (math.sin(TAU * f * t) + 0.3 * math.sin(TAU * f * 4 * t) * math.exp(-t * 30))
    add(beat, 0.5, fn, level)


def bell(m, beat, beats, level=0.12):
    f = hz(m)
    def fn(t):
        a = min(1, t / 0.005) * math.exp(-t * (2.6 / max(0.6, beats * BEAT)))
        vib = 1 + 0.002 * math.sin(TAU * 5 * t) * min(1, t / 0.3)
        return a * (math.sin(TAU * f * vib * t) + 0.3 * math.sin(TAU * f * 2 * t) * math.exp(-t * 5)
                    + 0.12 * math.sin(TAU * f * 3.01 * t) * math.exp(-t * 9))
    add(beat, beats * BEAT + 0.6, fn, level)


def kick(beat, level=0.35):
    def fn(t):
        f = 50 + 90 * math.exp(-t * 30)
        return math.exp(-t * 12) * math.sin(TAU * f * t)
    add(beat, 0.3, fn, level)


rnd = random.Random(7)
def shaker(beat, level=0.025):
    prev = [0.0]
    def fn(t):
        x = rnd.uniform(-1, 1)
        hp = x - prev[0]; prev[0] = x  # crude high-pass so it's a soft "tss"
        return hp * math.exp(-t * 45)
    add(beat, 0.12, fn, level)


def snap(beat, level=0.05):
    def fn(t):
        return (rnd.uniform(-1, 1) * 0.7 + math.sin(TAU * 1800 * t) * 0.3) * math.exp(-t * 35)
    add(beat, 0.15, fn, level)


# Chords per bar: (bass root, pad voicing, arpeggio notes)
C = (36, [60, 64, 67, 71], [60, 64, 67, 72, 71, 67, 64, 67])        # Cmaj7
Am = (33, [57, 60, 64, 67], [57, 60, 64, 69, 67, 64, 60, 64])       # Am7
F = (29, [57, 60, 65, 69], [53, 57, 60, 65, 64, 60, 57, 60])        # Fmaj7
G = (31, [55, 59, 62, 64], [55, 59, 62, 67, 64, 62, 59, 62])        # G6
Em = (28, [55, 59, 62, 64], [52, 55, 59, 64, 62, 59, 55, 59])       # Em7
prog = [C, Am, F, G, C, Am, Em, G]

for bar, (root, voicing, arp) in enumerate(prog):
    b0 = bar * 4
    for m in voicing:
        pad(m, b0, 4)
    # Bass: root on 1, octave pickup on the "and" of 2, root on 3, fifth on 4.
    bass(root, b0, 1.5); bass(root + 12, b0 + 1.5, 0.5, 0.15); bass(root, b0 + 2, 1); bass(root + 7, b0 + 3, 1, 0.18)
    for k, m in enumerate(arp):
        marimba(m + 12, b0 + k * 0.5, 0.07 if k % 2 else 0.09)
    kick(b0); kick(b0 + 2); kick(b0 + 2.5, 0.2)
    snap(b0 + 1); snap(b0 + 3)
    for k in range(8):
        shaker(b0 + k * 0.5 + 0.25, 0.03 if k % 2 else 0.02)

# Melody (beat, midi, beats): a cheerful call in bars 1–4, an answer in 5–8.
melody = [
    (0, 76, 1), (1, 79, 0.5), (1.5, 76, 0.5), (2, 74, 1), (3, 72, 1),
    (4, 72, 1), (5, 76, 0.5), (5.5, 74, 0.5), (6, 72, 1.5), (7.5, 69, 0.5),
    (8, 69, 1), (9, 72, 0.5), (9.5, 77, 0.5), (10, 76, 1), (11, 74, 1),
    (12, 74, 1.5), (13.5, 79, 0.5), (14, 77, 1), (15, 74, 1),
    (16, 76, 1), (17, 79, 0.5), (17.5, 81, 0.5), (18, 79, 1), (19, 76, 1),
    (20, 72, 1), (21, 76, 0.5), (21.5, 79, 0.5), (22, 84, 1.5), (23.5, 83, 0.5),
    (24, 79, 1), (25, 76, 0.5), (25.5, 74, 0.5), (26, 71, 1), (27, 76, 1),
    (28, 74, 1.5), (29.5, 72, 0.5), (30, 74, 1), (31, 71, 1),
]
for beat, m, beats in melody:
    bell(m, beat, beats)

peak = max(abs(x) for x in buf)
samples = [math.tanh(x / peak * 1.2) * 0.8 for x in buf]  # gentle limiting

os.makedirs(OUT, exist_ok=True)
wav = os.path.join(OUT, "home_music.wav")
with wave.open(wav, "wb") as w:
    w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
    w.writeframes(b"".join(struct.pack("<h", int(x * 32767)) for x in samples))
m4a = os.path.join(OUT, "home_music.m4a")
subprocess.run(["afconvert", "-f", "m4af", "-d", "aac", "-b", "96000", wav, m4a], check=True)
os.remove(wav)
print(m4a, f"{N / SR:.1f}s")
