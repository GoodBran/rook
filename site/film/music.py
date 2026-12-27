#!/usr/bin/env python3
"""Compose the film's soundtrack: 26 seconds at 120 beats a minute, made with numpy.

    python3 site/film/music.py out.wav

One beat is half a second and one bar two, so film.html can cut on whole numbers.
The piece knocks are the app's own move sounds, listed in CREDITS.md.
"""
import sys
import wave
from pathlib import Path

import numpy as np

RATE = 48000
BEAT = 0.5
LENGTH = 26.0
N = int(LENGTH * RATE)
rng = np.random.default_rng(11)
drums, bass, keys, effects = (np.zeros((N, 2)) for _ in range(4))


def hz(note):
    return 440 * 2 ** ((note - 69) / 12)


def span(seconds):
    return np.arange(int(seconds * RATE)) / RATE


def put(bus, sound, at, gain=1.0, pan=0.0):
    start = int(round(at * RATE))
    if sound.ndim == 1:
        sound = np.stack([sound * min(1, 1 - pan), sound * min(1, 1 + pan)], 1)
    end = min(N, start + len(sound))
    if start < N:
        bus[start:end] += sound[: end - start] * gain


def band(x, low=None, high=None):
    """A soft-edged filter over a whole sound."""
    spectrum = np.fft.rfft(x, axis=0)
    f = np.fft.rfftfreq(len(x), 1 / RATE)
    shape = np.ones_like(f)
    if high:
        shape /= np.sqrt(1 + (f / high) ** 8)
    if low:
        shape *= 1 - 1 / np.sqrt(1 + (f / low) ** 8)
    return np.fft.irfft(spectrum * (shape[:, None] if x.ndim == 2 else shape), len(x), axis=0)


def noise(seconds):
    return rng.standard_normal(int(seconds * RATE))


def saw(f, t, voices=5, detune=0.006):
    out = 0
    for i in range(voices):
        ratio = 1 + detune * (i / (voices - 1) * 2 - 1) if voices > 1 else 1
        phase = (f * ratio * t + rng.random()) % 1
        step = f * ratio / RATE  # Round off the jump, so high notes stay clean.
        jump = np.where(phase < step, (phase / step - 1) ** 2, 0) - np.where(phase > 1 - step, ((phase - 1) / step + 1) ** 2, 0)
        out = out + 2 * phase - 1 + jump
    return out / voices


def fade(x, attack=0.003, release=0.02):
    a, r = int(attack * RATE), int(release * RATE)
    x = x.copy()
    up, down = np.linspace(0, 1, a), np.linspace(1, 0, r)
    x[:a] *= up[:, None] if x.ndim == 2 else up
    x[-r:] *= down[:, None] if x.ndim == 2 else down
    return x


def clip(name, speed=1.0):
    """One of the app's sounds, resampled to this file's rate and turned up to full."""
    with wave.open(str(Path(__file__).parent / "sounds" / f"{name}.wav")) as f:
        x = np.frombuffer(f.readframes(f.getnframes()), "<i2").astype(float)
        if f.getnchannels() == 2:
            x = x.reshape(-1, 2).mean(1)
        rate = f.getframerate()
    x = np.interp(np.arange(0, len(x), rate * speed / RATE), np.arange(len(x)), x)
    return x / np.max(np.abs(x))


# Sounds
t = span(0.42)
kick = np.sin(2 * np.pi * (48 * t + 150 / 34 * (1 - np.exp(-34 * t)))) * np.exp(-7.5 * t)
kick = fade(np.tanh(2.4 * kick) + 0.35 * band(noise(0.42), 1800, 9000) * np.exp(-230 * t), 0.0005, 0.05)
t = span(0.3)
clap = sum(np.where(t >= d, np.exp(-(t - d) * r), 0) for d, r in ((0, 170), (0.011, 170), (0.023, 21)))
clap = fade(np.tanh(1.7 * band(noise(0.3), 850, 7800) * clap), 0.0005)
snare = fade(np.tanh(2 * (0.7 * band(noise(0.17), 1200, 9500) + np.sin(2 * np.pi * 195 * span(0.17)))) * np.exp(-26 * span(0.17)), 0.0005)
hat = fade(band(noise(0.06), 7800) * np.exp(-75 * span(0.06)), 0.0005, 0.01)
open_hat = fade(band(noise(0.24), 6900) * np.exp(-14 * span(0.24)), 0.0005)
knock, knock2, take = clip("move0"), clip("move2"), clip("take")


