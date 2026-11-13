#!/usr/bin/env python3
"""Colle des images de même taille côte à côte (animation de particules).

Usage : python3 tools/make_strip.py sortie.png image_0.png image_1.png ...
"""
import sys

from PIL import Image

frames = [Image.open(path).convert("RGBA") for path in sys.argv[2:]]
assert frames and all(f.size == frames[0].size for f in frames), "images absentes ou de tailles différentes"
strip = Image.new("RGBA", (frames[0].width * len(frames), frames[0].height))
for i, frame in enumerate(frames):
    strip.paste(frame, (i * frame.width, 0))
strip.save(sys.argv[1])
print(f"{len(frames)} images -> {sys.argv[1]}")
