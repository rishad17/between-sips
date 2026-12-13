"""Generates every sound in Between Sips: sound effects, two music loops and
the ambience loops. Everything is synthesised from scratch with numpy, so the
audio is 100% original and free to ship.

Run from the project folder (needs Python 3 + numpy):

    python tools/make_audio.py
    python tools/make_audio.py cafe_morning cat_mrrp   (only write these files)

Files are written as 16-bit mono WAV into assets/audio/. Loops get a WAV
'smpl' chunk, which Godot's importer reads as the loop points, so they repeat
seamlessly. Loops are rendered "circularly" (sounds that run past the end
wrap around to the start), which is what makes them seamless.

To replace any sound with your own recording, drop an .ogg/.wav with the same
name next to it (AudioManager prefers .ogg over .wav).
"""
import os
import struct
import sys
import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "audio")
SR_SFX = 44100
SR_MUSIC = 32000
SR_AMB = 22050
RNG = np.random.default_rng(20241221)
## File names (without extension) to write; empty = all. Everything is still
## generated in the same order, so the random numbers (and every other file)
## stay exactly the same.
ONLY = set(sys.argv[1:])


# --- Output ------------------------------------------------------------------

def write_wav(rel_path, data, sr, loop=False, peak=0.9):
    if ONLY and os.path.splitext(os.path.basename(rel_path))[0] not in ONLY:
        return
    data = np.asarray(data, dtype=np.float64)
    top = np.max(np.abs(data)) or 1.0
    data = data / top * peak
    if not loop:
        # Short fade-out so one-shot sounds never end with a click.
        fade = min(len(data), int(0.03 * sr))
        data[-fade:] *= np.linspace(1, 0, fade)
    pcm = np.clip(data * 32767, -32768, 32767).astype("<i2").tobytes()
    chunks = b"fmt " + struct.pack("<IHHIIHH", 16, 1, 1, sr, sr * 2, 2, 16)
    chunks += b"data" + struct.pack("<I", len(pcm)) + pcm
    if len(pcm) % 2:
        chunks += b"\x00"
    if loop:
        frames = len(data)
        smpl = struct.pack("<IIIIIIIII", 0, 0, int(1e9 / sr), 60, 0, 0, 0, 1, 0)
        smpl += struct.pack("<IIIIII", 0, 0, 0, frames - 1, 0, 0)
        chunks += b"smpl" + struct.pack("<I", len(smpl)) + smpl
    path = os.path.join(OUT, rel_path)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "wb") as f:
        f.write(b"RIFF" + struct.pack("<I", 4 + len(chunks)) + b"WAVE" + chunks)
    print("  %-32s %5.1fs  %4d KB" % (rel_path, len(data) / sr, os.path.getsize(path) // 1024))


# --- Building blocks ---------------------------------------------------------

def t_axis(duration, sr):
    return np.arange(int(duration * sr)) / sr


def band(signal, sr, lo=0.0, hi=None, soft=0.15):
    """Band-pass with smooth edges, done in the frequency domain (circular)."""
    spectrum = np.fft.rfft(signal)
    freqs = np.fft.rfftfreq(len(signal), 1 / sr)
    hi = hi or sr / 2
    mask = np.ones_like(freqs)
    if lo > 0:
        mask *= 1 / (1 + (lo / np.maximum(freqs, 1e-3)) ** (2 / soft * 0.15))
    mask *= 1 / (1 + (freqs / hi) ** (2 / soft * 0.15))
    return np.fft.irfft(spectrum * mask, len(signal))


def colored_noise(n, sr, color="pink", lo=20, hi=None):
    """White/pink/brown noise, band limited. Circular, so it loops seamlessly."""
    spectrum = np.fft.rfft(RNG.standard_normal(n))
    freqs = np.maximum(np.fft.rfftfreq(n, 1 / sr), 1.0)
    if color == "pink":
        spectrum /= np.sqrt(freqs)
    elif color == "brown":
        spectrum /= freqs
    noise = np.fft.irfft(spectrum, n)
    noise = band(noise, sr, lo, hi)
    return noise / (np.max(np.abs(noise)) or 1)


def decay(t, seconds):
    return np.exp(-t / seconds)


def attack(t, seconds):
    return np.clip(t / max(seconds, 1e-4), 0, 1)


def bell(freq, duration, sr, partials=((1, 1.0, 1.0), (2.76, 0.45, 0.5), (5.4, 0.25, 0.3), (8.9, 0.1, 0.18)), length=0.6):
    """Inharmonic bell/chime: (ratio, amplitude, decay factor)."""
    t = t_axis(duration, sr)
    out = np.zeros_like(t)
    for ratio, amp, dec in partials:
        out += amp * np.sin(2 * np.pi * freq * ratio * t + RNG.uniform(0, 6)) * decay(t, length * dec)
    return out * attack(t, 0.002)


def place(buffer, start_sample, sound, circular=False):
    n = len(buffer)
    end = start_sample + len(sound)
    if circular:
        idx = np.arange(start_sample, end) % n
        np.add.at(buffer, idx, sound)
    else:
        end = min(end, n)
        buffer[start_sample:end] += sound[: end - start_sample]


def reverb(signal, sr, seconds=1.6, mix=0.25, hi=6000):
    """Circular convolution with a decaying noise tail (keeps loops seamless)."""
    n = len(signal)
    t = np.arange(n) / sr
    impulse = RNG.standard_normal(n) * np.exp(-t / (seconds / 4.0))
    impulse[: int(0.012 * sr)] = 0
    impulse = band(impulse, sr, 150, hi)
    impulse /= np.sqrt(np.sum(impulse ** 2)) or 1
    wet = np.fft.irfft(np.fft.rfft(signal) * np.fft.rfft(impulse), n)
    wet *= (np.max(np.abs(signal)) or 1) / (np.max(np.abs(wet)) or 1)
    return signal * (1 - mix) + wet * mix


def midi(note):
    return 440.0 * 2 ** ((note - 69) / 12)


# --- Instruments -------------------------------------------------------------

def epiano(note, duration, sr, velocity=0.6):
    """Warm electric piano: a few harmonics, soft bell tine, gentle tremolo."""
    f = midi(note)
    t = t_axis(duration + 1.2, sr)
    tone = (np.sin(2 * np.pi * f * t) + 0.35 * np.sin(2 * np.pi * 2 * f * t) * decay(t, 0.5)
            + 0.12 * np.sin(2 * np.pi * 3.01 * f * t) * decay(t, 0.25)
            + 0.18 * np.sin(2 * np.pi * 7.1 * f * t) * decay(t, 0.05))
    env = attack(t, 0.006) * decay(t, 1.4) * np.where(t < duration, 1.0, np.exp(-(t - duration) / 0.25))
    tremolo = 1 + 0.06 * np.sin(2 * np.pi * 4.5 * t)
    return tone * env * tremolo * velocity


def piano(note, duration, sr, velocity=0.6):
    """Soft felt piano: slightly inharmonic partials that decay at different speeds."""
    f = midi(note)
    t = t_axis(duration + 2.0, sr)
    tone = np.zeros_like(t)
    for k, amp in enumerate([1.0, 0.5, 0.28, 0.16, 0.08, 0.05], start=1):
        stretch = k * (1 + 0.0004 * k * k)
        tone += amp * np.sin(2 * np.pi * f * stretch * t + RNG.uniform(0, 6)) * decay(t, 2.2 / k ** 0.7)
    hammer = band(RNG.standard_normal(len(t)), sr, 800, 3000) * decay(t, 0.008) * 0.15
    env = attack(t, 0.004) * np.where(t < duration, 1.0, np.exp(-(t - duration) / 0.5))
    return (tone + hammer) * env * velocity


def bass(note, duration, sr, velocity=0.7):
    f = midi(note)
    t = t_axis(duration + 0.3, sr)
    tone = np.sin(2 * np.pi * f * t) + 0.25 * np.sin(2 * np.pi * 2 * f * t)
    env = attack(t, 0.01) * decay(t, 1.2) * np.where(t < duration, 1.0, np.exp(-(t - duration) / 0.08))
    return tone * env * velocity


def kick(sr):
    t = t_axis(0.35, sr)
    pitch = 50 + 70 * np.exp(-t / 0.04)
    return np.sin(2 * np.pi * np.cumsum(pitch) / sr) * decay(t, 0.12)


def snare(sr, soft=True):
    t = t_axis(0.25, sr)
    noise = band(RNG.standard_normal(len(t)), sr, 1200, 6000) * decay(t, 0.06)
    body = np.sin(2 * np.pi * 190 * t) * decay(t, 0.04) * 0.5
    return (noise * (0.6 if soft else 1.0) + body)


def hat(sr):
    t = t_axis(0.06, sr)
    return band(RNG.standard_normal(len(t)), sr, 6000, 12000) * decay(t, 0.015)


def vinyl(n, sr, density=6.0):
    """Soft hiss with occasional crackles - the 'old record' warmth of lo-fi."""
    hiss = colored_noise(n, sr, "pink", 2000, 9000) * 0.02
    crackle = np.zeros(n)
    for _ in range(int(n / sr * density)):
        pos = RNG.integers(0, n)
        length = RNG.integers(20, 80)
        click = RNG.standard_normal(length) * np.exp(-np.arange(length) / 8.0) * RNG.uniform(0.05, 0.25)
        place(crackle, pos, click, circular=True)
    return hiss + band(crackle, sr, 800, 7000)


# --- Music -------------------------------------------------------------------

def cafe_lofi():
    """Original lo-fi loop: Fmaj7 - Em7 - Dm9 - Cmaj9, 80 BPM, 16 bars."""
    sr, bpm, bars = SR_MUSIC, 80, 16
    beat = 60 / bpm
    n = int(bars * 4 * beat * sr)
    keys = np.zeros(n)
    low = np.zeros(n)
    drums = np.zeros(n)
    lead = np.zeros(n)
    chords = [(53, 57, 60, 64), (52, 55, 59, 62), (50, 53, 57, 60, 64), (48, 52, 55, 59, 62)]
    roots = [41, 40, 38, 36]
    swing = 0.09 * beat
    for bar in range(bars):
        chord = chords[bar % 4]
        start = bar * 4 * beat
        # Chord stabs: on 1 (long) and the "and" of 2 (short), slightly strummed.
        for hit, length, vel in ((0.0, 2.2, 0.5), (1.5 + 0.09, 1.6, 0.32)):
            for i, note in enumerate(chord):
                pos = int((start + hit * beat + i * 0.012) * sr)
                place(keys, pos, epiano(note, length * beat, sr, vel * RNG.uniform(0.85, 1.0)), circular=True)
        # Bass: root on 1, fifth or octave pickup on 3.
        place(low, int(start * sr), bass(roots[bar % 4], 1.8 * beat, sr), circular=True)
        place(low, int((start + 2.5 * beat) * sr), bass(roots[bar % 4] + (7 if bar % 2 else 12), 1.2 * beat, sr, 0.5), circular=True)
        # Drums (lightly humanised).
        for b in (0, 2):
            place(drums, int((start + b * beat) * sr), kick(sr) * 0.9, circular=True)
        if bar % 4 == 3:
            place(drums, int((start + 2.75 * beat) * sr), kick(sr) * 0.5, circular=True)
        for b in (1, 3):
            place(drums, int((start + b * beat + 0.01) * sr), snare(sr) * 0.55, circular=True)
        for e in range(8):
            offset = e * beat / 2 + (swing if e % 2 else 0)
            place(drums, int((start + offset) * sr), hat(sr) * (0.22 if e % 2 else 0.32) * RNG.uniform(0.7, 1.0), circular=True)
    # A gentle melody from bar 5 on: C major pentatonic, phrases of 2 bars.
    scale = [72, 74, 76, 79, 81, 84]
    for bar in range(4, bars, 2):
        start = bar * 4 * beat
        pos_beats = 0.0
        note_index = RNG.integers(0, 4)
        while pos_beats < 7.0:
            length = RNG.choice([0.5, 1.0, 1.0, 1.5, 2.0])
            if RNG.random() < 0.8:
                note = scale[int(np.clip(note_index, 0, len(scale) - 1))]
                place(lead, int((start + pos_beats * beat) * sr), epiano(note, length * beat * 0.9, sr, 0.35), circular=True)
            note_index += RNG.choice([-2, -1, -1, 1, 1, 2])
            pos_beats += length
    mix = keys * 0.55 + low * 0.5 + drums * 0.45 + lead * 0.5
    mix = band(mix, sr, 35, 5200)           # warm, slightly muffled lo-fi tone
    mix = reverb(mix, sr, 1.4, 0.2)
    mix += vinyl(n, sr) * np.max(np.abs(mix))
    return mix, sr


def menu_piano():
    """Original slow piano piece for the title screen: Am9 - Fmaj7 - C - G6, 66 BPM."""
    sr, bpm, bars = SR_MUSIC, 66, 16
    beat = 60 / bpm
    n = int(bars * 4 * beat * sr)
    out = np.zeros(n)
    chords = [(45, 52, 59, 60, 64, 71), (41, 48, 55, 57, 64, 69), (36, 43, 52, 55, 60, 67), (43, 50, 55, 59, 64, 66)]
    for bar in range(bars):
        chord = chords[bar % 4]
        start = bar * 4 * beat
        place(out, int(start * sr), piano(chord[0], 3.8 * beat, sr, 0.55), circular=True)
        # Rolling arpeggio in eighths: up, then a little way back down.
        pattern = [1, 2, 3, 4, 5, 4, 3, 2]
        for e, idx in enumerate(pattern):
            vel = 0.32 if e % 2 else 0.4
            place(out, int((start + e * beat / 2 + RNG.uniform(0, 0.01)) * sr), piano(chord[idx], 1.6 * beat, sr, vel), circular=True)
        # Melody on the second half of the piece.
        if bar >= 8 and bar % 2 == 0:
            melody = [chord[-1] + 12, chord[-2] + 12, chord[-1] + 12 + (2 if bar % 4 == 0 else -1)]
            for i, note in enumerate(melody):
                place(out, int((start + i * 1.33 * beat) * sr), piano(note, 1.2 * beat, sr, 0.38), circular=True)
    out = band(out, sr, 30, 7000)
    out = reverb(out, sr, 2.6, 0.32)
    return out, sr


def cafe_morning():
    """Original bright morning loop: Cmaj9 - Am7 - Dm9 - G13, 92 BPM, 16 bars.
    Light piano and soft brushed time, no snare: for the first hours of the day."""
    sr, bpm, bars = SR_MUSIC, 92, 16
    beat = 60 / bpm
    n = int(bars * 4 * beat * sr)
    keys = np.zeros(n)
    low = np.zeros(n)
    drums = np.zeros(n)
    lead = np.zeros(n)
    chords = [(48, 55, 59, 62, 64), (45, 52, 55, 60, 64), (50, 57, 60, 64, 65), (43, 53, 57, 59, 64)]
    roots = [36, 33, 38, 31]
    for bar in range(bars):
        chord = chords[bar % 4]
        start = bar * 4 * beat
        # Bouncy piano comping: 1, the "and" of 2, and 4.
        for hit, length, vel in ((0.0, 1.4, 0.42), (1.5, 0.9, 0.3), (3.0, 0.9, 0.28)):
            for i, note in enumerate(chord[1:]):
                pos = int((start + hit * beat + i * 0.008) * sr)
                place(keys, pos, piano(note, length * beat, sr, vel * RNG.uniform(0.85, 1.0)), circular=True)
        place(low, int(start * sr), bass(roots[bar % 4], 1.6 * beat, sr, 0.6), circular=True)
        place(low, int((start + 2 * beat) * sr), bass(roots[bar % 4] + 7, 1.4 * beat, sr, 0.45), circular=True)
        place(drums, int(start * sr), kick(sr) * 0.55, circular=True)
        place(drums, int((start + 2 * beat) * sr), kick(sr) * 0.4, circular=True)
        for e in range(8):
            place(drums, int((start + e * beat / 2) * sr), hat(sr) * (0.14 if e % 2 else 0.22) * RNG.uniform(0.7, 1.0), circular=True)
    # A light, singable melody: C major pentatonic, from bar 3.
    scale = [76, 79, 81, 84, 86, 88]
    for bar in range(2, bars, 2):
        start = bar * 4 * beat
        pos_beats = 0.0
        note_index = RNG.integers(1, 4)
        while pos_beats < 7.0:
            length = RNG.choice([0.5, 0.5, 1.0, 1.0, 1.5])
            if RNG.random() < 0.75:
                note = scale[int(np.clip(note_index, 0, len(scale) - 1))]
                place(lead, int((start + pos_beats * beat) * sr), epiano(note, length * beat * 0.9, sr, 0.3), circular=True)
            note_index += RNG.choice([-1, -1, 1, 1, 2, -2])
            pos_beats += length
    mix = keys * 0.5 + low * 0.45 + drums * 0.35 + lead * 0.45
    mix = band(mix, sr, 40, 7000)
    mix = reverb(mix, sr, 1.2, 0.18)
    mix += vinyl(n, sr, 3.0) * np.max(np.abs(mix)) * 0.6
    return mix, sr


def cafe_evening():
    """Original slow evening loop: Am9 - Fmaj9 - Cmaj7 - Em7, 68 BPM, 16 bars.
    Warm electric piano, soft kick, no hats: for evenings and rainy days."""
    sr, bpm, bars = SR_MUSIC, 68, 16
    beat = 60 / bpm
    n = int(bars * 4 * beat * sr)
    keys = np.zeros(n)
    low = np.zeros(n)
    drums = np.zeros(n)
    lead = np.zeros(n)
    chords = [(57, 60, 64, 67, 71), (53, 57, 60, 64, 67), (48, 55, 59, 64), (52, 55, 59, 62)]
    roots = [33, 29, 36, 28]
    for bar in range(bars):
        chord = chords[bar % 4]
        start = bar * 4 * beat
        # Long, slowly rolled chords.
        for i, note in enumerate(chord):
            place(keys, int((start + i * 0.05) * sr), epiano(note, 3.6 * beat, sr, 0.38 * RNG.uniform(0.85, 1.0)), circular=True)
        place(keys, int((start + 2.5 * beat) * sr), epiano(chord[-1], 1.2 * beat, sr, 0.22), circular=True)
        place(low, int(start * sr), bass(roots[bar % 4], 3.2 * beat, sr, 0.6), circular=True)
        place(drums, int(start * sr), kick(sr) * 0.5, circular=True)
        place(drums, int((start + 2.5 * beat) * sr), kick(sr) * 0.3, circular=True)
        place(drums, int((start + 2 * beat) * sr), snare(sr) * 0.18, circular=True)
    # Sparse melody in the second half, A minor pentatonic.
    scale = [69, 72, 74, 76, 79, 81]
    for bar in range(8, bars, 2):
        start = bar * 4 * beat
        pos_beats = 1.0
        note_index = RNG.integers(2, 5)
        while pos_beats < 7.0:
            length = RNG.choice([1.0, 1.5, 2.0])
            if RNG.random() < 0.7:
                note = scale[int(np.clip(note_index, 0, len(scale) - 1))]
                place(lead, int((start + pos_beats * beat) * sr), piano(note, length * beat, sr, 0.3), circular=True)
            note_index += RNG.choice([-1, -1, 1, 2, -2])
            pos_beats += length
    mix = keys * 0.6 + low * 0.5 + drums * 0.3 + lead * 0.45
    mix = band(mix, sr, 35, 4200)           # darker, softer tone
    mix = reverb(mix, sr, 2.0, 0.28)
    mix += vinyl(n, sr, 5.0) * np.max(np.abs(mix)) * 1.2
    return mix, sr


def memory_theme():
    """Original music-box piece for Suzanne's memories: Fmaj7 - Em7 - Dm7 - Csus2, 60 BPM, 8 bars."""
    sr, bpm, bars = SR_MUSIC, 60, 8
    beat = 60 / bpm
    n = int(bars * 4 * beat * sr)
    box = np.zeros(n)
    pad = np.zeros(n)
    chords = [(53, 57, 60, 64), (52, 55, 59, 62), (50, 53, 57, 60), (48, 50, 55, 60)]
    tune = [[76, 74, 72, 69], [74, 72, 71, 67], [72, 69, 72, 74], [72, 67, 0, 0]]
    for bar in range(bars):
        chord = chords[bar % 4]
        start = bar * 4 * beat
        for i, note in enumerate(chord):
            place(pad, int((start + i * 0.08) * sr), epiano(note - 12, 3.9 * beat, sr, 0.25), circular=True)
        for b, note in enumerate(tune[bar % 4]):
            if note:
                lift = 12 if bar >= 4 and b % 2 == 0 else 0
                place(box, int((start + b * beat + RNG.uniform(0, 0.012)) * sr), bell(midi(note + lift), 2.0, sr, length=0.9) * 0.4, circular=True)
        for e in (0.5, 1.5, 2.5, 3.5):
            place(box, int((start + e * beat) * sr), bell(midi(chord[int(e) % len(chord)] + 24), 1.2, sr, length=0.5) * 0.14, circular=True)
    mix = box * 0.7 + pad * 0.5
    mix = band(mix, sr, 60, 7500)
    mix = reverb(mix, sr, 3.0, 0.38)
    return mix, sr


# --- Ambience -----------------------------------------------------------------

def droplets(n, sr, per_second, lo, hi, loud=(0.05, 0.3)):
    out = np.zeros(n)
    for _ in range(int(n / sr * per_second)):
        length = RNG.integers(int(0.002 * sr), int(0.02 * sr))
        tick = RNG.standard_normal(length) * np.exp(-np.arange(length) / (length / 5)) * RNG.uniform(*loud)
        place(out, RNG.integers(0, n), tick, circular=True)
    return band(out, sr, lo, hi)


def slow_wobble(n, sr, cycles, depth):
    """Amplitude modulation with a whole number of cycles over the loop (seamless)."""
    t = np.arange(n) / n
    wobble = np.zeros(n)
    for k in cycles:
        wobble += np.sin(2 * np.pi * k * t + RNG.uniform(0, 6))
    return 1 + depth * wobble / len(cycles)


def rain_light():
    sr, n = SR_AMB, int(30 * SR_AMB)
    wash = colored_noise(n, sr, "pink", 400, 7000) * slow_wobble(n, sr, (2, 5, 9), 0.18)
    patter = droplets(n, sr, 260, 1500, 8000, (0.05, 0.25))
    glass = droplets(n, sr, 18, 2500, 6000, (0.2, 0.5))   # drops on the window
    return wash * 0.6 + patter * 1.2 + glass * 0.9, sr


def rain_heavy():
    sr, n = SR_AMB, int(30 * SR_AMB)
    wash = colored_noise(n, sr, "pink", 150, 9000) * slow_wobble(n, sr, (1, 3, 7), 0.3)
    roar = colored_noise(n, sr, "brown", 40, 600) * slow_wobble(n, sr, (2, 4), 0.35)
    patter = droplets(n, sr, 700, 1000, 9000, (0.08, 0.3))
    return wash * 0.8 + roar * 0.5 + patter * 1.1, sr


def cafe_murmur():
    """Distant, wordless chatter and the odd cup clink (no real voices)."""
    sr, n = SR_AMB, int(40 * SR_AMB)
    t = np.arange(n) / sr
    murmur = np.zeros(n)
    for voice in range(5):
        base = colored_noise(n, sr, "pink", 250 + voice * 40, 2200 - voice * 150)
        # Syllable-like envelope: smoothed random gates at 3-6 Hz, with pauses.
        rate = RNG.uniform(3, 6)
        steps = int(40 * rate)
        gates = (RNG.random(steps) > 0.35).astype(float) * RNG.uniform(0.4, 1.0, steps)
        phrase = (RNG.random(steps // 12 + 1) > 0.3).repeat(12)[:steps]
        envelope = np.interp(np.arange(n) / n * steps, np.arange(steps), gates * phrase, period=steps)
        envelope = band(envelope, sr, 0, 12)
        murmur += base * np.clip(envelope, 0, None) * RNG.uniform(0.5, 1.0)
    room = colored_noise(n, sr, "brown", 60, 400) * 0.15
    clinks = np.zeros(n)
    for _ in range(9):
        clink = bell(RNG.uniform(2400, 3600), 0.4, sr, ((1, 1.0, 1.0), (1.48, 0.6, 0.7), (2.7, 0.3, 0.4)), 0.12)
        place(clinks, RNG.integers(0, n), clink * RNG.uniform(0.15, 0.35), circular=True)
    return band(murmur, sr, 200, 3000) * 0.8 + room + clinks, sr


# --- Sound effects ------------------------------------------------------------

def sfx_ui_click():
    t = t_axis(0.05, SR_SFX)
    tone = np.sin(2 * np.pi * 1500 * t) * decay(t, 0.006) + 0.6 * np.sin(2 * np.pi * 750 * t) * decay(t, 0.012)
    return tone * attack(t, 0.001)


def sfx_ui_hover():
    t = t_axis(0.03, SR_SFX)
    return np.sin(2 * np.pi * 2400 * t) * decay(t, 0.005) * attack(t, 0.001)


def sfx_chime(notes, gap=0.09):
    out = np.zeros(int(0.9 * SR_SFX))
    for i, note in enumerate(notes):
        place(out, int(i * gap * SR_SFX), bell(midi(note), 0.8, SR_SFX, length=0.35) * (1 - i * 0.15))
    return out


def sfx_doorbell():
    out = np.zeros(int(2.0 * SR_SFX))
    partials = ((1, 1.0, 1.0), (1.51, 0.5, 0.8), (2.02, 0.4, 0.6), (2.78, 0.3, 0.4), (3.43, 0.15, 0.3))
    for when, f, amp in ((0.0, 1320, 1.0), (0.16, 1395, 0.8), (0.38, 1320, 0.5), (0.6, 1395, 0.3)):
        place(out, int(when * SR_SFX), bell(f, 1.4, SR_SFX, partials, 0.7) * amp)
    return band(out, SR_SFX, 300, 9000)


def sfx_coffee_machine():
    sr, dur = SR_SFX, 2.2
    t = t_axis(dur, sr)
    n = len(t)
    hum = (np.sin(2 * np.pi * 52 * t) + 0.5 * np.sin(2 * np.pi * 104 * t) + 0.2 * np.sin(2 * np.pi * 156 * t)) * 0.25
    gurgle = colored_noise(n, sr, "pink", 300, 1400) * (0.5 + 0.5 * np.abs(np.sin(2 * np.pi * 7 * t + np.sin(2 * np.pi * 1.3 * t) * 3)))
    hiss = colored_noise(n, sr, "white", 3000, 8000) * 0.1
    env = attack(t, 0.15) * np.clip((dur - t) / 0.3, 0, 1)
    return (hum + gurgle * 0.7 + hiss) * env


def sfx_grinder():
    sr, dur = SR_SFX, 1.3
    t = t_axis(dur, sr)
    motor_freq = 115 + 15 * attack(t, 0.2)
    phase = np.cumsum(motor_freq) / sr
    saw = 2 * (phase % 1.0) - 1
    motor = band(saw, sr, 80, 2500) * 0.5
    # Beans crunching: noise that randomly switches between loud and soft.
    gate = (RNG.random(len(t)) > 0.97).cumsum() % 2
    crunch = colored_noise(len(t), sr, "white", 1500, 7000) * (0.4 + 0.6 * gate)
    crunch = band(crunch, sr, 1500, 7000)
    env = attack(t, 0.08) * np.clip((dur - t) / 0.2, 0, 1)
    return (motor + crunch * 0.35) * env


def sfx_steam():
    sr, dur = SR_SFX, 1.7
    t = t_axis(dur, sr)
    hiss = colored_noise(len(t), sr, "white", 2500, 11000)
    whistle = np.sin(2 * np.pi * (3100 + 120 * np.sin(2 * np.pi * 5 * t)) * t) * 0.12
    env = attack(t, 0.12) * np.clip((dur - t) / 0.4, 0, 1)
    return (hiss * 0.8 + whistle) * env


def sfx_pour():
    sr, dur = SR_SFX, 1.1
    t = t_axis(dur, sr)
    stream = colored_noise(len(t), sr, "pink", 300, 3000)
    bubbles = np.zeros(len(t))
    for _ in range(40):
        start = RNG.uniform(0, dur - 0.05)
        f = 500 + 700 * start / dur + RNG.uniform(-80, 80)   # pitch rises as the cup fills
        bt = t_axis(0.04, sr)
        place(bubbles, int(start * sr), np.sin(2 * np.pi * f * (1 + 2 * bt) * bt) * decay(bt, 0.012) * RNG.uniform(0.2, 0.5))
    env = attack(t, 0.05) * np.clip((dur - t) / 0.2, 0, 1)
    return (stream * 0.5 + bubbles) * env


def sfx_ceramic(freqs, thump_freq):
    t = t_axis(0.45, SR_SFX)
    out = sum(np.sin(2 * np.pi * f * t + RNG.uniform(0, 6)) * decay(t, d) * a for f, d, a in freqs)
    out += np.sin(2 * np.pi * thump_freq * t) * decay(t, 0.02) * 0.8
    return out * attack(t, 0.001)


def sfx_coins():
    out = np.zeros(int(0.8 * SR_SFX))
    for i in range(4):
        f = RNG.uniform(3000, 4200)
        ting = bell(f, 0.5, SR_SFX, ((1, 1.0, 1.0), (1.34, 0.6, 0.8), (2.1, 0.4, 0.5)), 0.15)
        place(out, int((i * 0.06 + RNG.uniform(0, 0.02)) * SR_SFX), ting * (1 - i * 0.15))
    return out


def sfx_oven():
    return bell(1760, 1.4, SR_SFX, ((1, 1.0, 1.0), (2.0, 0.3, 0.6), (3.0, 0.1, 0.4)), 0.6)


def sfx_ice():
    out = np.zeros(int(0.7 * SR_SFX))
    for i in range(6):
        f = RNG.uniform(3500, 6500)
        clink = bell(f, 0.2, SR_SFX, ((1, 1.0, 1.0), (1.7, 0.5, 0.6)), 0.05)
        place(out, int((i * 0.07 + RNG.uniform(0, 0.03)) * SR_SFX), clink * RNG.uniform(0.4, 1.0))
    return out


def sfx_thunder():
    sr, dur = SR_AMB, 7.0
    t = t_axis(dur, sr)
    n = len(t)
    rumble = colored_noise(n, sr, "brown", 25, 260)
    swells = 0.5 + 0.5 * band(RNG.standard_normal(n), sr, 0, 3)
    swells /= np.max(np.abs(swells)) or 1
    crack = colored_noise(n, sr, "white", 300, 5000) * decay(t, 0.15) * 0.5
    env = attack(t, 0.05) * decay(t, 2.4)
    return (rumble * (0.6 + 0.4 * swells) + crack) * env, sr


def sfx_cat_mrrp():
    """A sleepy cat's trill: a voiced chirp rising in pitch, with a fast flutter."""
    t = t_axis(0.42, SR_SFX)
    f0 = 330 + 170 * np.minimum(t / 0.22, 1.0) - 60 * np.maximum(t - 0.25, 0) / 0.17
    phase = 2 * np.pi * np.cumsum(f0) / SR_SFX
    voice = sum(np.sin(k * phase) / k ** 1.3 for k in range(1, 9))
    voice = band(voice, SR_SFX, 300, 3200)
    flutter = 0.65 + 0.35 * np.sin(2 * np.pi * 26 * t)
    return voice * flutter * attack(t, 0.04) * decay(t, 0.3)


def sfx_chat_pop():
    t = t_axis(0.14, SR_SFX)
    f = 600 + 400 * t / 0.14
    return np.sin(2 * np.pi * np.cumsum(f) / SR_SFX) * decay(t, 0.05) * attack(t, 0.003)


def main():
    print("Writing audio to", OUT)
    write_wav("sfx/ui_click.wav", sfx_ui_click(), SR_SFX, peak=0.35)
    write_wav("sfx/ui_hover.wav", sfx_ui_hover(), SR_SFX, peak=0.12)
    write_wav("sfx/ui_open.wav", sfx_chime([76, 83]), SR_SFX, peak=0.35)
    write_wav("sfx/ui_close.wav", sfx_chime([83, 76]), SR_SFX, peak=0.28)
    write_wav("sfx/doorbell.wav", sfx_doorbell(), SR_SFX, peak=0.55)
    write_wav("sfx/coffee_machine.wav", sfx_coffee_machine(), SR_SFX, peak=0.5)
    write_wav("sfx/grinder.wav", sfx_grinder(), SR_SFX, peak=0.45)
    write_wav("sfx/steam.wav", sfx_steam(), SR_SFX, peak=0.4)
    write_wav("sfx/pour.wav", sfx_pour(), SR_SFX, peak=0.5)
    write_wav("sfx/cup_place.wav", sfx_ceramic([(2200, 0.09, 1.0), (3450, 0.06, 0.6), (5100, 0.04, 0.3)], 190), SR_SFX, peak=0.5)
    write_wav("sfx/plate_place.wav", sfx_ceramic([(1500, 0.12, 1.0), (2350, 0.08, 0.6), (3900, 0.05, 0.3)], 140), SR_SFX, peak=0.5)
    write_wav("sfx/coins.wav", sfx_coins(), SR_SFX, peak=0.45)
    write_wav("sfx/oven.wav", sfx_oven(), SR_SFX, peak=0.4)
    write_wav("sfx/ice.wav", sfx_ice(), SR_SFX, peak=0.45)
    write_wav("sfx/chat_pop.wav", sfx_chat_pop(), SR_SFX, peak=0.3)
    write_wav("sfx/story_chime.wav", sfx_chime([72, 76, 79, 84], 0.12), SR_SFX, peak=0.35)
    thunder, sr = sfx_thunder()
    write_wav("sfx/thunder.wav", thunder, sr, peak=0.8)
    for name, maker in (("music/cafe_lofi.wav", cafe_lofi), ("music/menu_piano.wav", menu_piano)):
        data, sr = maker()
        write_wav(name, data, sr, loop=True, peak=0.75)
    for name, maker in (("ambience/rain_light.wav", rain_light), ("ambience/rain_heavy.wav", rain_heavy), ("ambience/cafe_murmur.wav", cafe_murmur)):
        data, sr = maker()
        write_wav(name, data, sr, loop=True, peak=0.6)
    # Added later (Milestone 8). Kept last so the files above never change.
    write_wav("sfx/cat_mrrp.wav", sfx_cat_mrrp(), SR_SFX, peak=0.4)
    for name, maker in (("music/cafe_morning.wav", cafe_morning), ("music/cafe_evening.wav", cafe_evening), ("music/memory_theme.wav", memory_theme)):
        data, sr = maker()
        write_wav(name, data, sr, loop=True, peak=0.7)


if __name__ == "__main__":
    main()