def boom(seconds=2.2):
    t = span(seconds)
    body = np.sin(2 * np.pi * (36 * t + 60 / 9 * (1 - np.exp(-9 * t)))) * np.exp(-2.1 * t)
    air = band(noise(seconds), 90, 2600) * np.exp(-5.5 * t) * 0.55
    return fade(np.tanh(1.8 * body + air), 0.001, 0.2)


def crash(seconds=2.4):
    t = span(seconds)
    return fade(np.stack([band(noise(seconds), 4200) * np.exp(-2.6 * t) for _ in range(2)], 1), 0.001, 0.3)


def riser(seconds):
    t = span(seconds)
    p = t / seconds
    x = noise(seconds)
    out = np.zeros_like(x)
    for i, low in enumerate((300, 700, 1500, 3100, 6200)):  # Move up through a stack of bands.
        out += band(x, low, low * 2.1) * np.exp(-((p * 4.4 - i) ** 2) * 1.1)
    tone = saw(1, np.cumsum(98 * 2 ** (p * 2.6)) / RATE, 1)
    return fade((out * 1.2 + band(tone, 300, 5200) * 0.3) * p**1.7, 0.01, 0.004)


def flame(seconds):
    """A fire catching: a low roar with crackles on top."""
    t = span(seconds)
    roar = band(noise(seconds), 120, 900) * (0.6 + 0.4 * np.sin(2 * np.pi * 7 * t + 2 * np.sin(2 * np.pi * 2.3 * t)))
    crackle = band(np.where(rng.random(len(t)) < 0.0009, rng.standard_normal(len(t)) * 18, 0), 1500, 9000)
    return fade((roar + crackle) * np.exp(-1.4 * t), 0.02, 0.1)


def swoosh(seconds=0.34):
    p = span(seconds) / seconds
    return fade(band(noise(seconds), 700, 6500) * np.sin(np.pi * p**1.8) ** 2, 0.01)


def brass(notes, seconds, bright=2600, decay=5.0):
    """A bold horn hit that opens as it starts, a little like a fanfare."""
    t = span(seconds)
    left, right = (sum(saw(hz(n), t, 5, 0.007) for n in notes) / len(notes) for _ in range(2))
    x = np.stack([left, right], 1)
    env = (np.minimum(1, t / 0.018) * np.exp(-decay * t))[:, None]
    return fade(band(x, 150, 900) * 0.9 * np.sqrt(env) + band(x, 700, bright) * env, 0.002)


def bell(note, seconds=0.6, bright=1.0):
    t = span(seconds)
    f = hz(note)
    ring = np.sin(2 * np.pi * f * t + 2.2 * bright * np.exp(-11 * t) * np.sin(2 * np.pi * 3.01 * f * t))
    return fade(ring * np.exp(-6.5 * t), 0.001)


def sub(note, seconds):
    t = span(seconds)
    f = hz(note)
    growl = band(saw(f, t, 3, 0.005), 70, 950) * (0.45 + 0.55 * np.exp(-9 * t))
    return fade(np.tanh(1.5 * (np.sin(2 * np.pi * f * t) + 0.95 * growl)), 0.004, 0.03)


# D minor, one chord a bar.
CHORDS = [
    (26, [57, 62, 65, 69]),  # Dm
    (34, [58, 62, 65, 70]),  # Bb
    (29, [57, 60, 65, 69]),  # F
    (24, [55, 60, 64, 67]),  # C
]
BASS = [(0, 0.45), (0.5, 0.3), (1.25, 0.3), (1.5, 0.45), (2.25, 0.3), (2.75, 0.3), (3, 0.45), (3.5, 0.4)]
HORNS = [0, 1.5, 2.75]
TUNE = [(0, 74), (0.5, 77), (1, 81), (1.75, 79), (2.5, 77), (3, 76), (3.5, 72)]
kicks = []


