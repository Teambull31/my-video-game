#!/usr/bin/env python3
"""Synthétise les bruitages du jeu (originaux, domaine public) en WAV 16 bits.

Usage : python3 tools/make_sounds.py  ->  assets/sounds/<nom>.wav
"""
import math
import random
import struct
import wave
from pathlib import Path

RATE = 22050
OUT = Path(__file__).resolve().parent.parent / "assets" / "sounds"
rng = random.Random(1)


def env(t: float, attack: float, decay: float) -> float:
    """Enveloppe : montée linéaire puis décroissance exponentielle."""
    return min(1.0, t / attack) * math.exp(-t / decay) if attack > 0 else math.exp(-t / decay)


def render(duration: float, voice) -> list:
    return [voice(i / RATE) for i in range(int(duration * RATE))]


def tone(freq: float, t: float) -> float:
    return math.sin(2 * math.pi * freq * t)


def noise() -> float:
    return rng.uniform(-1.0, 1.0)


SOUNDS = {
    # Coup porté : choc sourd et souffle bref.
    "hit": (0.25, lambda t: env(t, 0.002, 0.05) * (0.6 * tone(110 * (1 - t), t) + 0.4 * noise())),
    # Hache dans le bois : claquement creux.
    "chop": (0.2, lambda t: env(t, 0.001, 0.035) * (0.7 * tone(320 - 600 * t, t) + 0.3 * noise())),
    # Pioche sur la pierre : tintement sec.
    "stone": (0.2, lambda t: env(t, 0.001, 0.03) * (0.5 * tone(1400, t) + 0.3 * tone(2100, t) + 0.2 * noise())),
    # Pièces : deux notes claires.
    "coin": (0.35, lambda t: env(t, 0.002, 0.12) * (tone(1320, t) if t < 0.08 else tone(1760, t))),
    # Sort : glissando montant scintillant.
    "spell": (0.5, lambda t: env(t, 0.03, 0.25) * (0.6 * tone(400 + 1200 * t, t) + 0.3 * tone(800 + 2400 * t, t))),
    # Construction : coup de maillet grave.
    "build": (0.3, lambda t: env(t, 0.002, 0.07) * (0.8 * tone(90, t) + 0.2 * noise())),
    # Joueur blessé : grognement grave descendant.
    "hurt": (0.3, lambda t: env(t, 0.005, 0.09) * (0.7 * tone(220 - 300 * t, t) + 0.3 * noise())),
}

if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    for name, (duration, voice) in SOUNDS.items():
        samples = render(duration, voice)
        peak = max(abs(s) for s in samples) or 1.0
        with wave.open(str(OUT / f"{name}.wav"), "wb") as out:
            out.setnchannels(1)
            out.setsampwidth(2)
            out.setframerate(RATE)
            out.writeframes(b"".join(struct.pack("<h", int(s / peak * 0.8 * 32767)) for s in samples))
        print(f"{name}.wav")
    (OUT / "LICENSE.md").write_text("Bruitages synthétisés par tools/make_sounds.py pour ce projet. Domaine public (CC0).\n")
