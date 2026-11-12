#!/usr/bin/env python3
"""Compose et synthétise la musique d'ambiance (originale, domaine public).

Usage : python3 tools/make_music.py  ->  assets/sounds/ambient.wav
Boucle de 8 mesures : nappe d'accords, basse, mélodie pentatonique au
hasard (graine fixe), écho léger. Les fins de boucle retombent sur le début.
"""
import math
import random
import struct
import wave
from pathlib import Path

RATE = 22050
BPM = 76
BEAT = 60.0 / BPM
OUT = Path(__file__).resolve().parent.parent / "assets" / "sounds" / "ambient.wav"

# Accords (demi-tons au-dessus de do 3) : do, la mineur, fa, sol, deux fois.
CHORDS = [[0, 4, 7], [-3, 0, 4], [-7, -3, 0], [-5, -1, 2]] * 2
PENTATONIC = [0, 2, 4, 7, 9, 12, 14, 16]


def freq(semitones: float, base: float = 130.81) -> float:
    return base * 2 ** (semitones / 12.0)


def main() -> None:
    rng = random.Random(7)
    bars = len(CHORDS)
    length = int(bars * 4 * BEAT * RATE)
    mix = [0.0] * length

    def add_note(start: float, duration: float, hz: float, gain: float, attack: float, decay: float, harmonics: float) -> None:
        first = int(start * RATE)
        for i in range(int(duration * RATE)):
            t = i / RATE
            envelope = min(1.0, t / attack) * math.exp(-t / decay)
            # Fin adoucie : pas de clic.
            envelope *= min(1.0, (duration - t) / 0.05)
            value = math.sin(2 * math.pi * hz * t) + harmonics * math.sin(4 * math.pi * hz * t)
            mix[(first + i) % length] += gain * envelope * value

    for bar, chord in enumerate(CHORDS):
        start = bar * 4 * BEAT
        for note in chord:
            add_note(start, 4 * BEAT, freq(note + 12), 0.12, 0.6, 6.0, 0.15)
        add_note(start, 2 * BEAT, freq(chord[0] - 12), 0.22, 0.02, 1.2, 0.3)
        add_note(start + 2 * BEAT, 2 * BEAT, freq(chord[0] - 5), 0.18, 0.02, 1.2, 0.3)
        # Mélodie : croches pointées, notes de la gamme proches de l'accord.
        step = rng.randrange(len(PENTATONIC))
        for eighth in range(8):
            if rng.random() < 0.35:
                continue
            step = max(0, min(len(PENTATONIC) - 1, step + rng.choice((-2, -1, 1, 2))))
            add_note(start + eighth * BEAT / 2, BEAT, freq(PENTATONIC[step] + 24), 0.16, 0.005, 0.45, 0.25)

    # Écho : 3/8 de temps plus tard, bouclé.
    delay = int(BEAT * 0.75 * RATE)
    echoed = [mix[i] + 0.3 * mix[(i - delay) % length] for i in range(length)]
    peak = max(abs(s) for s in echoed) or 1.0
    OUT.parent.mkdir(parents=True, exist_ok=True)
    with wave.open(str(OUT), "wb") as out:
        out.setnchannels(1)
        out.setsampwidth(2)
        out.setframerate(RATE)
        out.writeframes(b"".join(struct.pack("<h", int(s / peak * 0.7 * 32767)) for s in echoed))
    print(f"ambient.wav : {length / RATE:.1f} s")


if __name__ == "__main__":
    main()