def add_kick(at, gain=1.0):
    put(drums, kick, at, 0.95 * gain)
    kicks.append(at)


def groove(start, bars, tune=False, bright=2600, drop_last=0, first=0):
    for bar in range(bars):
        at = start + bar * 4 * BEAT
        root, chord = CHORDS[(bar + first) % 4]
        for beat in range(4 - (drop_last if bar == bars - 1 else 0)):
            add_kick(at + beat * BEAT)
            if beat % 2:
                put(drums, clap, at + beat * BEAT, 0.6)
            put(drums, open_hat, at + (beat + 0.5) * BEAT, 0.18, 0.12)
            for q in range(4):
                put(drums, hat, at + (beat + q / 4) * BEAT, (0.14, 0.06, 0.1, 0.08)[q], -0.25 if q % 2 else 0.2)
            # Chess pieces keep time where a shaker would.
            put(drums, knock if beat % 2 else knock2, at + (beat + 0.75) * BEAT, 0.3, 0.35)
            put(drums, knock2, at + (beat + 0.25) * BEAT, 0.16, -0.35)
        for offset, length in BASS:
            if offset < 4 - (drop_last if bar == bars - 1 else 0):
                put(bass, sub(root + (12 if offset in (1.25, 2.75) else 0), length * BEAT * 1.6), at + offset * BEAT, 0.5)
        for i, offset in enumerate(HORNS):
            put(keys, brass(chord, 0.5 if i else 0.7, bright), at + offset * BEAT, 0.62 if i == 0 else 0.42)
        if tune:
            for offset, note in TUNE:
                put(keys, bell(note, 0.6), at + offset * BEAT, 0.2, 0.15)
                put(keys, bell(note + 12, 0.4, 0.5), at + offset * BEAT, 0.07, -0.3)


# 0 to 2: mate, in, two.
put(effects, boom(), 0, 0.72)
for i, note in enumerate((50, 53, 57)):
    put(keys, brass([note, note + 12], 0.45, 1900), i * BEAT, 0.62)
    put(drums, knock, i * BEAT, 0.9)
    if i:
        add_kick(i * BEAT, 0.7)
put(effects, swoosh(), 1.6, 0.35)
# 2 to 4: the knight takes, the pawn takes back, and the queen lifts off.
put(drums, take, 2, 1.5)
put(effects, boom(1.4), 2, 0.55)
put(drums, take, 2.5, 1.1, 0.2)
add_kick(2.5, 0.6)
put(effects, riser(1.0), 2.86, 0.62)
for i in range(4):
    put(drums, snare, 3 + i * 0.125, 0.12 + 0.07 * i)
# 4 to 6: mate. The word lands on the next beat.
put(drums, take, 4, 1.8)
put(effects, boom(2.6), 4, 0.95)
put(effects, crash(), 4, 0.3)
put(keys, brass([50, 57, 62, 65, 69], 0.5, 3600), 4, 0.8)
put(keys, brass([50, 57, 62, 65, 74], 1.3, 3800, 2.6), 4.5, 0.9)
add_kick(4)
add_kick(4.5)
for i in range(6):
    put(keys, bell((74, 77, 81, 86, 89, 93)[i], 0.7), 4.5 + i * 0.09, 0.15, -0.4 + i * 0.16)
for i in range(4):
    put(drums, snare, 5.5 + i * 0.125, 0.16 + 0.08 * i)
put(effects, riser(0.9), 5.1, 0.3)
# 6 to 20: the groove, with something for each cut.
put(effects, crash(1.8), 6, 0.2)
groove(6, 2)
put(drums, take, 6.5, 1.0)
put(effects, boom(1.2), 6.5, 0.4)
groove(10, 1, bright=3000, first=2)
for i in range(4):
    put(effects, flame(0.7), 10 + i * BEAT, 0.16 + 0.09 * i, -0.3 if i % 2 else 0.3)
