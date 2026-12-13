"""Convert every WAV in assets/audio to an OGG Vorbis file next to it.

AudioManager prefers .ogg over .wav, so the game (and especially the web build,
whose browser audio path doesn't play Godot 4.4's QOA-compressed WAVs) uses
these. The WAVs stay as the sources from tools/make_audio.py and are left out
of the exports. All loops in these files cover the whole file, which is what
AudioManager sets for looping OGG streams.

    pip install soundfile
    python tools/wav_to_ogg.py
"""
import pathlib

import soundfile as sf

ROOT = pathlib.Path(__file__).resolve().parent.parent / "assets" / "audio"
# libsndfile Vorbis: 0.0 is the best quality, 1.0 the smallest file.
COMPRESSION = 0.4

for wav in sorted(ROOT.rglob("*.wav")):
    data, rate = sf.read(wav, always_2d=False)
    ogg = wav.with_suffix(".ogg")
    channels = 1 if data.ndim == 1 else data.shape[1]
    with sf.SoundFile(ogg, "w", rate, channels, format="OGG", subtype="VORBIS",
                      compression_level=COMPRESSION) as out:
        # libsndfile's Vorbis writer can crash on one huge write; feed it in blocks.
        for start in range(0, len(data), 16384):
            out.write(data[start:start + 16384])
    print(f"{wav.relative_to(ROOT)}: {wav.stat().st_size // 1024} KB -> {ogg.stat().st_size // 1024} KB")
