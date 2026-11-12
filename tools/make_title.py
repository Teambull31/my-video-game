#!/usr/bin/env python3
"""Compose l'image du menu principal à partir des sprites rendus par Blender.

Usage : python3 tools/make_title.py  ->  assets/generated/title.png (1152 x 648)
"""
from pathlib import Path

from PIL import Image, ImageFilter

ROOT = Path(__file__).resolve().parent.parent / "assets" / "generated"
W, H = 1152, 648
# Toile de travail en 16:9, réduite à la fin.
CW, CH = 2016, 1134


def sprite(name: str) -> Image.Image:
    return Image.open(ROOT / f"{name}.png").convert("RGBA")


def main() -> None:
    image = Image.new("RGBA", (CW, CH), (34, 52, 30, 255))
    grass = [sprite(f"grass_{i}") for i in range(4)]
    tiles = {"path": sprite("path"), "water": sprite("water"), "dirt": sprite("dirt_0")}
    # Petite île de 7 x 7 cases, vue isométrique, centrée.
    layout = {(3, 1): "path", (3, 2): "path", (3, 3): "path", (3, 4): "path", (4, 4): "path", (5, 4): "path",
              (0, 5): "water", (0, 6): "water", (1, 6): "water", (6, 0): "dirt", (6, 1): "dirt"}
    objects = {(2, 2): "house", (4, 2): "house", (4, 5): "merchant", (1, 0): "tree", (0, 3): "tree", (6, 3): "tree",
               (5, 6): "tree", (6, 1): "rock", (2, 5): "field", (3, 5): "hero/idle_3_0", (4, 3): "villager/run_6_1",
               (1, 4): "sprout/idle_2_0", (5, 1): "chest"}

    def place(img: Image.Image, x: int, y: int) -> None:
        image.alpha_composite(img, (CW // 2 - 128 + (x - y) * 128, (x + y) * 64 - 150))

    for y in range(7):
        for x in range(7):
            place(tiles.get(layout.get((x, y), ""), grass[(x * 7 + y * 3) % 4]), x, y)
    for (x, y) in sorted(objects, key=lambda cell: cell[0] + cell[1]):
        place(sprite(objects[(x, y)]), x, y)
    image = image.resize((W, H), Image.LANCZOS)
    # Bords adoucis : vignette sombre.
    shade = Image.new("L", (W, H), 0)
    inner = Image.new("L", (W - 160, H - 120), 255)
    shade.paste(inner, (80, 60))
    shade = shade.filter(ImageFilter.GaussianBlur(70))
    dark = Image.new("RGBA", (W, H), (12, 18, 12, 255))
    image = Image.composite(image, dark, shade)
    image.convert("RGB").save(ROOT / "title.png")
    print("title.png")


if __name__ == "__main__":
    main()