put(effects, crash(1.8), 12, 0.22)
put(effects, flame(2.0), 12.2, 0.42)
groove(12, 1, tune=True, bright=3400, first=3)
groove(14, 1, bright=3000)
for i, notes in enumerate(((81, 86), (77, 81), (56, 57), (49, 50))):
    for n in notes:
        put(keys, bell(n, 0.7, 1.4) if i < 2 else brass([n], 0.45, 1500), 14 + i * BEAT, 0.3 if i < 2 else 0.5)
put(effects, crash(1.6), 16, 0.17)
groove(16, 2, tune=True, bright=3200, drop_last=1, first=1)
# 20 to 22: a plane goes over, then a run back in.
t = span(2.0)
plane = band(noise(2.0), 150, 1100) * np.exp(-((t - 0.95) ** 2) * 2.6)
put(effects, np.stack([plane * np.linspace(1, 0.15, len(t)), plane * np.linspace(0.15, 1, len(t))], 1), 20, 0.2)
put(keys, bell(69, 1.2, 0.3), 20, 0.24)
put(drums, knock, 21, 1.1)
for i, n in enumerate((62, 65, 69)):
    put(keys, bell(n, 1.0, 0.4), 21, 0.17, -0.3 + 0.3 * i)
put(effects, riser(0.72), 21.02, 0.55)
for i in range(6):
    put(drums, snare, 21.12 + i * 0.105, 0.12 + 0.05 * i)
# 22 to 24: back, louder. 24: the last hit rings out.
put(effects, boom(2.6), 22, 0.9)
put(effects, crash(), 22, 0.28)
groove(22, 1, tune=True, bright=4600)
add_kick(24)
put(drums, take, 24, 1.3)
put(effects, boom(2.0), 24, 0.85)
put(effects, crash(2.0), 24, 0.25)
put(bass, sub(26, 1.0), 24, 0.4)
put(keys, brass([50, 57, 62, 66, 69, 74], 1.9, 3400, 2.2), 24, 0.95)  # Ends in D major.
put(keys, bell(86, 1.8, 0.4), 24, 0.16)

# Make room for each kick, then add space and glue the mix together.
duck = np.ones(N)
for at in kicks:
    i = int(at * RATE)
    shape = 1 - 0.72 * np.exp(-span(0.45) * 8.5)
    duck[i : i + len(shape)] = np.minimum(duck[i : i + len(shape)], shape[: N - i])
bass *= duck[:, None]
keys *= (0.45 + 0.55 * duck)[:, None]
# Phone and laptop speakers have no low end, so the middle and top carry the beat too.
drums = 0.8 * drums + 1.4 * band(drums, 900)
bass = 0.62 * bass + 1.3 * band(bass, 160)
keys = 2.2 * keys + 1.1 * band(keys, 1400)


def reverb(x, seconds=1.3):
    t = span(seconds)
    size = 2 ** int(np.ceil(np.log2(N + len(t))))
    out = np.zeros_like(x)
    for side in range(2):
        tail = band(noise(seconds), 350, 6200) * np.exp(-5 * t)
        tail /= np.sqrt(np.sum(tail**2))
        out[:, side] = np.fft.irfft(np.fft.rfft(x[:, side], size) * np.fft.rfft(tail, size), size)[:N]
    return out


mix = drums + bass + keys + effects + 0.22 * reverb(keys + 0.45 * effects) + 0.07 * reverb(drums, 0.6)
# Silence just before each drop makes it land.
for start, end in ((3.84, 4.0), (21.76, 22.0)):
    a, b, soft = int(start * RATE), int(end * RATE), int(0.02 * RATE)
    mix[a : a + soft] *= np.linspace(1, 0, soft)[:, None]
    mix[a + soft : b] = 0
mix = np.tanh(band(mix, 26) * 0.72)
mix[-int(0.6 * RATE) :] *= np.linspace(1, 0, int(0.6 * RATE))[:, None] ** 1.5
# Leave headroom: AAC overshoots the original peaks.
mix *= 0.56 / np.max(np.abs(mix))
with wave.open(sys.argv[1], "wb") as out:
    out.setnchannels(2)
    out.setsampwidth(2)
    out.setframerate(RATE)
    out.writeframes((mix * 32767).astype("<i2").tobytes())
