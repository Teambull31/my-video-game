#!/usr/bin/env python3
"""Génère les SpriteFrames de la créature rendue par tools/render_assets.py.

Usage : python3 tools/make_creature_frames.py [dossier]
dossier : creature (défaut) ou sprout ; écrit assets/<dossier>_frames.tres.
Mêmes noms d'animation que les personnages : <état>_<secteur>.
"""
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
FOLDER = sys.argv[1] if len(sys.argv) > 1 else "creature"
# état : (boucle, durée du cycle en s) ; le nombre d'images vient des fichiers rendus
# (8 par pas pour le héros et les villageois, 4 pour les créatures).
STATES = {"idle": (True, 0.2), "run": (True, 0.4), "pickup": (False, 1.0 / 3.0)}

ext, anims, n = [], [], 0
for state, (loop, cycle) in STATES.items():
    for sector in range(8):
        count = len(list((ROOT / f"assets/generated/{FOLDER}").glob(f"{state}_{sector}_*.png")))
        assert count > 0, (state, sector)
        fps = round(count / cycle, 2)
        frames = []
        for i in range(count):
            n += 1
            path = f"res://assets/generated/{FOLDER}/{state}_{sector}_{i}.png"
            assert (ROOT / path[6:]).exists(), path
            ext.append(f'[ext_resource type="Texture2D" path="{path}" id="{n}"]')
            frames.append('{\n"duration": 1.0,\n"texture": ExtResource("%d")\n}' % n)
        anims.append('{\n"frames": [%s],\n"loop": %s,\n"name": &"%s_%d",\n"speed": %s\n}'
                     % (", ".join(frames), str(loop).lower(), state, sector, fps))
(ROOT / f"assets/{FOLDER}_frames.tres").write_text(
    '[gd_resource type="SpriteFrames" load_steps=%d format=3]\n\n%s\n\n[resource]\nanimations = [%s]\n'
    % (n + 1, "\n".join(ext), ", ".join(anims)))
print(f"{n} images")
