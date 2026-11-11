#!/usr/bin/env python3
"""Génère les SpriteFrames des personnages Kenney (8 directions).

Usage : python3 tools/make_sprite_frames.py
Animations nommées <état>_<secteur>, secteur 0 = droite puis sens horaire.
Kenney numérote à partir de haut-droite : index Kenney = (secteur + 1) % 8.
"""
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
# état : (nom Kenney, nombre d'images, boucle, images/s)
STATES = {"idle": ("Idle", 1, True, 5.0), "run": ("Run", 10, True, 15.0), "pickup": ("Pickup", 10, False, 20.0)}


def make(folder: str, prefix: str) -> None:
    ext, anims, n = [], [], 0
    for state, (kenney, count, loop, fps) in STATES.items():
        for sector in range(8):
            frames = []
            for i in range(count):
                n += 1
                path = f"res://assets/kenney/characters/{folder}/{prefix}_{(sector + 1) % 8}_{kenney}{i}.png"
                assert (ROOT / path[6:]).exists(), path
                ext.append(f'[ext_resource type="Texture2D" path="{path}" id="{n}"]')
                frames.append('{\n"duration": 1.0,\n"texture": ExtResource("%d")\n}' % n)
            anims.append('{\n"frames": [%s],\n"loop": %s,\n"name": &"%s_%d",\n"speed": %s\n}'
                         % (", ".join(frames), str(loop).lower(), state, sector, fps))
    out = '[gd_resource type="SpriteFrames" load_steps=%d format=3]\n\n%s\n\n[resource]\nanimations = [%s]\n' % (
        n + 1, "\n".join(ext), ", ".join(anims))
    (ROOT / f"assets/{folder}_frames.tres").write_text(out)


make("male", "Male")
make("human", "Human")
