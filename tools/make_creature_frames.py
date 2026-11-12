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
# état : (nombre d'images, boucle, images/s)
STATES = {"idle": (1, True, 5.0), "run": (4, True, 10.0), "pickup": (4, False, 12.0)}

ext, anims, n = [], [], 0
for state, (count, loop, fps) in STATES.items():
    for sector in range(8):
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
