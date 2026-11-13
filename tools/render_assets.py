"""Modélise des décors originaux et les rend en sprites isométriques.

Usage : blender -b --python tools/render_assets.py [-- nom ...]
Sans nom, rend tout. Sortie : assets/generated/<nom>.png (256x512, fond
transparent), au même cadrage que les tuiles du jeu : centre de la case au
pixel (128, 437), case de 256x128 pixels.
"""
import math
import random
import sys
from pathlib import Path

import bpy
from mathutils import Matrix, Vector

OUT = Path(__file__).resolve().parent.parent / "assets" / "generated"
WIDTH, HEIGHT = 256, 512
# Pixel du centre de la case, mesuré depuis le centre de l'image.
ORIGIN_BELOW_CENTER = 437 - HEIGHT // 2


def reset() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 128
    # Débruitage : grain du bois et ombres douces sans tacher.
    scene.cycles.use_denoising = True
    scene.render.film_transparent = True
    scene.render.resolution_x, scene.render.resolution_y = WIDTH, HEIGHT
    scene.render.resolution_percentage = 100
    scene.view_settings.view_transform = "Standard"

    # Isométrique 2:1 : caméra orthographique inclinée de 30° sur l'horizon.
    camera = bpy.data.objects.new("Camera", bpy.data.cameras.new("Camera"))
    camera.data.type = "ORTHO"
    # La diagonale d'une case (racine de 2) occupe la largeur de l'image.
    camera.data.ortho_scale = math.sqrt(2.0) * HEIGHT / WIDTH
    camera.data.shift_y = ORIGIN_BELOW_CENTER / HEIGHT
    camera.rotation_euler = (math.radians(60.0), 0.0, math.radians(45.0))
    camera.location = camera.rotation_euler.to_matrix() @ Vector((0.0, 0.0, 20.0))
    scene.collection.objects.link(camera)
    scene.camera = camera

    sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN"))
    sun.data.energy = 1.9
    sun.data.angle = math.radians(8.0)
    sun.rotation_euler = (math.radians(50.0), 0.0, math.radians(-20.0))
    scene.collection.objects.link(sun)
    # Appoint froid, de l'autre côté : les faces à l'ombre gardent leur détail.
    fill = bpy.data.objects.new("Fill", bpy.data.lights.new("Fill", "SUN"))
    fill.data.energy = 0.45
    fill.data.color = (0.8, 0.88, 1.0)
    fill.rotation_euler = (math.radians(60.0), 0.0, math.radians(160.0))
    scene.collection.objects.link(fill)

    world = bpy.data.worlds.new("World")
    world.use_nodes = True
    background = world.node_tree.nodes["Background"]
    background.inputs["Color"].default_value = (0.8, 0.85, 1.0, 1.0)
    background.inputs["Strength"].default_value = 0.3
    scene.world = world


def material(name: str, color: tuple, roughness: float = 0.9) -> bpy.types.Material:
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Roughness"].default_value = roughness
    return mat


def noisy_material(name: str, dark: tuple, light: tuple, scale: float, seed: float) -> bpy.types.Material:
    """Couleur mouchetée entre deux teintes, pour les sols."""
    mat = material(name, dark)
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    noise = nodes.new("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = scale
    noise.inputs["Detail"].default_value = 6.0
    coords = nodes.new("ShaderNodeTexCoord")
    mapping = nodes.new("ShaderNodeMapping")
    mapping.inputs["Location"].default_value = (seed, seed * 2.0, 0.0)
    ramp = nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = 0.35
    ramp.color_ramp.elements[0].color = (*dark, 1.0)
    ramp.color_ramp.elements[1].position = 0.7
    ramp.color_ramp.elements[1].color = (*light, 1.0)
    links.new(coords.outputs["Object"], mapping.inputs["Vector"])
    links.new(mapping.outputs["Vector"], noise.inputs["Vector"])
    links.new(noise.outputs["Fac"], ramp.inputs["Fac"])
    links.new(ramp.outputs["Color"], nodes["Principled BSDF"].inputs["Base Color"])
    return mat


def wood(name: str, dark: tuple, light: tuple, scale: float = 22.0) -> bpy.types.Material:
    """Bois veiné : bandes déformées entre deux teintes, relief léger du fil."""
    mat = material(name, dark, 0.75)
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    coords = nodes.new("ShaderNodeTexCoord")
    wave = nodes.new("ShaderNodeTexWave")
    # Fil du bois le long de x : les bandes varient selon y.
    wave.bands_direction = "Y"
    wave.inputs["Scale"].default_value = scale
    wave.inputs["Distortion"].default_value = 2.5
    wave.inputs["Detail"].default_value = 2.0
    ramp = nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = 0.25
    ramp.color_ramp.elements[1].position = 0.9
    ramp.color_ramp.elements[0].color = (*dark, 1.0)
    ramp.color_ramp.elements[1].color = (*light, 1.0)
    bump = nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = 0.15
    bsdf = nodes["Principled BSDF"]
    links.new(coords.outputs["Object"], wave.inputs["Vector"])
    links.new(wave.outputs["Fac"], ramp.inputs["Fac"])
    links.new(ramp.outputs["Color"], bsdf.inputs["Base Color"])
    links.new(wave.outputs["Fac"], bump.inputs["Height"])
    links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])
    return mat


def fabric(name: str, dark: tuple, light: tuple) -> bpy.types.Material:
    """Tissu : moucheture fine, mat, reflet velouté."""
    mat = noisy_material(name, dark, light, 140.0, 4.0)
    bsdf = mat.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Roughness"].default_value = 1.0
    bsdf.inputs["Sheen Weight"].default_value = 0.5
    return mat


def bevel(obj: bpy.types.Object, width: float, segments: int = 2) -> bpy.types.Object:
    """Applique l'échelle puis arrondit les arêtes : les coins captent la lumière."""
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    obj.select_set(False)
    modifier = obj.modifiers.new("Bevel", "BEVEL")
    modifier.width, modifier.segments = width, segments
    return obj


def add(obj: bpy.types.Object, mat: bpy.types.Material) -> bpy.types.Object:
    obj.data.materials.append(mat)
    return obj


def blob(location: tuple, scale: tuple, mat: bpy.types.Material, rng: random.Random, jitter: float) -> None:
    """Icosphère bosselée à facettes : feuillage ou rocher."""
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, location=location)
    obj = add(bpy.context.object, mat)
    obj.scale = scale
    for vertex in obj.data.vertices:
        vertex.co *= 1.0 + rng.uniform(-jitter, jitter)


def slab(mat: bpy.types.Material, side: tuple) -> None:
    """Dalle d'une case : dessus à z = 0, tranche de terre visible."""
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, 0.0, -0.035))
    top = add(bpy.context.object, mat)
    top.scale = (1.0, 1.0, 0.07)
    top.data.materials.append(material("Side", side))
    for polygon in top.data.polygons:
        if abs(polygon.normal.z) < 0.5:
            polygon.material_index = 1


def grass(seed: int) -> None:
    slab(noisy_material("Grass", (0.16, 0.36, 0.09), (0.36, 0.56, 0.16), 9.0, seed * 3.7), (0.33, 0.22, 0.12))
    rng = random.Random(seed)
    tufts = [material("Tuft", (0.2, 0.44, 0.1)), material("TuftLight", (0.34, 0.56, 0.16)), material("TuftDry", (0.48, 0.5, 0.2))]
    # Touffes : brins inclinés au hasard, trois teintes.
    for _ in range(18):
        cx, cy = rng.uniform(-0.42, 0.42), rng.uniform(-0.42, 0.42)
        shade = tufts[rng.choices((0, 1, 2), (5, 3, 1))[0]]
        for _ in range(3):
            height = rng.uniform(0.05, 0.1)
            bpy.ops.mesh.primitive_cone_add(vertices=4, radius1=0.012, radius2=0.0, depth=height,
                                            location=(cx + rng.uniform(-0.02, 0.02), cy + rng.uniform(-0.02, 0.02), height / 2.0))
            blade = add(bpy.context.object, shade)
            blade.rotation_euler = (rng.uniform(-0.4, 0.4), rng.uniform(-0.4, 0.4), 0.0)
    # Quelques fleurs sur une variante sur deux.
    if seed % 2 == 1:
        petals = [material("FlowerWhite", (0.95, 0.95, 0.9), 0.6), material("FlowerYellow", (1.0, 0.85, 0.2), 0.6)]
        for _ in range(5):
            bpy.ops.mesh.primitive_uv_sphere_add(segments=8, ring_count=6, location=(rng.uniform(-0.4, 0.4), rng.uniform(-0.4, 0.4), 0.05))
            flower = add(bpy.context.object, rng.choice(petals))
            flower.scale = (0.02, 0.02, 0.01)


def sand(seed: int) -> None:
    """Sable de rive : grain fin, rides laissées par l'eau, coquillages et galets."""
    mat = bumpy(noisy_material("Sand", (0.66, 0.56, 0.36), (0.84, 0.75, 0.52), 40.0, seed * 2.3), 6.0, 0.25)
    slab(mat, (0.5, 0.4, 0.24))
    rng = random.Random(100 + seed)
    pebble = material("SandPebble", (0.55, 0.53, 0.5))
    for _ in range(5):
        blob((rng.uniform(-0.4, 0.4), rng.uniform(-0.4, 0.4), 0.0), (rng.uniform(0.025, 0.05),) * 2 + (0.015,), pebble, rng, 0.15)
    shell = material("Shell", (0.95, 0.88, 0.8), 0.5)
    for _ in range(2 + seed):
        bpy.ops.mesh.primitive_cone_add(vertices=10, radius1=0.035, depth=0.02,
                                        location=(rng.uniform(-0.35, 0.35), rng.uniform(-0.35, 0.35), 0.01))
        smooth(add(bpy.context.object, shell)).scale = (1.0, 0.8, 1.0)
    reed = material("DryReed", (0.56, 0.5, 0.26))
    for _ in range(4):
        cx, cy = rng.uniform(-0.4, 0.4), rng.uniform(-0.4, 0.4)
        for _ in range(3):
            h = rng.uniform(0.05, 0.09)
            bpy.ops.mesh.primitive_cone_add(vertices=4, radius1=0.01, radius2=0.0, depth=h,
                                            location=(cx + rng.uniform(-0.02, 0.02), cy + rng.uniform(-0.02, 0.02), h / 2.0))
            add(bpy.context.object, reed).rotation_euler = (rng.uniform(-0.4, 0.4), rng.uniform(-0.4, 0.4), 0.0)


def path() -> None:
    slab(noisy_material("Path", (0.5, 0.4, 0.27), (0.68, 0.58, 0.42), 14.0, 1.0), (0.33, 0.22, 0.12))
    rng = random.Random(7)
    stone = material("Pebble", (0.62, 0.6, 0.56))
    for _ in range(9):
        blob((rng.uniform(-0.4, 0.4), rng.uniform(-0.4, 0.4), 0.0), (rng.uniform(0.04, 0.09),) * 2 + (0.02,), stone, rng, 0.15)


def dirt(seed: int) -> None:
    """Terre battue : moucheture, cailloux, quelques brins secs."""
    slab(noisy_material("Dirt", (0.3, 0.2, 0.11), (0.5, 0.37, 0.22), 11.0, seed * 5.1), (0.25, 0.16, 0.08))
    rng = random.Random(100 + seed)
    stone = noisy_material("DirtPebble", (0.38, 0.36, 0.34), (0.6, 0.58, 0.55), 30.0, 1.0)
    for _ in range(7):
        blob((rng.uniform(-0.42, 0.42), rng.uniform(-0.42, 0.42), 0.0), (rng.uniform(0.02, 0.05),) * 2 + (0.018,), stone, rng, 0.25)
    dry = material("DryBlade", (0.55, 0.5, 0.25))
    for _ in range(4):
        cx, cy = rng.uniform(-0.4, 0.4), rng.uniform(-0.4, 0.4)
        for _ in range(3):
            bpy.ops.mesh.primitive_cone_add(vertices=4, radius1=0.01, radius2=0.0, depth=0.06,
                                            location=(cx + rng.uniform(-0.02, 0.02), cy + rng.uniform(-0.02, 0.02), 0.03))
            add(bpy.context.object, dry).rotation_euler = (rng.uniform(-0.5, 0.5), rng.uniform(-0.5, 0.5), 0.0)


# Images de l'eau animée : les rides glissent sur un petit cercle et reviennent au départ.
WATER_FRAMES = 4


def water(frame: int = 0) -> None:
    """Eau : surface lisse et brillante, ondulée par un relief de bruit."""
    mat = noisy_material("Water", (0.05, 0.24, 0.42), (0.16, 0.48, 0.66), 5.0, 2.0)
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    bsdf = nodes["Principled BSDF"]
    bsdf.inputs["Roughness"].default_value = 0.08
    ripples = nodes.new("ShaderNodeTexNoise")
    ripples.inputs["Scale"].default_value = 7.0
    coords = nodes.new("ShaderNodeTexCoord")
    drift = nodes.new("ShaderNodeMapping")
    turn = frame * math.tau / WATER_FRAMES
    drift.inputs["Location"].default_value = (0.12 * math.cos(turn), 0.12 * math.sin(turn), 0.0)
    # Rides étirées en travers : des vaguelettes plutôt que des taches.
    drift.inputs["Scale"].default_value = (1.0, 3.0, 1.0)
    links.new(coords.outputs["Object"], drift.inputs["Vector"])
    links.new(drift.outputs["Vector"], ripples.inputs["Vector"])
    # Les teintes de fond dérivent aussi, en sens inverse.
    for node in nodes:
        if node.bl_idname == "ShaderNodeMapping" and node is not drift:
            node.inputs["Location"].default_value[0] -= 0.08 * math.cos(turn)
            node.inputs["Location"].default_value[1] -= 0.08 * math.sin(turn)
    # Reflets : crêtes claires des rides ajoutées à la couleur.
    crests = nodes.new("ShaderNodeValToRGB")
    crests.color_ramp.elements[0].position, crests.color_ramp.elements[1].position = 0.55, 0.75
    glint = nodes.new("ShaderNodeMix")
    glint.data_type, glint.blend_type = "RGBA", "ADD"
    glint.inputs["Factor"].default_value = 0.3
    base_link = bsdf.inputs["Base Color"].links[0]
    links.new(base_link.from_socket, glint.inputs["A"])
    links.new(ripples.outputs["Fac"], crests.inputs["Fac"])
    links.new(crests.outputs["Color"], glint.inputs["B"])
    links.new(glint.outputs["Result"], bsdf.inputs["Base Color"])
    bump = nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = 0.7
    links.new(ripples.outputs["Fac"], bump.inputs["Height"])
    links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])
    slab(mat, (0.06, 0.22, 0.4))


def bumpy(mat: bpy.types.Material, scale: float, strength: float) -> bpy.types.Material:
    """Ajoute un relief de bruit au matériau : écorce, pierre, feuillage."""
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    noise = nodes.new("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = scale
    noise.inputs["Detail"].default_value = 8.0
    bump = nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = strength
    links.new(noise.outputs["Fac"], bump.inputs["Height"])
    links.new(bump.outputs["Normal"], nodes["Principled BSDF"].inputs["Normal"])
    return mat


def smooth(obj: bpy.types.Object) -> bpy.types.Object:
    for polygon in obj.data.polygons:
        polygon.use_smooth = True
    return obj


def tree() -> None:
    """Feuillu : tronc d'écorce, racines, branches, houppier de touffes de feuilles."""
    rng = random.Random(3)
    bark = bumpy(noisy_material("Trunk", (0.16, 0.1, 0.06), (0.34, 0.24, 0.15), 18.0, 2.0), 40.0, 0.4)
    bpy.ops.mesh.primitive_cone_add(vertices=12, radius1=0.1, radius2=0.055, depth=0.65, location=(0.0, 0.0, 0.325))
    smooth(add(bpy.context.object, bark))
    for k in range(5):
        turn = k * math.tau / 5.0 + rng.uniform(-0.3, 0.3)
        bpy.ops.mesh.primitive_cone_add(vertices=8, radius1=0.045, radius2=0.01, depth=0.22,
                                        location=(math.cos(turn) * 0.1, math.sin(turn) * 0.1, 0.03))
        root = smooth(add(bpy.context.object, bark))
        root.rotation_euler = (0.0, math.radians(70.0), turn)
    clusters = [((0.0, 0.0, 0.85), 0.32), ((0.22, -0.06, 0.72), 0.22), ((-0.2, 0.1, 0.74), 0.23),
                ((0.04, -0.17, 1.03), 0.22), ((-0.07, 0.09, 1.15), 0.19), ((0.15, 0.15, 0.95), 0.2)]
    for (x, y, z), _ in clusters[1:]:
        # Branche du tronc vers chaque touffe.
        start = Vector((0.0, 0.0, 0.55))
        direction = Vector((x, y, z)) - start
        bpy.ops.mesh.primitive_cylinder_add(vertices=8, radius=0.025, depth=direction.length, location=start + direction / 2.0)
        branch = smooth(add(bpy.context.object, bark))
        branch.rotation_euler = direction.to_track_quat("Z", "Y").to_euler()
    leaf = bumpy(noisy_material("Leaf", (0.05, 0.2, 0.04), (0.16, 0.38, 0.08), 6.0, 1.0), 60.0, 0.5)
    leaf_light = bumpy(noisy_material("LeafLight", (0.14, 0.36, 0.07), (0.3, 0.52, 0.12), 6.0, 3.0), 60.0, 0.5)
    for (x, y, z), size in clusters:
        # Masse sombre au cœur, petites touffes claires en surface.
        blob((x, y, z), (size * 0.85,) * 3, leaf, rng, 0.08)
        smooth(bpy.context.object)
        for _ in range(int(size * 110)):
            direction = Vector((rng.gauss(0, 1), rng.gauss(0, 1), rng.gauss(0, 1) + 0.4)).normalized()
            spot = Vector((x, y, z)) + direction * size * rng.uniform(0.75, 0.95)
            bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, location=spot)
            tuft = smooth(add(bpy.context.object, leaf_light if direction.z > 0.2 else leaf))
            tuft.scale = (rng.uniform(0.05, 0.08),) * 3


def rock() -> None:
    """Rochers arrondis par un relief de nuages, lichen dans les creux."""
    rng = random.Random(5)
    stone = noisy_material("Stone", (0.32, 0.32, 0.34), (0.58, 0.57, 0.56), 7.0, 3.0)
    nodes, links = stone.node_tree.nodes, stone.node_tree.links
    # Lichen : taches vertes mêlées à la pierre selon un second bruit.
    lichen = nodes.new("ShaderNodeTexNoise")
    lichen.inputs["Scale"].default_value = 4.0
    ramp = nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = 0.6
    ramp.color_ramp.elements[1].position = 0.75
    mix = nodes.new("ShaderNodeMix")
    mix.data_type = "RGBA"
    mix.inputs["B"].default_value = (0.36, 0.4, 0.22, 1.0)
    bsdf = nodes["Principled BSDF"]
    links.new(bsdf.inputs["Base Color"].links[0].from_socket, mix.inputs["A"])
    links.new(lichen.outputs["Fac"], ramp.inputs["Fac"])
    links.new(ramp.outputs["Color"], mix.inputs["Factor"])
    links.new(mix.outputs["Result"], bsdf.inputs["Base Color"])
    bumpy(stone, 25.0, 0.5)
    clouds = bpy.data.textures.new("RockClouds", "CLOUDS")
    clouds.noise_scale = 0.18
    for location, scale in [((0.0, 0.03, 0.15), (0.3, 0.26, 0.24)), ((0.22, -0.12, 0.08), (0.17, 0.15, 0.13)),
                            ((-0.2, -0.14, 0.06), (0.13, 0.14, 0.1)), ((-0.08, 0.2, 0.09), (0.16, 0.13, 0.14))]:
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=4, location=location)
        obj = smooth(add(bpy.context.object, stone))
        obj.scale = scale
        displace = obj.modifiers.new("Displace", "DISPLACE")
        displace.texture, displace.strength = clouds, 0.9
        displace.mid_level = 0.6
        displace.texture_coords = "GLOBAL"
        obj.rotation_euler = (0.0, 0.0, rng.uniform(0.0, math.tau))


def altar(color: tuple) -> None:
    """Autel : socle de pierre à deux marches, quatre bornes, cristal lumineux."""
    stone = material("AltarStone", (0.42, 0.41, 0.45), 0.8)
    dark = material("AltarDark", (0.3, 0.29, 0.33), 0.8)
    for radius, depth, z, mat in [(0.42, 0.1, 0.05, dark), (0.32, 0.12, 0.16, stone), (0.14, 0.2, 0.32, dark)]:
        bpy.ops.mesh.primitive_cylinder_add(vertices=8, radius=radius, depth=depth, location=(0.0, 0.0, z))
        add(bpy.context.object, mat)
    for x, y in [(0.3, 0.3), (0.3, -0.3), (-0.3, 0.3), (-0.3, -0.3)]:
        bpy.ops.mesh.primitive_cone_add(vertices=4, radius1=0.06, radius2=0.03, depth=0.3, location=(x, y, 0.25))
        add(bpy.context.object, stone)
    crystal = material("Crystal", color, 0.2)
    bsdf = crystal.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Emission Color"].default_value = (*color, 1.0)
    bsdf.inputs["Emission Strength"].default_value = 1.2
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, location=(0.0, 0.0, 0.66))
    gem = add(bpy.context.object, crystal)
    gem.scale = (0.12, 0.12, 0.24)


def box(location: tuple, size: tuple, mat: bpy.types.Material, rot_z: float = 0.0) -> bpy.types.Object:
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=location, rotation=(0.0, 0.0, math.radians(rot_z)))
    obj = add(bpy.context.object, mat)
    obj.scale = size
    return bevel(obj, min(0.012, min(size) * 0.25))


def sawmill() -> None:
    """Scierie : établi de bois, rondin en cours de coupe, lame circulaire, planches."""
    grain = wood("Wood", (0.38, 0.24, 0.12), (0.58, 0.4, 0.22))
    dark = wood("WoodDark", (0.22, 0.13, 0.06), (0.36, 0.23, 0.12))
    plank = wood("Plank", (0.66, 0.48, 0.28), (0.86, 0.7, 0.48), 14.0)
    for x, y in [(0.3, 0.2), (0.3, -0.2), (-0.3, 0.2), (-0.3, -0.2)]:
        box((x, y, 0.13), (0.06, 0.06, 0.26), dark)
    box((0.0, 0.0, 0.28), (0.75, 0.5, 0.06), grain)
    bpy.ops.mesh.primitive_cylinder_add(vertices=12, radius=0.1, depth=0.6, location=(0.0, 0.08, 0.41), rotation=(0.0, math.radians(90.0), 0.0))
    add(bpy.context.object, noisy_material("Bark", (0.22, 0.14, 0.07), (0.42, 0.29, 0.16), 30.0, 3.0))
    blade = material("Blade", (0.75, 0.77, 0.8), 0.25)
    blade.node_tree.nodes["Principled BSDF"].inputs["Metallic"].default_value = 0.9
    bpy.ops.mesh.primitive_cylinder_add(vertices=24, radius=0.17, depth=0.015, location=(0.0, -0.12, 0.38), rotation=(math.radians(90.0), 0.0, 0.0))
    add(bpy.context.object, blade)
    # Tas de sciure sous la lame.
    blob((0.05, -0.15, 0.0), (0.16, 0.12, 0.04), noisy_material("Sawdust", (0.72, 0.58, 0.38), (0.9, 0.78, 0.58), 40.0, 2.0),
         random.Random(4), 0.2)
    for i in range(3):
        box((-0.05 + 0.03 * i, -0.45, 0.025 + 0.05 * i), (0.6, 0.12, 0.04), plank, rot_z=6.0 * (i - 1))


def stonecutter() -> None:
    """Tailleur : bloc brut sur un billot, maillet, pile de briques."""
    stone = noisy_material("Stone", (0.4, 0.4, 0.43), (0.62, 0.61, 0.62), 12.0, 6.0)
    rng = random.Random(9)
    # Éclats de taille au pied du billot.
    for _ in range(7):
        blob((rng.uniform(-0.15, 0.3), rng.uniform(-0.15, 0.35), 0.01), (rng.uniform(0.02, 0.04),) * 2 + (0.015,), stone, rng, 0.3)
    bpy.ops.mesh.primitive_cylinder_add(vertices=10, radius=0.24, depth=0.22, location=(0.05, 0.1, 0.11))
    add(bpy.context.object, wood("Stump", (0.3, 0.19, 0.09), (0.5, 0.34, 0.18), 6.0))
    blob((0.05, 0.1, 0.33), (0.18, 0.16, 0.13), stone, rng, 0.12)
    box((0.27, 0.3, 0.035), (0.08, 0.3, 0.07), wood("Handle", (0.45, 0.3, 0.15), (0.65, 0.46, 0.26)), rot_z=30.0)
    box((0.2, 0.17, 0.06), (0.1, 0.07, 0.12), material("Mallet", (0.3, 0.3, 0.33), 0.5), rot_z=30.0)
    brick = noisy_material("Brick", (0.5, 0.22, 0.14), (0.74, 0.38, 0.25), 18.0, 5.0)
    for layer in range(3):
        for i in range(3 - layer):
            box((-0.3 + 0.08 * layer, -0.32 + 0.17 * i + 0.08 * layer, 0.045 + 0.09 * layer), (0.15, 0.15, 0.08), brick)


def bridge(along_y: bool = False) -> None:
    """Pont de bois sur une case d'eau : poutres, tablier de planches inégales, garde-corps bas.
    along_y : tourné d'un quart de tour, il enjambe l'eau selon l'axe y de la grille."""
    rng = random.Random(97)
    beam_mat = wood("BridgeBeam", (0.22, 0.13, 0.06), (0.36, 0.23, 0.11))
    for y in (-0.3, 0.3):
        box((0.0, y, -0.02), (1.0, 0.1, 0.1), beam_mat)
    planks = [wood(f"BridgePlank{i}", dark, light, 10.0) for i, (dark, light) in
              enumerate([((0.36, 0.23, 0.11), (0.55, 0.38, 0.2)), ((0.3, 0.19, 0.09), (0.48, 0.32, 0.16))])]
    for i in range(9):
        x = -0.445 + 0.111 * i
        plank = box((x, rng.uniform(-0.02, 0.02), 0.05 + rng.uniform(-0.006, 0.006)),
                    (0.1, rng.uniform(0.78, 0.84), 0.035), planks[i % 2])
        plank.rotation_euler = (rng.uniform(-0.02, 0.02), 0.0, rng.uniform(-0.03, 0.03))
    post = wood("BridgePost", (0.26, 0.16, 0.08), (0.42, 0.28, 0.14))
    bark, rings = log_materials()
    for y in (-0.4, 0.4):
        for x in (-0.44, 0.0, 0.44):
            box((x, y, 0.15), (0.05, 0.05, 0.22), post)
        log((0.0, y, 0.25), "x", 0.96, 0.025, bark, rings)
    if along_y:
        move_meshes(Matrix.Rotation(math.pi / 2, 4, "Z"))


def fence_post() -> None:
    """Piquet de clôture taillé en pointe, touffe d'herbe au pied : le centre de chaque clôture."""
    post = wood("FencePost", (0.3, 0.19, 0.09), (0.47, 0.31, 0.16))
    bevel(box((0.0, 0.0, 0.25), (0.08, 0.08, 0.5), post, rot_z=6.0), 0.01)
    bpy.ops.mesh.primitive_cone_add(vertices=4, radius1=0.057, depth=0.09, location=(0.0, 0.0, 0.545))
    add(bpy.context.object, post).rotation_euler = (0.0, 0.0, math.radians(51.0))
    grass_mat = noisy_material("FenceGrass", (0.12, 0.28, 0.06), (0.25, 0.45, 0.12), 30.0, 4.0)
    blob((0.03, -0.04, 0.01), (0.08, 0.06, 0.04), grass_mat, random.Random(33), 0.35)
    bpy.ops.mesh.primitive_circle_add(vertices=32, radius=0.4, fill_type="NGON")
    bpy.context.object.is_shadow_catcher = True


def fence_arm(quarter: int) -> None:
    """Demi-lisses de clôture du piquet central vers le bord de la case : elles rejoignent celles
    de la clôture voisine. quarter : quarts de tour depuis +x (0 = grille +x, 1 = grille -y,
    2 = grille -x, 3 = grille +y)."""
    bark, rings = log_materials()
    for z in (0.2, 0.4):
        log((0.25, 0.0, z), "x", 0.5, 0.03, bark, rings)
    move_meshes(Matrix.Rotation(math.pi / 2 * quarter, 4, "Z"))
    bpy.ops.mesh.primitive_circle_add(vertices=32, radius=0.7, fill_type="NGON")
    bpy.context.object.is_shadow_catcher = True


def move_meshes(transform: Matrix) -> None:
    """Déplace tous les objets maillés d'un bloc (rotation autour de l'origine…) ; le soleil reste fixe."""
    bpy.context.view_layer.update()  # sinon matrix_world ignore les échelles et rotations posées juste avant
    for obj in bpy.context.scene.objects:
        if obj.type == "MESH":
            obj.matrix_world = transform @ obj.matrix_world


def duck(wings: float | None = None) -> None:
    """Canard tourné vers la droite de l'écran : corps brun, tête verte, collier blanc, bec jaune.
    wings None : il nage, ailes repliées, dans un anneau de rides. Sinon il vole, ailes étendues
    et relevées de wings degrés (négatif : abaissées)."""
    body = noisy_material("DuckBody", (0.4, 0.3, 0.2), (0.62, 0.5, 0.36), 30.0, 3.0)
    head = material("DuckHead", (0.04, 0.3, 0.16), 0.35)
    white = material("DuckWhite", (0.9, 0.9, 0.86), 0.8)
    beak = material("DuckBeak", (0.95, 0.65, 0.1), 0.5)
    wing_mat = noisy_material("DuckWing", (0.26, 0.2, 0.14), (0.44, 0.35, 0.26), 40.0, 5.0)
    dark = material("DuckEye", (0.02, 0.02, 0.02), 0.2)

    def sphere(location: tuple, scale: tuple, mat: bpy.types.Material, rot: tuple = (0.0, 0.0, 0.0)) -> bpy.types.Object:
        bpy.ops.mesh.primitive_uv_sphere_add(segments=16, ring_count=10, location=location)
        obj = smooth(add(bpy.context.object, mat))
        obj.scale, obj.rotation_euler = scale, rot
        return obj

    sphere((0.0, 0.0, 0.05), (0.12, 0.075, 0.06), body)
    sphere((-0.12, 0.0, 0.08), (0.05, 0.035, 0.02), white, (0.0, 0.5, 0.0))
    sphere((0.08, 0.0, 0.07), (0.05, 0.05, 0.05), white)
    sphere((0.1, 0.0, 0.115), (0.03, 0.03, 0.035), white)
    sphere((0.11, 0.0, 0.16), (0.045, 0.04, 0.04), head)
    sphere((0.165, 0.0, 0.15), (0.035, 0.022, 0.01), beak)
    for side in (-1, 1):
        sphere((0.13, 0.034 * side, 0.17), (0.008, 0.006, 0.008), dark)
        if wings is None:
            sphere((-0.02, 0.06 * side, 0.07), (0.1, 0.02, 0.04), wing_mat)
        else:
            # Aile étendue : pivot à l'épaule, deux plumes plates, miroir blanc au milieu.
            pivot = joint(None, (0.0, 0.05 * side, 0.08))
            pivot.rotation_euler = (math.radians(wings * side), 0.0, 0.0)
            for y, size, mat in ((0.1, (0.07, 0.1, 0.008), wing_mat), (0.22, (0.05, 0.07, 0.006), wing_mat),
                                 (0.15, (0.03, 0.025, 0.009), white)):
                bpy.ops.mesh.primitive_uv_sphere_add(segments=12, ring_count=6)
                feather = part(pivot, add(bpy.context.object, mat))
                feather.location, feather.scale = (-0.01, y * side, 0.0), size
    if wings is None:
        bpy.ops.mesh.primitive_torus_add(major_radius=0.2, minor_radius=0.008, location=(0.0, 0.0, 0.0))
        ring = smooth(add(bpy.context.object, material("DuckRipple", (0.75, 0.9, 0.98), 0.2)))
        ring.scale = (1.0, 0.75, 0.5)
    move_meshes(Matrix.Rotation(math.radians(45.0), 4, "Z"))


def rabbit(hop: bool) -> None:
    """Lapin des prés, tourné vers la droite de l'écran : corps rond, grandes oreilles, queue blanche.
    hop : bond, corps relevé et cabré, pattes arrière tendues."""
    fur = noisy_material("RabbitFur", (0.36, 0.26, 0.18), (0.58, 0.45, 0.32), 30.0, 3.0)
    cream = material("RabbitCream", (0.88, 0.84, 0.76), 0.9)
    ear_in = material("RabbitEarIn", (0.85, 0.55, 0.52), 0.8)
    dark = material("RabbitEye", (0.02, 0.02, 0.02), 0.2)

    def sphere(location: tuple, scale: tuple, mat: bpy.types.Material, rot_y: float = 0.0) -> None:
        bpy.ops.mesh.primitive_uv_sphere_add(segments=16, ring_count=10, location=location)
        obj = smooth(add(bpy.context.object, mat))
        obj.scale, obj.rotation_euler = scale, (0.0, rot_y, 0.0)

    sphere((0.0, 0.0, 0.075), (0.1, 0.065, 0.065), fur)
    sphere((-0.05, 0.0, 0.07), (0.07, 0.075, 0.07), fur)
    sphere((0.0, 0.0, 0.05), (0.08, 0.05, 0.04), cream)
    sphere((0.09, 0.0, 0.125), (0.052, 0.045, 0.045), fur)
    sphere((0.13, 0.0, 0.115), (0.022, 0.025, 0.02), cream)
    sphere((0.148, 0.0, 0.122), (0.007, 0.009, 0.006), ear_in)
    for side in (-1, 1):
        sphere((0.11, 0.03 * side, 0.135), (0.009, 0.007, 0.009), dark)
        sphere((0.065, 0.018 * side, 0.205), (0.014, 0.022, 0.06), fur, -0.35)
        sphere((0.07, 0.024 * side, 0.205), (0.006, 0.014, 0.048), ear_in, -0.35)
        sphere((0.06, 0.03 * side, 0.015), (0.022, 0.014, 0.014), fur)
        if hop:
            sphere((-0.13, 0.04 * side, 0.03), (0.06, 0.016, 0.014), fur, 0.5)
        else:
            sphere((-0.04, 0.05 * side, 0.015), (0.05, 0.018, 0.016), fur)
    sphere((-0.12, 0.0, 0.1), (0.028, 0.03, 0.028), cream)
    if hop:
        move_meshes(Matrix.Translation((0.0, 0.0, 0.06)) @ Matrix.Rotation(math.radians(-18.0), 4, "Y"))
    # Blender +x va vers la droite et le bas de l'écran, +y vers la droite et le haut : +45° = droite pure.
    move_meshes(Matrix.Rotation(math.radians(45.0), 4, "Z"))
    bpy.ops.mesh.primitive_circle_add(vertices=32, radius=0.3, fill_type="NGON")
    bpy.context.object.is_shadow_catcher = True


def well() -> None:
    """Puits du village : margelle de pierres, eau sombre, toit de bardeaux sur deux poteaux, treuil et seau."""
    rng = random.Random(91)
    stone = bumpy(noisy_material("WellStone", (0.36, 0.35, 0.33), (0.58, 0.56, 0.52), 10.0, 8.0), 9.0, 0.4)
    for layer in range(3):
        for i in range(12):
            a = (i + 0.5 * layer) * 2 * math.pi / 12
            block = box((0.27 * math.cos(a), 0.27 * math.sin(a), 0.06 + 0.11 * layer),
                        (0.12, rng.uniform(0.13, 0.16), 0.1), stone, rot_z=math.degrees(a))
            bevel(block, 0.02)
    bpy.ops.mesh.primitive_cylinder_add(vertices=24, radius=0.22, depth=0.02, location=(0.0, 0.0, 0.26))
    dark = material("WellWater", (0.02, 0.05, 0.07), 0.05)
    add(bpy.context.object, dark)
    post = wood("WellPost", (0.26, 0.16, 0.08), (0.42, 0.28, 0.14))
    for x in (-0.36, 0.36):
        bevel(box((x, 0.0, 0.5), (0.07, 0.07, 1.0), post), 0.012)
    # Treuil : rondin entre les poteaux, manivelle, corde et seau.
    bark, rings = log_materials()
    log((0.0, 0.0, 0.72), "x", 0.66, 0.04, bark, rings)
    iron = material("WellIron", (0.14, 0.14, 0.15), 0.4)
    box((0.42, 0.0, 0.72), (0.02, 0.02, 0.02), iron)
    box((0.44, 0.0, 0.66), (0.02, 0.02, 0.14), iron)
    rope = material("Rope", (0.55, 0.45, 0.28), 0.9)
    box((0.0, 0.0, 0.58), (0.012, 0.012, 0.26), rope)
    bpy.ops.mesh.primitive_cone_add(vertices=12, radius1=0.05, radius2=0.065, depth=0.09, location=(0.0, 0.0, 0.42))
    add(bpy.context.object, wood("Bucket", (0.36, 0.22, 0.1), (0.52, 0.35, 0.18)))
    bpy.ops.mesh.primitive_torus_add(major_radius=0.062, minor_radius=0.006, location=(0.0, 0.0, 0.45))
    add(bpy.context.object, iron)
    # Toit à deux pans de bardeaux, faîtage le long de x.
    shingles = [wood(f"Shingle{i}", dark, light, 8.0) for i, (dark, light) in
                enumerate([((0.3, 0.13, 0.08), (0.46, 0.22, 0.12)), ((0.24, 0.11, 0.07), (0.38, 0.18, 0.1))])]
    for side in (-1.0, 1.0):
        for row in range(5):
            t = (row + 0.5) / 5
            for i in range(6 + row % 2):
                x = -0.45 + 0.15 * (i + 0.5 - 0.5 * (row % 2))
                tile = box((x, side * 0.34 * t, 1.08 - 0.27 * t), (0.14, 0.1, 0.03), shingles[(i + row) % 2])
                tile.rotation_euler = (math.radians(-44.0 * side), 0.0, rng.uniform(-0.04, 0.04))
    log((0.0, 0.0, 1.1), "x", 0.9, 0.035, bark, rings)


def gemcutter() -> None:
    """Taille du cristal : établi de pierre, meule à manivelle, cristaux bruts, amulette sur un présentoir."""
    rng = random.Random(83)
    stone = bumpy(noisy_material("CutterStone", (0.34, 0.33, 0.33), (0.55, 0.53, 0.5), 10.0, 7.0), 9.0, 0.35)
    top = wood("CutterTop", (0.3, 0.19, 0.1), (0.5, 0.34, 0.18))
    for x, y in [(-0.3, -0.25), (-0.3, 0.25), (0.05, -0.25), (0.05, 0.25)]:
        bevel(box((x, y, 0.17), (0.12, 0.12, 0.34), stone), 0.02)
    bevel(box((-0.12, 0.0, 0.37), (0.6, 0.7, 0.06), top), 0.015)
    # Meule verticale sur son bâti, manivelle de fer.
    iron = material("CutterIron", (0.15, 0.15, 0.16), 0.4)
    iron.node_tree.nodes["Principled BSDF"].inputs["Metallic"].default_value = 0.8
    for y in (-0.13, 0.13):
        box((0.3, y, 0.22), (0.06, 0.04, 0.44), top)
    bpy.ops.mesh.primitive_cylinder_add(vertices=24, radius=0.17, depth=0.09, location=(0.3, 0.0, 0.36),
                                        rotation=(math.pi / 2, 0.0, 0.0))
    bevel(add(bpy.context.object, stone), 0.015)
    bpy.ops.mesh.primitive_cylinder_add(vertices=8, radius=0.015, depth=0.4, location=(0.3, 0.02, 0.36),
                                        rotation=(math.pi / 2, 0.0, 0.0))
    add(bpy.context.object, iron)
    box((0.3, 0.22, 0.31), (0.025, 0.025, 0.12), iron)
    # Cristaux bruts dans une coupe, éclats taillés posés à côté.
    gem = glowing("CutterGem", (0.1, 0.65, 0.7), 0.5)
    gem.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = 0.05
    bpy.ops.mesh.primitive_cylinder_add(vertices=16, radius=0.11, depth=0.05, location=(-0.25, 0.15, 0.425))
    add(bpy.context.object, wood("Bowl", (0.4, 0.25, 0.12), (0.58, 0.4, 0.22)))
    for i in range(4):
        a = i * math.pi / 2 + 0.4
        bpy.ops.mesh.primitive_cone_add(vertices=6, radius1=0.035, depth=0.16,
                                        location=(-0.25 + 0.04 * math.cos(a), 0.15 + 0.04 * math.sin(a), 0.5))
        bpy.context.object.rotation_euler = (0.4 * math.cos(a), 0.4 * math.sin(a), 0.0)
        add(bpy.context.object, gem)
    for _ in range(3):
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=0.03,
                                              location=(rng.uniform(-0.05, 0.08), rng.uniform(-0.05, 0.2), 0.42))
        add(bpy.context.object, gem)
    # Présentoir : amulette d'argent au cristal.
    silver = material("Silver", (0.8, 0.82, 0.86), 0.25)
    silver.node_tree.nodes["Principled BSDF"].inputs["Metallic"].default_value = 1.0
    box((-0.2, -0.2, 0.5), (0.03, 0.03, 0.2), top)
    bpy.ops.mesh.primitive_torus_add(major_radius=0.07, minor_radius=0.007, location=(-0.2, -0.2, 0.53),
                                     rotation=(math.pi / 2, 0.0, math.radians(45.0)))
    add(bpy.context.object, silver)
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=0.04, location=(-0.2, -0.2, 0.46))
    add(bpy.context.object, gem).scale = (0.8, 0.8, 1.3)


def chest() -> None:
    """Coffre de bois cerclé de fer, couvercle bombé, serrure dorée."""
    grain = wood("ChestWood", (0.4, 0.22, 0.1), (0.62, 0.38, 0.18))
    iron = material("Iron", (0.25, 0.25, 0.28), 0.4)
    iron.node_tree.nodes["Principled BSDF"].inputs["Metallic"].default_value = 0.8
    box((0.0, 0.0, 0.14), (0.5, 0.34, 0.28), grain)
    bpy.ops.mesh.primitive_cylinder_add(vertices=16, radius=0.17, depth=0.49, end_fill_type="TRIFAN",
                                        location=(0.0, 0.0, 0.28), rotation=(0.0, math.radians(90.0), 0.0))
    add(bpy.context.object, grain)
    for x in (-0.18, 0.18):
        box((x, 0.0, 0.14), (0.04, 0.35, 0.29), iron)
        bpy.ops.mesh.primitive_cylinder_add(vertices=16, radius=0.175, depth=0.04, location=(x, 0.0, 0.28), rotation=(0.0, math.radians(90.0), 0.0))
        add(bpy.context.object, iron)
    gold = material("Lock", (0.95, 0.7, 0.2), 0.3)
    gold.node_tree.nodes["Principled BSDF"].inputs["Metallic"].default_value = 1.0
    box((0.0, -0.18, 0.24), (0.07, 0.03, 0.09), gold)


def workbench() -> None:
    """Établi : plateau épais, scie et marteau posés, étau, outils au mur."""
    grain = wood("BenchWood", (0.5, 0.34, 0.18), (0.72, 0.54, 0.32))
    dark = wood("BenchDark", (0.26, 0.16, 0.08), (0.4, 0.26, 0.14))
    metal = material("Steel", (0.7, 0.72, 0.75), 0.3)
    metal.node_tree.nodes["Principled BSDF"].inputs["Metallic"].default_value = 0.9
    for x, y in [(0.32, 0.18), (0.32, -0.18), (-0.32, 0.18), (-0.32, -0.18)]:
        box((x, y, 0.16), (0.07, 0.07, 0.32), dark)
    box((0.0, 0.0, 0.06), (0.66, 0.36, 0.03), dark)
    box((0.0, 0.0, 0.35), (0.8, 0.46, 0.07), grain)
    # Scie : lame et poignée.
    box((-0.12, 0.05, 0.39), (0.34, 0.1, 0.008), metal, rot_z=15.0)
    box((0.08, 0.1, 0.4), (0.08, 0.06, 0.03), dark, rot_z=15.0)
    # Marteau.
    box((0.25, -0.08, 0.4), (0.04, 0.22, 0.03), grain, rot_z=-30.0)
    box((0.3, 0.01, 0.41), (0.1, 0.05, 0.05), metal, rot_z=-30.0)
    # Étau sur le bord avant.
    box((0.3, -0.24, 0.36), (0.12, 0.06, 0.1), material("Vice", (0.2, 0.35, 0.55), 0.5))


def bed() -> None:
    """Lit de bois : tête de lit arrondie, matelas, couverture rabattue, oreiller."""
    grain = wood("BedWood", (0.34, 0.2, 0.1), (0.54, 0.36, 0.2))
    for x, y in [(0.4, 0.26), (0.4, -0.26), (-0.4, 0.26), (-0.4, -0.26)]:
        box((x, y, 0.1), (0.07, 0.07, 0.2), grain)
    box((0.0, 0.0, 0.14), (0.86, 0.56, 0.08), grain)
    # Tête de lit au fond (côté -x), pied de lit bas.
    box((-0.42, 0.0, 0.3), (0.05, 0.58, 0.36), grain)
    bpy.ops.mesh.primitive_cylinder_add(vertices=24, radius=0.29, depth=0.046, location=(-0.42, 0.0, 0.42),
                                        rotation=(0.0, math.radians(90.0), 0.0))
    add(bpy.context.object, grain)
    box((0.42, 0.0, 0.22), (0.05, 0.58, 0.16), grain)
    sheet = fabric("Sheet", (0.82, 0.8, 0.74), (0.95, 0.94, 0.9))
    mattress = box((0.0, 0.0, 0.22), (0.78, 0.5, 0.09), sheet)
    mattress.modifiers["Bevel"].width, mattress.modifiers["Bevel"].segments = 0.035, 4
    blanket = box((0.12, 0.0, 0.275), (0.56, 0.54, 0.04), fabric("Blanket", (0.4, 0.07, 0.07), (0.52, 0.12, 0.1)))
    blanket.modifiers["Bevel"].width, blanket.modifiers["Bevel"].segments = 0.02, 4
    # Rabat de la couverture, côté oreiller.
    fold = box((-0.15, 0.0, 0.3), (0.07, 0.55, 0.03), fabric("Fold", (0.82, 0.8, 0.74), (0.95, 0.94, 0.9)))
    fold.modifiers["Bevel"].width, fold.modifiers["Bevel"].segments = 0.014, 3
    bpy.ops.mesh.primitive_uv_sphere_add(segments=24, ring_count=12, location=(-0.3, 0.0, 0.3))
    pillow = add(bpy.context.object, sheet)
    pillow.scale = (0.09, 0.2, 0.045)
    for polygon in pillow.data.polygons:
        polygon.use_smooth = True


def field() -> None:
    """Champ de maïs : terre labourée en sillons, tiges à feuilles retombantes, épis."""
    soil = noisy_material("Soil", (0.18, 0.11, 0.06), (0.33, 0.22, 0.12), 25.0, 8.0)
    slab(soil, (0.22, 0.14, 0.07))
    rng = random.Random(12)
    stalk = material("Stalk", (0.35, 0.5, 0.15), 0.7)
    leaves = [material("CornLeaf", (0.25, 0.48, 0.12), 0.6), material("CornLeafDry", (0.5, 0.55, 0.2), 0.7)]
    cob = noisy_material("Cob", (0.85, 0.62, 0.12), (1.0, 0.85, 0.3), 80.0, 1.0)
    for row in range(4):
        y = -0.33 + 0.22 * row
        bpy.ops.mesh.primitive_cylinder_add(vertices=10, radius=0.06, depth=0.92, location=(0.0, y, 0.0),
                                            rotation=(0.0, math.radians(90.0), 0.0))
        ridge = add(bpy.context.object, soil)
        ridge.scale = (1.0, 1.0, 0.6)
        for i in range(3):
            x = -0.3 + 0.3 * i + rng.uniform(-0.04, 0.04)
            height = rng.uniform(0.42, 0.6)
            bpy.ops.mesh.primitive_cone_add(vertices=6, radius1=0.018, radius2=0.008, depth=height,
                                            location=(x, y, 0.03 + height / 2.0))
            add(bpy.context.object, stalk)
            for leaf_index in range(4):
                turn = rng.uniform(0.0, math.tau)
                z = 0.12 + leaf_index * height / 5.0
                bpy.ops.mesh.primitive_uv_sphere_add(segments=8, ring_count=6,
                                                     location=(x + math.cos(turn) * 0.09, y + math.sin(turn) * 0.09, z))
                leaf = add(bpy.context.object, leaves[rng.random() < 0.25])
                leaf.scale = (0.1, 0.018, 0.006)
                leaf.rotation_euler = (0.0, math.radians(rng.uniform(15.0, 35.0)), turn)
            if rng.random() < 0.7:
                bpy.ops.mesh.primitive_uv_sphere_add(segments=10, ring_count=8, location=(x + 0.03, y, 0.03 + height * 0.55))
                ear = add(bpy.context.object, cob)
                ear.scale = (0.025, 0.025, 0.06)
                ear.rotation_euler = (0.0, math.radians(20.0), 0.0)
            # Panicule au sommet.
            bpy.ops.mesh.primitive_cone_add(vertices=5, radius1=0.03, depth=0.08, location=(x, y, 0.07 + height))
            add(bpy.context.object, cob)


def log(start: tuple, axis: str, length: float, radius: float, bark: bpy.types.Material, end: bpy.types.Material) -> None:
    """Rondin couché le long de x ou y ; ses bouts montrent les cernes."""
    rotation = (0.0, math.radians(90.0), 0.0) if axis == "x" else (math.radians(90.0), 0.0, 0.0)
    bpy.ops.mesh.primitive_cylinder_add(vertices=12, radius=radius, depth=length, location=start, rotation=rotation)
    obj = add(bpy.context.object, bark)
    obj.data.materials.append(end)
    for polygon in obj.data.polygons:
        polygon.use_smooth = True
        # Bouchons : normale (locale) le long de l'axe du cylindre.
        if abs(polygon.normal.z) > 0.9:
            polygon.material_index = 1
            polygon.use_smooth = False


def log_materials() -> tuple:
    bark = noisy_material("LogBark", (0.13, 0.08, 0.04), (0.36, 0.24, 0.13), 22.0, 3.0)
    rings = material("EndGrain", (0.62, 0.45, 0.26), 0.8)
    nodes, links = rings.node_tree.nodes, rings.node_tree.links
    wave = nodes.new("ShaderNodeTexWave")
    wave.wave_type = "RINGS"
    wave.inputs["Scale"].default_value = 18.0
    wave.inputs["Distortion"].default_value = 1.5
    ramp = nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].color = (0.45, 0.3, 0.16, 1.0)
    ramp.color_ramp.elements[1].color = (0.72, 0.55, 0.34, 1.0)
    links.new(nodes.new("ShaderNodeTexCoord").outputs["Generated"], wave.inputs["Vector"])
    links.new(wave.outputs["Fac"], ramp.inputs["Fac"])
    links.new(ramp.outputs["Color"], nodes["Principled BSDF"].inputs["Base Color"])
    return bark, rings


def wall() -> None:
    """Mur de rondins croisés aux angles, comme un chalet, chapeau de planches."""
    bark, rings = log_materials()
    radius, rise = 0.075, 0.15
    for layer in range(6):
        z = radius + rise * layer
        for side in (-1.0, 1.0):
            log((0.0, 0.42 * side, z), "x", 1.0, radius, bark, rings)
            log((0.42 * side, 0.0, z + rise / 2.0), "y", 1.0, radius, bark, rings)
    # Remplissage de torchis sous les derniers rondins, qui dépassent au-dessus.
    top = rise * 5.5
    box((0.0, 0.0, top / 2.0), (0.84, 0.84, top), noisy_material("Daub", (0.22, 0.16, 0.1), (0.36, 0.27, 0.17), 16.0, 2.0))
    # Mousse entre les rondins, au pied.
    rng = random.Random(21)
    moss = noisy_material("Moss", (0.12, 0.25, 0.06), (0.25, 0.4, 0.1), 30.0, 1.0)
    for _ in range(5):
        blob((rng.uniform(-0.45, 0.45), -0.5, rng.uniform(0.0, 0.08)), (0.06, 0.03, 0.03), moss, rng, 0.3)


def door() -> None:
    """Porche ouvert : poteaux d'angle, linteaux de rondins, seuil, lanterne."""
    bark, rings = log_materials()
    post = wood("Post", (0.28, 0.17, 0.08), (0.44, 0.29, 0.15))
    for x, y in [(0.42, 0.42), (0.42, -0.42), (-0.42, 0.42), (-0.42, -0.42)]:
        box((x, y, 0.5), (0.13, 0.13, 1.0), post)
    for side in (-1.0, 1.0):
        log((0.0, 0.42 * side, 0.93), "x", 1.0, 0.075, bark, rings)
        log((0.42 * side, 0.0, 1.005), "y", 1.0, 0.075, bark, rings)
    for i in range(5):
        box((0.0, -0.36 + 0.18 * i, 0.015), (0.84, 0.16, 0.03), wood("Threshold", (0.4, 0.27, 0.14), (0.6, 0.43, 0.24)))
    # Lanterne suspendue au linteau avant.
    iron = material("LanternIron", (0.12, 0.12, 0.13), 0.5)
    box((0.0, -0.42, 0.8), (0.01, 0.01, 0.1), iron)
    glow = material("LanternGlow", (1.0, 0.7, 0.3), 0.3)
    glow.node_tree.nodes["Principled BSDF"].inputs["Emission Color"].default_value = (1.0, 0.65, 0.25, 1.0)
    glow.node_tree.nodes["Principled BSDF"].inputs["Emission Strength"].default_value = 1.2
    box((0.0, -0.42, 0.7), (0.07, 0.07, 0.1), glow)
    box((0.0, -0.42, 0.765), (0.09, 0.09, 0.02), iron)


def lantern(lit: bool) -> None:
    """Réverbère du village : poteau de bois sur une pierre, potence, lanterne de fer vitrée."""
    post = wood("LampPost", (0.26, 0.16, 0.08), (0.42, 0.28, 0.14))
    stone = bumpy(noisy_material("LampStone", (0.32, 0.31, 0.3), (0.5, 0.48, 0.45), 12.0, 3.0), 8.0, 0.4)
    bpy.ops.mesh.primitive_cylinder_add(vertices=10, radius=0.14, depth=0.08, location=(0.0, 0.0, 0.04))
    bevel(add(bpy.context.object, stone), 0.02)
    bevel(box((0.0, 0.0, 0.62), (0.08, 0.08, 1.12), post), 0.015)
    box((0.0, -0.12, 1.12), (0.05, 0.3, 0.05), post)
    iron = material("LanternIron", (0.1, 0.1, 0.11), 0.45)
    iron.node_tree.nodes["Principled BSDF"].inputs["Metallic"].default_value = 0.8
    box((0.0, -0.24, 1.06), (0.01, 0.01, 0.08), iron)
    glass = glowing("LanternGlass", (1.0, 0.62, 0.22), 2.5 if lit else 0.0)
    if not lit:
        glass.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.35, 0.28, 0.18, 1.0)
    box((0.0, -0.24, 0.94), (0.1, 0.1, 0.14), glass)
    box((0.0, -0.24, 1.025), (0.13, 0.13, 0.025), iron)
    box((0.0, -0.24, 0.86), (0.12, 0.12, 0.02), iron)
    for x, y in [(0.05, 0.05), (0.05, -0.05), (-0.05, 0.05), (-0.05, -0.05)]:
        box((x, -0.24 + y, 0.94), (0.012, 0.012, 0.15), iron)


def campfire(lit: bool) -> None:
    """Feu de camp : cercle de pierres, bûches en tipi, braises et flammes s'il brûle."""
    rng = random.Random(61)
    stone = bumpy(noisy_material("FireStone", (0.28, 0.27, 0.26), (0.48, 0.46, 0.43), 12.0, 4.0), 8.0, 0.4)
    for i in range(9):
        a = i * 2 * math.pi / 9
        blob((0.3 * math.cos(a), 0.3 * math.sin(a), 0.04), (0.08, 0.07, 0.055), stone, rng, 0.3)
    bark, rings = log_materials()
    ash = glowing("Embers", (1.0, 0.3, 0.05), 2.0) if lit else material("Ash", (0.09, 0.08, 0.08), 1.0)
    bpy.ops.mesh.primitive_cylinder_add(vertices=16, radius=0.2, depth=0.02, location=(0.0, 0.0, 0.01))
    add(bpy.context.object, ash)
    for i in range(5):
        a = i * 2 * math.pi / 5 + 0.3
        bpy.ops.mesh.primitive_cylinder_add(vertices=8, radius=0.03, depth=0.36,
                                            location=(0.09 * math.cos(a), 0.09 * math.sin(a), 0.14),
                                            rotation=(0.45 * math.sin(a), -0.45 * math.cos(a), 0.0))
        add(bpy.context.object, bark)
    if not lit:
        return
    for i, (h, r, color) in enumerate([(0.42, 0.11, (1.0, 0.35, 0.05)), (0.32, 0.075, (1.0, 0.6, 0.12)), (0.2, 0.045, (1.0, 0.85, 0.4))]):
        for j in range(3 - i):
            a = j * 2 * math.pi / 3 + i
            offset = 0.0 if i == 2 else 0.045
            bpy.ops.mesh.primitive_cone_add(vertices=10, radius1=r, depth=h,
                                            location=(offset * math.cos(a), offset * math.sin(a), 0.03 + h / 2))
            flame = smooth(add(bpy.context.object, glowing(f"Flame{i}", color, 1.4 + 0.6 * i)))
            flame.rotation_euler = (rng.uniform(-0.15, 0.15), rng.uniform(-0.15, 0.15), 0.0)


# Créature : (hauteur du saut, avancée, étirement vertical) par image.
CREATURE_FRAMES = {
    "idle": [(0.0, 0.0, 1.0)],
    "run": [(0.0, 0.0, 0.92), (0.07, 0.0, 1.1), (0.15, 0.0, 1.04), (0.05, 0.0, 0.96)],
    "pickup": [(0.0, -0.05, 0.9), (0.04, 0.14, 1.12), (0.02, 0.24, 1.0), (0.0, 0.08, 0.96)],
}


def creature(state: str, sector: int, frame: int, kind: str = "horned") -> None:
    """Créature ronde. "horned" : à cornes et queue, claire pour être teintée
    en jeu. "sprout" : petit esprit des champs, une pousse sur la tête.
    "golem" : bloc de pierre aux yeux dorés lumineux, deux poings.
    "spiky" : rôdeur de nuit allongé, sombre, échine d'épines, yeux ambrés lumineux.
    "mossy" : sylvestre de la forêt, écorce brune, dos de mousse, bois en branches feuillues.

    Secteur 0 = vers la droite de l'écran, puis sens horaire.
    """
    bpy.context.scene.cycles.samples = 48
    hop, lunge, stretch = CREATURE_FRAMES[state][frame]
    root = bpy.data.objects.new("Creature", None)
    bpy.context.scene.collection.objects.link(root)
    # Peau mouchetée et duveteuse (reflet velouté), ou pierre grenue pour le golem.
    dark, light = {"horned": ((0.8, 0.8, 0.8), (0.94, 0.94, 0.94)), "sprout": ((0.57, 0.77, 0.85), (0.7, 0.88, 0.94)),
                   "golem": ((0.36, 0.34, 0.33), (0.6, 0.58, 0.55)), "spiky": ((0.05, 0.04, 0.08), (0.14, 0.11, 0.18)),
                   "mossy": ((0.16, 0.1, 0.06), (0.32, 0.22, 0.13))}[kind]
    skin = noisy_material("Skin", dark, light, 9.0 if kind != "golem" else 14.0, 1.0)
    bumpy(skin, 45.0 if kind != "golem" else 22.0, 0.05 if kind != "golem" else 0.5)
    if kind != "golem":
        skin.node_tree.nodes["Principled BSDF"].inputs["Sheen Weight"].default_value = 0.2 if kind == "spiky" else 0.6
        skin.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = 0.7
    parts = []
    if kind == "golem":
        bpy.ops.mesh.primitive_cube_add(size=2.0, location=(0.0, 0.0, 0.24))
        body = add(bpy.context.object, skin)
        body.scale = (0.19, 0.22, 0.24)
        bevel = body.modifiers.new("Bevel", "BEVEL")
        bevel.width, bevel.segments = 0.05, 2
    else:
        bpy.ops.mesh.primitive_uv_sphere_add(segments=20, ring_count=12, location=(0.0, 0.0, 0.2))
        body = add(bpy.context.object, skin)
        body.scale = (0.3, 0.2, 0.17) if kind == "spiky" else (0.25, 0.23, 0.2)
    parts.append(body)
    for side in (-1.0, 1.0):
        if kind == "golem":
            glow = material("Glow", (1.0, 0.75, 0.2), 0.3)
            glow.node_tree.nodes["Principled BSDF"].inputs["Emission Color"].default_value = (1.0, 0.75, 0.2, 1.0)
            glow.node_tree.nodes["Principled BSDF"].inputs["Emission Strength"].default_value = 2.0
            bpy.ops.mesh.primitive_cube_add(size=2.0, location=(0.19, 0.08 * side, 0.34))
            eye = add(bpy.context.object, glow)
            eye.scale = (0.01, 0.035, 0.02)
            # Poing de pierre à l'avant de chaque flanc.
            bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, location=(0.1, 0.27 * side, 0.14))
            fist = add(bpy.context.object, bumpy(noisy_material("Fist", (0.28, 0.27, 0.26), (0.48, 0.46, 0.44), 14.0, 4.0), 22.0, 0.5))
            fist.scale = (0.08, 0.07, 0.08)
            parts += [eye, fist]
            continue
        if kind == "mossy":
            bpy.ops.mesh.primitive_uv_sphere_add(segments=12, ring_count=8, location=(0.23, 0.08 * side, 0.27))
            eye = add(bpy.context.object, glowing("ForestEye", (0.5, 1.0, 0.3), 2.0))
            eye.scale = (0.025, 0.035, 0.03)
            # Bois : une branche qui se dédouble, une feuille au bout de chaque pointe.
            antler = bumpy(noisy_material("Antler", (0.2, 0.13, 0.07), (0.36, 0.25, 0.14), 25.0, 7.0), 50.0, 0.3)
            leaf = bumpy(noisy_material("AntlerLeaf", (0.12, 0.38, 0.08), (0.28, 0.58, 0.14), 25.0, 8.0), 80.0, 0.2)
            base = Vector((0.08, 0.1 * side, 0.36))
            fork = base + Vector((-0.02, 0.08 * side, 0.14))
            for start, end in [(base, fork), (fork, fork + Vector((0.06, 0.05 * side, 0.1))), (fork, fork + Vector((-0.07, 0.07 * side, 0.08)))]:
                direction = end - start
                bpy.ops.mesh.primitive_cylinder_add(vertices=6, radius=0.016, depth=direction.length, location=(start + end) / 2)
                branch = add(bpy.context.object, antler)
                branch.rotation_euler = direction.to_track_quat("Z", "Y").to_euler()
                parts.append(branch)
                if start == fork:
                    bpy.ops.mesh.primitive_uv_sphere_add(segments=10, ring_count=6, location=end)
                    tip = add(bpy.context.object, leaf)
                    tip.scale = (0.045, 0.03, 0.02)
                    parts.append(tip)
            parts.append(eye)
            continue
        if kind == "spiky":
            bpy.ops.mesh.primitive_uv_sphere_add(segments=12, ring_count=8, location=(0.24, 0.07 * side, 0.26))
            eye = add(bpy.context.object, glowing("NightEye", (1.0, 0.6, 0.1), 2.5))
            eye.scale = (0.02, 0.035, 0.018)
            parts.append(eye)
            continue
        bpy.ops.mesh.primitive_uv_sphere_add(segments=12, ring_count=8, location=(0.19, 0.09 * side, 0.27))
        # Yeux brillants : faible rugosité, reflet net du soleil.
        eye = add(bpy.context.object, material("Eye", (1.0, 1.0, 1.0), 0.05))
        eye.scale = (0.05, 0.05, 0.06)
        bpy.ops.mesh.primitive_uv_sphere_add(segments=10, ring_count=6, location=(0.23, 0.09 * side, 0.27))
        pupil = add(bpy.context.object, material("Pupil", (0.02, 0.02, 0.03), 0.05))
        pupil.scale = (0.025, 0.025, 0.035)
        parts += [eye, pupil]
        if kind == "horned":
            bpy.ops.mesh.primitive_cone_add(vertices=8, radius1=0.045, radius2=0.0, depth=0.16, location=(0.04, 0.12 * side, 0.43))
            horn = add(bpy.context.object, bumpy(noisy_material("Horn", (0.3, 0.26, 0.22), (0.62, 0.56, 0.48), 20.0, 2.0), 60.0, 0.3))
            horn.rotation_euler = (math.radians(-18.0 * side), 0.0, 0.0)
            parts.append(horn)
        else:
            # Feuille aplatie inclinée de chaque côté de la tige.
            bpy.ops.mesh.primitive_uv_sphere_add(segments=12, ring_count=8, location=(0.0, 0.09 * side, 0.5))
            leaf = add(bpy.context.object, bumpy(noisy_material("Leaf", (0.15, 0.45, 0.1), (0.32, 0.66, 0.2), 25.0, 2.0), 80.0, 0.2))
            leaf.scale = (0.05, 0.1, 0.02)
            leaf.rotation_euler = (math.radians(25.0 * side), 0.0, 0.0)
            parts.append(leaf)
    if kind == "spiky":
        # Échine : épines de plus en plus courtes vers la queue.
        thorn = bumpy(noisy_material("Thorn", (0.55, 0.5, 0.45), (0.8, 0.75, 0.68), 30.0, 3.0), 50.0, 0.3)
        for k in range(6):
            x = 0.16 - 0.07 * k
            bpy.ops.mesh.primitive_cone_add(vertices=6, radius1=0.04, radius2=0.0, depth=0.2 - 0.02 * k,
                                            location=(x, 0.0, 0.42 - 0.025 * k))
            spike = add(bpy.context.object, thorn)
            spike.rotation_euler = (0.0, math.radians(-25.0), 0.0)
            parts.append(spike)
    if kind == "mossy":
        # Dos couvert de touffes de mousse.
        moss = bumpy(noisy_material("BackMoss", (0.1, 0.26, 0.05), (0.24, 0.45, 0.1), 30.0, 9.0), 90.0, 0.6)
        rng = random.Random(81)
        for _ in range(9):
            bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, radius=rng.uniform(0.05, 0.08),
                                                  location=(rng.uniform(-0.15, 0.1), rng.uniform(-0.1, 0.1), rng.uniform(0.33, 0.37)))
            tuft = add(bpy.context.object, moss)
            tuft.scale.z = 0.6
            parts.append(tuft)
    if kind in ("horned", "spiky", "mossy"):
        bpy.ops.mesh.primitive_cone_add(vertices=8, radius1=0.06, radius2=0.0, depth=0.2, location=(-0.27, 0.0, 0.16))
        tail = add(bpy.context.object, skin)
        tail.rotation_euler = (0.0, math.radians(-110.0), 0.0)
        parts.append(tail)
    elif kind == "sprout":
        bpy.ops.mesh.primitive_cylinder_add(vertices=6, radius=0.015, depth=0.14, location=(0.0, 0.0, 0.44))
        parts.append(add(bpy.context.object, material("Stem", (0.2, 0.45, 0.15), 0.6)))
    for part in parts:
        part.parent = root
        for polygon in part.data.polygons:
            polygon.use_smooth = kind != "golem"
    angle = math.radians(45.0 - 45.0 * sector)
    root.rotation_euler = (0.0, 0.0, angle)
    root.location = (math.cos(angle) * lunge, math.sin(angle) * lunge, hop)
    size = 1.5
    root.scale = (size / math.sqrt(stretch), size / math.sqrt(stretch), size * stretch)


# Héros : (balancement des jambes, des bras, rebond, penchement, bras droit) en degrés / unités.
HERO_FRAMES = {
    "idle": [(0.0, 0.0, 0.0, 0.0, -15.0)],
    # Pas complet en 8 images : jambes et bras en cosinus, rebond à chaque appui.
    "run": [(32.0 * math.cos(i * math.pi / 4), -28.0 * math.cos(i * math.pi / 4), 0.03 * abs(math.sin(i * math.pi / 4)), 8.0, None)
            for i in range(8)],
    # Angle positif = main vers l'arrière : le coup passe par-dessus la tête.
    "pickup": [(0.0, 0.0, 0.0, -6.0, 150.0), (6.0, 0.0, 0.0, 6.0, 205.0), (12.0, 0.0, -0.02, 22.0, 275.0), (4.0, 0.0, 0.0, 10.0, 310.0)],
}


def joint(parent: bpy.types.Object, location: tuple) -> bpy.types.Object:
    """Pivot d'articulation : ses enfants tournent autour de lui."""
    pivot = bpy.data.objects.new("Joint", None)
    bpy.context.scene.collection.objects.link(pivot)
    pivot.parent, pivot.location = parent, location
    return pivot


def part(parent: bpy.types.Object, obj: bpy.types.Object) -> bpy.types.Object:
    obj.parent = parent
    return smooth(obj)


def hero(state: str, sector: int, frame: int, tunic_colors: tuple = ((0.05, 0.26, 0.09), (0.1, 0.36, 0.13)),
         axe: bool = True) -> bpy.types.Object:
    """Aventurier original : tunique verte, ceinture, bottes, sac à dos,
    hachette dans la main droite. Regarde vers +x avant rotation.
    Secteur 0 = vers la droite de l'écran, puis sens horaire.
    """
    bpy.context.scene.cycles.samples = 48
    legs_swing, arms_swing, bob, lean, right_arm = HERO_FRAMES[state][frame]
    root = bpy.data.objects.new("Hero", None)
    bpy.context.scene.collection.objects.link(root)
    skin = material("HeroSkin", (0.86, 0.64, 0.5), 0.6)
    tunic = fabric("Tunic", *tunic_colors)
    trousers = fabric("Trousers", (0.52, 0.44, 0.32), (0.64, 0.56, 0.42))
    leather = bumpy(material("Leather", (0.3, 0.17, 0.08), 0.55), 50.0, 0.2)
    hair = material("Hair", (0.25, 0.14, 0.07), 0.7)
    for side in (-1.0, 1.0):
        hip = joint(root, (0.0, 0.06 * side, 0.42))
        hip.rotation_euler = (0.0, math.radians(legs_swing * side), 0.0)
        bpy.ops.mesh.primitive_cylinder_add(vertices=12, radius=0.045, depth=0.34, location=(0.0, 0.0, -0.17))
        part(hip, add(bpy.context.object, trousers))
        bpy.ops.mesh.primitive_cylinder_add(vertices=12, radius=0.052, depth=0.14, location=(0.0, 0.0, -0.31))
        part(hip, add(bpy.context.object, leather))
        bpy.ops.mesh.primitive_uv_sphere_add(segments=12, ring_count=8, location=(0.035, 0.0, -0.375))
        boot = part(hip, add(bpy.context.object, leather))
        boot.scale = (0.085, 0.05, 0.035)
    torso = joint(root, (0.0, 0.0, 0.42))
    torso.rotation_euler = (0.0, math.radians(lean), 0.0)
    bpy.ops.mesh.primitive_cone_add(vertices=20, radius1=0.13, radius2=0.1, depth=0.34, location=(0.0, 0.0, 0.15))
    body = part(torso, add(bpy.context.object, tunic))
    body.scale = (1.0, 1.15, 1.0)
    bpy.ops.mesh.primitive_torus_add(major_radius=0.12, minor_radius=0.018, location=(0.0, 0.0, 0.05))
    belt = part(torso, add(bpy.context.object, leather))
    belt.scale = (1.0, 1.15, 1.0)
    gold = material("Buckle", (0.9, 0.7, 0.25), 0.3)
    gold.node_tree.nodes["Principled BSDF"].inputs["Metallic"].default_value = 1.0
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.13, 0.0, 0.05))
    buckle = part(torso, add(bpy.context.object, gold))
    buckle.scale = (0.01, 0.04, 0.035)
    # Sac à dos et rabat.
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(-0.15, 0.0, 0.2))
    pack = part(torso, add(bpy.context.object, leather))
    pack.scale = (0.09, 0.17, 0.2)
    bevel(pack, 0.02, 3)
    bpy.ops.mesh.primitive_uv_sphere_add(segments=12, ring_count=8, location=(-0.15, 0.0, 0.31))
    roll = part(torso, add(bpy.context.object, fabric("Bedroll", (0.5, 0.15, 0.1), (0.62, 0.22, 0.14))))
    roll.scale = (0.05, 0.17, 0.045)
    # Tête : visage, yeux, cheveux.
    bpy.ops.mesh.primitive_uv_sphere_add(segments=20, ring_count=14, location=(0.0, 0.0, 0.44))
    head = part(torso, add(bpy.context.object, skin))
    head.scale = (0.115, 0.11, 0.125)
    bpy.ops.mesh.primitive_uv_sphere_add(segments=20, ring_count=14, location=(-0.02, 0.0, 0.47))
    locks = part(torso, add(bpy.context.object, hair))
    locks.scale = (0.115, 0.12, 0.115)
    for side in (-1.0, 1.0):
        bpy.ops.mesh.primitive_uv_sphere_add(segments=8, ring_count=6, location=(0.107, 0.04 * side, 0.44))
        eye = part(torso, add(bpy.context.object, material("HeroEye", (0.05, 0.04, 0.03), 0.3)))
        eye.scale = (0.012, 0.012, 0.018)
    for side in (-1.0, 1.0):
        swing = right_arm if side < 0 and right_arm is not None else arms_swing * side
        shoulder = joint(torso, (0.0, 0.15 * side, 0.29))
        shoulder.rotation_euler = (math.radians(-8.0 * side), math.radians(swing), 0.0)
        bpy.ops.mesh.primitive_cylinder_add(vertices=12, radius=0.035, depth=0.26, location=(0.0, 0.0, -0.12))
        part(shoulder, add(bpy.context.object, tunic))
        bpy.ops.mesh.primitive_uv_sphere_add(segments=10, ring_count=8, location=(0.0, 0.0, -0.27))
        hand = part(shoulder, add(bpy.context.object, skin))
        hand.scale = (0.035, 0.035, 0.035)
        if side < 0 and axe:
            # Hachette tenue vers l'avant.
            bpy.ops.mesh.primitive_cylinder_add(vertices=8, radius=0.012, depth=0.26, location=(0.08, 0.0, -0.27),
                                                rotation=(0.0, math.radians(90.0), 0.0))
            part(shoulder, add(bpy.context.object, wood("AxeHandle", (0.45, 0.3, 0.15), (0.65, 0.46, 0.26))))
            steel = material("AxeHead", (0.7, 0.72, 0.75), 0.3)
            steel.node_tree.nodes["Principled BSDF"].inputs["Metallic"].default_value = 0.9
            bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.19, 0.0, -0.23))
            blade = part(shoulder, add(bpy.context.object, steel))
            blade.scale = (0.05, 0.012, 0.09)
    angle = math.radians(45.0 - 45.0 * sector)
    root.rotation_euler = (0.0, 0.0, angle)
    root.location = (0.0, 0.0, bob)
    root.scale = (1.15, 1.15, 1.15)
    return root


def steel() -> bpy.types.Material:
    mat = material("Steel", (0.72, 0.74, 0.78), 0.25)
    mat.node_tree.nodes["Principled BSDF"].inputs["Metallic"].default_value = 0.95
    return mat


def gold() -> bpy.types.Material:
    mat = material("Gold", (0.95, 0.7, 0.22), 0.3)
    mat.node_tree.nodes["Principled BSDF"].inputs["Metallic"].default_value = 1.0
    return mat


def glowing(name: str, color: tuple, strength: float) -> bpy.types.Material:
    mat = material(name, color, 0.2)
    bsdf = mat.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Emission Color"].default_value = (*color, 1.0)
    bsdf.inputs["Emission Strength"].default_value = strength
    return mat


# Icônes du sac : un objet centré vers z = 0.15, rendu en 128 x 128.
def icon_wood() -> None:
    bark, rings = log_materials()
    for x, y, z in [(0.0, -0.13, 0.08), (0.0, 0.13, 0.08), (0.0, 0.0, 0.22)]:
        log((x, y, z), "x", 0.7, 0.085, bark, rings)


def pine() -> None:
    """Sapin de la forêt de l'est : tronc d'écorce et étages d'aiguilles sombres."""
    rng = random.Random(71)
    bark = bumpy(noisy_material("PineTrunk", (0.14, 0.08, 0.05), (0.3, 0.2, 0.12), 18.0, 4.0), 40.0, 0.4)
    bpy.ops.mesh.primitive_cone_add(vertices=12, radius1=0.08, radius2=0.03, depth=1.2, location=(0.0, 0.0, 0.6))
    smooth(add(bpy.context.object, bark))
    needles = bumpy(noisy_material("Needles", (0.03, 0.14, 0.04), (0.14, 0.34, 0.1), 30.0, 5.0), 120.0, 0.8)
    for k, (z, radius) in enumerate([(0.42, 0.38), (0.63, 0.31), (0.83, 0.25), (1.01, 0.18), (1.17, 0.11)]):
        bpy.ops.mesh.primitive_cone_add(vertices=16, radius1=radius, radius2=0.0, depth=0.38, location=(0.0, 0.0, z))
        tier = smooth(add(bpy.context.object, needles))
        tier.rotation_euler = (rng.uniform(-0.05, 0.05), rng.uniform(-0.05, 0.05), k * 0.4)
        # Bord dentelé : les sommets du bas s'écartent au hasard.
        for vertex in tier.data.vertices:
            if vertex.co.z < 0.0:
                vertex.co.x *= rng.uniform(0.85, 1.15)
                vertex.co.y *= rng.uniform(0.85, 1.15)
                vertex.co.z -= rng.uniform(0.0, 0.06)


def crystal_cluster(scale: float = 1.0) -> None:
    """Grappe de cristaux turquoise lumineux sur un socle de pierre."""
    rng = random.Random(72)
    stone = bumpy(noisy_material("CrystalBase", (0.26, 0.26, 0.28), (0.48, 0.47, 0.46), 9.0, 6.0), 25.0, 0.5)
    blob((0.0, 0.0, 0.05 * scale), (0.28 * scale, 0.24 * scale, 0.1 * scale), stone, rng, 0.2)
    smooth(bpy.context.object)
    gem = glowing("Crystal", (0.1, 0.65, 0.7), 0.35)
    gem.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = 0.05
    for height, tilt, turn, offset in [(0.62, 0.0, 0.0, (0.0, 0.0)), (0.42, 0.6, 0.6, (0.16, 0.06)),
                                       (0.36, 0.65, 2.4, (-0.12, 0.1)), (0.3, 0.7, 4.2, (-0.06, -0.15)), (0.26, 0.75, 5.3, (0.1, -0.14))]:
        bpy.ops.mesh.primitive_cone_add(vertices=6, radius1=0.08 * scale, radius2=0.0, depth=height * scale,
                                        location=(offset[0] * scale, offset[1] * scale, 0.08 * scale + height * scale / 2))
        shard = add(bpy.context.object, gem)
        shard.rotation_euler = (math.cos(turn) * tilt, math.sin(turn) * tilt, rng.uniform(0.0, 1.0))


def icon_crystal() -> None:
    crystal_cluster(0.75)


def icon_stone() -> None:
    stone = bumpy(noisy_material("IconStone", (0.32, 0.32, 0.34), (0.6, 0.59, 0.58), 7.0, 3.0), 25.0, 0.5)
    clouds = bpy.data.textures.new("IconClouds", "CLOUDS")
    clouds.noise_scale = 0.5
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=4, location=(0.0, 0.0, 0.15))
    obj = smooth(add(bpy.context.object, stone))
    obj.scale = (0.3, 0.26, 0.22)
    displace = obj.modifiers.new("Displace", "DISPLACE")
    displace.texture, displace.strength, displace.mid_level = clouds, 0.4, 0.6


def icon_plank() -> None:
    grain = wood("IconPlank", (0.66, 0.48, 0.28), (0.86, 0.7, 0.48), 30.0)
    for i in range(3):
        box((0.0, 0.0, 0.04 + 0.075 * i), (0.75, 0.16, 0.06), grain, rot_z=35.0 * i - 35.0)


def icon_brick() -> None:
    brick = noisy_material("IconBrick", (0.5, 0.22, 0.14), (0.74, 0.38, 0.25), 18.0, 5.0)
    for x, y, z in [(0.0, -0.13, 0.06), (0.0, 0.13, 0.06), (0.0, 0.0, 0.18)]:
        box((x, y, z), (0.42, 0.22, 0.12), brick)


def icon_corn() -> None:
    bpy.ops.mesh.primitive_uv_sphere_add(segments=20, ring_count=14, location=(0.0, 0.0, 0.15))
    cob = smooth(add(bpy.context.object, bumpy(noisy_material("IconCob", (0.85, 0.6, 0.1), (1.0, 0.85, 0.3), 80.0, 1.0), 120.0, 0.6)))
    cob.scale = (0.38, 0.12, 0.12)
    husk = material("Husk", (0.45, 0.6, 0.22), 0.6)
    for side in (-1.0, 1.0):
        bpy.ops.mesh.primitive_uv_sphere_add(segments=16, ring_count=10, location=(-0.2, 0.08 * side, 0.15))
        leaf = smooth(add(bpy.context.object, husk))
        leaf.scale = (0.32, 0.06, 0.02)
        leaf.rotation_euler = (math.radians(70.0 * side), 0.0, math.radians(15.0 * side))


def icon_spirit() -> None:
    bpy.ops.mesh.primitive_uv_sphere_add(segments=24, ring_count=16, location=(0.0, 0.0, 0.18))
    smooth(add(bpy.context.object, glowing("SpiritCore", (0.2, 0.85, 0.3), 1.2))).scale = (0.2,) * 3
    # Deux yeux sombres : l'esprit est la créature capturée.
    for side in (-1.0, 1.0):
        bpy.ops.mesh.primitive_uv_sphere_add(segments=10, ring_count=8, location=(0.13, -0.13 + 0.07 * side, 0.22))
        smooth(add(bpy.context.object, material("SpiritEye", (0.02, 0.05, 0.03), 0.3))).scale = (0.03, 0.03, 0.04)
    for k in range(3):
        turn = k * math.tau / 3.0
        bpy.ops.mesh.primitive_uv_sphere_add(segments=10, ring_count=8,
                                             location=(math.cos(turn) * 0.33, math.sin(turn) * 0.33, 0.18 + 0.06 * k))
        smooth(add(bpy.context.object, glowing("Wisp", (0.5, 1.0, 0.6), 2.0))).scale = (0.035,) * 3


def icon_sword() -> None:
    root = bpy.data.objects.new("Sword", None)
    bpy.context.scene.collection.objects.link(root)
    for location, size, mat in [((0.12, 0.0, 0.0), (0.55, 0.07, 0.015), steel()), ((-0.17, 0.0, 0.0), (0.03, 0.22, 0.04), gold()),
                                ((-0.27, 0.0, 0.0), (0.16, 0.04, 0.04), material("Grip", (0.25, 0.13, 0.06), 0.6))]:
        box(location, size, mat).parent = root
    bpy.ops.mesh.primitive_cone_add(vertices=4, radius1=0.05, depth=0.1, location=(0.44, 0.0, 0.0), rotation=(0.0, math.radians(90.0), math.radians(45.0)))
    tip = add(bpy.context.object, steel())
    tip.scale = (0.3, 1.0, 1.0)
    tip.parent = root
    bpy.ops.mesh.primitive_uv_sphere_add(segments=12, ring_count=8, location=(-0.37, 0.0, 0.0))
    smooth(add(bpy.context.object, gold())).scale = (0.035,) * 3
    bpy.context.object.parent = root
    root.location = (0.0, 0.0, 0.15)
    # Lame en travers de l'écran, pointe vers le haut à droite.
    root.rotation_euler = (0.0, math.radians(-30.0), math.radians(45.0))


def icon_breastplate() -> None:
    """Plastron : torse d'acier, arête centrale, épaulières, ceinture de cuir."""
    root = bpy.data.objects.new("Plate", None)
    bpy.context.scene.collection.objects.link(root)
    bpy.ops.mesh.primitive_cylinder_add(vertices=32, radius=0.2, depth=0.36, location=(0.0, 0.0, 0.0))
    plate = smooth(add(bpy.context.object, steel()))
    plate.scale = (0.7, 1.1, 1.0)
    bevel(plate, 0.05, 4).parent = root
    box((0.14, 0.0, 0.02), (0.03, 0.04, 0.3), steel()).parent = root
    leather = bumpy(material("PlateLeather", (0.32, 0.18, 0.08), 0.55), 50.0, 0.2)
    bpy.ops.mesh.primitive_torus_add(major_radius=0.2, minor_radius=0.025, location=(0.0, 0.0, -0.15))
    belt = add(bpy.context.object, leather)
    belt.scale, belt.parent = (0.72, 1.12, 1.0), root
    for side in (-1.0, 1.0):
        bpy.ops.mesh.primitive_uv_sphere_add(segments=16, ring_count=10, location=(0.0, 0.2 * side, 0.18))
        pauldron = smooth(add(bpy.context.object, steel()))
        pauldron.scale, pauldron.parent = (0.13, 0.11, 0.07), root
        bpy.ops.mesh.primitive_uv_sphere_add(segments=10, ring_count=8, location=(0.14, 0.1 * side, 0.1))
        rivet = smooth(add(bpy.context.object, gold()))
        rivet.scale, rivet.parent = (0.018,) * 3, root
    # Le devant (+x) face à la caméra.
    root.location = (0.0, 0.0, 0.16)
    root.rotation_euler = (0.0, 0.0, math.radians(-45.0))


def icon_amulet() -> None:
    bpy.ops.mesh.primitive_torus_add(major_radius=0.25, minor_radius=0.012, location=(0.0, 0.0, 0.06))
    add(bpy.context.object, gold())
    bpy.ops.mesh.primitive_torus_add(major_radius=0.1, minor_radius=0.025, location=(0.22, -0.12, 0.12),
                                     rotation=(math.radians(60.0), 0.0, math.radians(30.0)))
    add(bpy.context.object, gold())
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, location=(0.22, -0.12, 0.12))
    gem = add(bpy.context.object, glowing("Gem", (0.65, 0.25, 0.95), 0.8))
    gem.scale = (0.08,) * 3
    gem.rotation_euler = (math.radians(60.0), 0.0, math.radians(30.0))


def icon_crystal_amulet() -> None:
    """Amulette de cristal : chaîne et serti d'argent, cristal turquoise taillé."""
    silver = material("Silver", (0.8, 0.82, 0.86), 0.25)
    silver.node_tree.nodes["Principled BSDF"].inputs["Metallic"].default_value = 1.0
    bpy.ops.mesh.primitive_torus_add(major_radius=0.25, minor_radius=0.012, location=(0.0, 0.0, 0.06))
    add(bpy.context.object, silver)
    gem = glowing("AmuletGem", (0.1, 0.65, 0.7), 0.8)
    gem.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = 0.05
    bpy.ops.mesh.primitive_torus_add(major_radius=0.1, minor_radius=0.02, location=(0.22, -0.12, 0.12),
                                     rotation=(math.radians(60.0), 0.0, math.radians(30.0)))
    add(bpy.context.object, silver)
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, location=(0.22, -0.12, 0.12))
    cut = add(bpy.context.object, gem)
    cut.scale = (0.085, 0.085, 0.12)
    cut.rotation_euler = (math.radians(60.0), 0.0, math.radians(30.0))


def stripes(name: str, a: tuple, b: tuple, scale: float) -> bpy.types.Material:
    """Toile rayée : bandes nettes entre deux couleurs."""
    mat = fabric(name, a, a)
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    wave = nodes.new("ShaderNodeTexWave")
    wave.bands_direction = "Y"
    wave.inputs["Scale"].default_value = scale
    ramp = nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.interpolation = "CONSTANT"
    ramp.color_ramp.elements[0].color = (*a, 1.0)
    ramp.color_ramp.elements[1].position = 0.5
    ramp.color_ramp.elements[1].color = (*b, 1.0)
    links.new(nodes.new("ShaderNodeTexCoord").outputs["Object"], wave.inputs["Vector"])
    links.new(wave.outputs["Fac"], ramp.inputs["Fac"])
    links.new(ramp.outputs["Color"], nodes["Principled BSDF"].inputs["Base Color"])
    return mat


def merchant() -> None:
    """Étal du marchand : comptoir, auvent rayé, marchandises, marchand derrière."""
    post = wood("StallPost", (0.3, 0.19, 0.09), (0.46, 0.31, 0.17))
    # Pas de poteau à l'avant : le marchand reste visible sous le dais.
    for x, y in [(0.4, 0.4), (-0.4, 0.4), (-0.4, -0.4)]:
        box((x, y, 0.65), (0.06, 0.06, 1.3), post)
    # Comptoir sur les deux faces vues par la caméra (+x et -y).
    counter = wood("Counter", (0.45, 0.3, 0.15), (0.66, 0.48, 0.27))
    box((0.3, 0.0, 0.2), (0.14, 0.8, 0.4), counter)
    box((0.0, -0.3, 0.2), (0.6, 0.14, 0.4), counter)
    top = wood("CounterTop", (0.55, 0.38, 0.2), (0.75, 0.56, 0.32))
    box((0.3, 0.0, 0.42), (0.18, 0.86, 0.04), top)
    box((0.0, -0.3, 0.42), (0.66, 0.18, 0.04), top)
    # Dais rayé sur l'arrière de l'étal, incliné vers l'avant.
    bpy.ops.mesh.primitive_plane_add(size=1.0, location=(-0.12, 0.12, 1.32))
    awning = add(bpy.context.object, stripes("Awning", (0.75, 0.12, 0.1), (0.95, 0.9, 0.8), 2.5))
    awning.scale = (0.8, 0.8, 1.0)
    awning.rotation_euler = (math.radians(-10.0), math.radians(10.0), 0.0)
    awning.modifiers.new("Solid", "SOLIDIFY").thickness = 0.02
    # Marchandises : pommes, sac de grain, caisse, pièces.
    rng = random.Random(31)
    apple = material("Apple", (0.7, 0.08, 0.06), 0.35)
    for _ in range(9):
        bpy.ops.mesh.primitive_uv_sphere_add(segments=10, ring_count=8,
                                             location=(0.3 + rng.uniform(-0.05, 0.05), -0.25 + rng.uniform(-0.08, 0.08), 0.47))
        smooth(add(bpy.context.object, apple)).scale = (0.03,) * 3
    bpy.ops.mesh.primitive_uv_sphere_add(segments=16, ring_count=10, location=(0.3, 0.22, 0.5))
    sack = smooth(add(bpy.context.object, fabric("Sack", (0.6, 0.5, 0.33), (0.72, 0.62, 0.42))))
    sack.scale = (0.08, 0.08, 0.1)
    box((-0.15, -0.3, 0.5), (0.14, 0.12, 0.12), wood("Crate", (0.5, 0.36, 0.2), (0.7, 0.54, 0.32)))
    for i in range(4):
        bpy.ops.mesh.primitive_cylinder_add(vertices=16, radius=0.025, depth=0.006, location=(0.08 + 0.02 * i, -0.28, 0.443 + 0.006 * i))
        add(bpy.context.object, gold())
    # Marchand derrière le comptoir, tourné vers l'avant (+x, -y).
    keeper = hero("idle", 0, 0, ((0.35, 0.12, 0.3), (0.48, 0.2, 0.4)), axe=False)
    keeper.location = (-0.12, 0.12, 0.0)
    keeper.rotation_euler = (0.0, 0.0, math.radians(-45.0))


def icon_coin() -> None:
    for i in range(4):
        bpy.ops.mesh.primitive_cylinder_add(vertices=32, radius=0.2, depth=0.05,
                                            location=(0.04 * i - 0.06, 0.03 * i, 0.03 + 0.055 * i))
        coin = add(bpy.context.object, gold())
        bevel(coin, 0.012, 3)


def fx_butterfly(raise_deg: float = 0.0) -> None:
    """Papillon vu de haut : corps sombre, quatre ailes orangées bordées de noir, ocelles blancs.
    raise_deg relève les ailes autour du corps (battement)."""
    body = material("ButterflyBody", (0.05, 0.04, 0.04), 0.6)
    bpy.ops.mesh.primitive_uv_sphere_add(segments=10, ring_count=6, location=(0.0, 0.0, 0.1))
    smooth(add(bpy.context.object, body)).scale = (0.03, 0.2, 0.03)
    edge = material("WingEdge", (0.03, 0.02, 0.02), 0.7)
    wing = material("Wing", (0.95, 0.45, 0.08), 0.6)
    spot = material("WingSpot", (0.95, 0.93, 0.85), 0.6)
    for side in (-1.0, 1.0):
        pivot = joint(None, (0.0, 0.0, 0.1))
        for y, size, turn in ((0.08, (0.22, 0.15), 25.0), (-0.1, (0.15, 0.11), -20.0)):
            x = side * size[0] * 0.85
            for mat, grow, z in ((edge, 1.0, 0.0), (wing, 0.8, 0.006)):
                bpy.ops.mesh.primitive_cylinder_add(vertices=24, radius=1.0, depth=0.01, location=(x, y, z),
                                                    rotation=(0.0, 0.0, side * math.radians(turn)))
                part(pivot, add(bpy.context.object, mat)).scale = (size[0] * grow, size[1] * grow, 1.0)
            bpy.ops.mesh.primitive_cylinder_add(vertices=12, radius=0.028, depth=0.01, location=(x * 1.35, y, 0.012))
            part(pivot, add(bpy.context.object, spot))
        pivot.rotation_euler = (0.0, -side * math.radians(raise_deg), 0.0)


def fx_firefly() -> None:
    """Luciole : petit corps sombre, abdomen qui luit vert-jaune."""
    bpy.ops.mesh.primitive_uv_sphere_add(segments=10, ring_count=6, location=(0.0, 0.08, 0.1))
    smooth(add(bpy.context.object, material("FireflyBody", (0.06, 0.05, 0.03), 0.6))).scale = (0.07, 0.1, 0.06)
    bpy.ops.mesh.primitive_uv_sphere_add(segments=14, ring_count=8, location=(0.0, -0.1, 0.1))
    smooth(add(bpy.context.object, glowing("FireflyGlow", (0.75, 1.0, 0.25), 1.2))).scale = (0.12, 0.16, 0.1)


def fx_smoke() -> None:
    """Bouffée de fumée : boules grises douces agglutinées, plus claires sur le dessus."""
    rng = random.Random(61)
    puff = material("Smoke", (0.72, 0.72, 0.74), 1.0)
    for _ in range(7):
        bpy.ops.mesh.primitive_uv_sphere_add(segments=16, ring_count=10,
                                             location=(rng.uniform(-0.12, 0.12), rng.uniform(-0.12, 0.12), rng.uniform(0.05, 0.2)))
        smooth(add(bpy.context.object, puff)).scale = (rng.uniform(0.1, 0.16),) * 3


ICONS = {"fx/butterfly_0": fx_butterfly, "fx/butterfly_1": lambda: fx_butterfly(55.0), "fx/firefly": fx_firefly, "fx/smoke": fx_smoke, "icons/piece": icon_coin, "icons/bois": icon_wood, "icons/pierre": icon_stone, "icons/planche": icon_plank, "icons/brique": icon_brick,
         "icons/mais": icon_corn, "icons/esprit": icon_spirit, "icons/epee": icon_sword, "icons/plastron": icon_breastplate,
         "icons/amulette": icon_amulet, "icons/amulette_cristal": icon_crystal_amulet, "icons/cristal": icon_crystal}
ICON_SIZE = 128


def icon_camera() -> None:
    """Recadre la caméra isométrique sur un objet de sac, en carré."""
    scene = bpy.context.scene
    scene.render.resolution_x = scene.render.resolution_y = ICON_SIZE
    scene.cycles.samples = 64
    camera = scene.camera
    camera.data.ortho_scale = 1.05
    camera.data.shift_y = 0.0
    camera.location = camera.rotation_euler.to_matrix() @ Vector((0.0, 0.0, 20.0)) + Vector((0.0, 0.0, 0.15))


def _hero_assets(folder: str = "hero", **style) -> dict:
    return {f"{folder}/{state}_{sector}_{frame}": (lambda s=state, k=sector, f=frame: hero(s, k, f, **style))
            for state, frames in HERO_FRAMES.items() for sector in range(8) for frame in range(len(frames))}


def house() -> None:
    """Chaumière : soubassement de pierre, murs à colombages, toit de chaume,
    cheminée, porte et fenêtre éclairée sur les faces vues par la caméra."""
    rng = random.Random(41)
    stone = bumpy(noisy_material("HouseStone", (0.36, 0.35, 0.34), (0.58, 0.56, 0.52), 10.0, 3.0), 30.0, 0.5)
    plaster = bumpy(noisy_material("Plaster", (0.82, 0.76, 0.64), (0.92, 0.88, 0.78), 6.0, 1.0), 40.0, 0.15)
    beam = wood("Beam", (0.22, 0.13, 0.07), (0.34, 0.21, 0.11))
    box((0.0, 0.0, 0.08), (0.84, 0.74, 0.16), stone)
    box((0.0, 0.0, 0.42), (0.8, 0.7, 0.52), plaster)
    # Colombages : poteaux d'angle, sablière, croix sur la façade avant (+x).
    for x, y in [(0.4, 0.35), (0.4, -0.35), (-0.4, 0.35), (-0.4, -0.35)]:
        box((x, y, 0.42), (0.05, 0.05, 0.54), beam)
    box((0.0, -0.355, 0.66), (0.82, 0.04, 0.05), beam)
    box((0.405, 0.0, 0.66), (0.04, 0.72, 0.05), beam)
    for sign in (-1.0, 1.0):
        brace = box((0.405, 0.2, 0.42), (0.03, 0.04, 0.5), beam)
        brace.rotation_euler = (math.radians(30.0 * sign), 0.0, 0.0)
    # Porte sur la façade -y, fenêtre éclairée sur la façade +x.
    box((-0.1, -0.36, 0.33), (0.2, 0.03, 0.34), wood("HouseDoor", (0.3, 0.18, 0.09), (0.45, 0.28, 0.14)))
    box((0.0, -0.375, 0.35), (0.02, 0.01, 0.02), gold())
    box((0.41, -0.15, 0.45), (0.02, 0.16, 0.14), glowing("Window", (1.0, 0.75, 0.4), 1.0))
    box((0.415, -0.15, 0.45), (0.02, 0.02, 0.16), beam)
    # Toit de chaume : deux pans épais, faîtage le long de x.
    thatch = bumpy(noisy_material("Thatch", (0.5, 0.38, 0.18), (0.72, 0.58, 0.32), 30.0, 2.0), 90.0, 0.6)
    for side in (-1.0, 1.0):
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, 0.22 * side, 0.86))
        roof = add(bpy.context.object, thatch)
        roof.scale = (1.0, 0.56, 0.1)
        roof.rotation_euler = (math.radians(-38.0 * side), 0.0, 0.0)
        bevel(roof, 0.04, 3)
    for side in (-1.0, 1.0):
        # Pignons : triangles d'enduit entre le haut des murs et le faîtage.
        x = 0.39 * side
        mesh = bpy.data.meshes.new("Gable")
        mesh.from_pydata([(x, -0.35, 0.68), (x, 0.35, 0.68), (x, 0.0, 0.95)], [], [(0, 1, 2)])
        gable = bpy.data.objects.new("Gable", mesh)
        bpy.context.scene.collection.objects.link(gable)
        add(gable, plaster).modifiers.new("Solid", "SOLIDIFY").thickness = 0.02
    box((-0.2, 0.2, 1.0), (0.12, 0.12, 0.4), stone)
    # Pots de fleurs devant la porte.
    for x in (0.12, 0.25):
        bpy.ops.mesh.primitive_cylinder_add(vertices=10, radius=0.04, depth=0.06, location=(x, -0.44, 0.03))
        add(bpy.context.object, material("Pot", (0.6, 0.3, 0.18), 0.8))
        blob((x, -0.44, 0.08), (0.05, 0.05, 0.04), material("Bush", (0.15, 0.4, 0.1), 0.7), rng, 0.2)
        blob((x, -0.44, 0.11), (0.015, 0.015, 0.015), material("Bloom", (0.9, 0.3, 0.5), 0.5), rng, 0.1)


# Décors bas posés sur le sol (sans dalle), dessinés par le sol du jeu.
def decor_fern() -> None:
    rng = random.Random(51)
    frond = bumpy(noisy_material("Fern", (0.08, 0.3, 0.06), (0.2, 0.48, 0.12), 20.0, 1.0), 60.0, 0.3)
    for k in range(9):
        turn = k * math.tau / 9.0 + rng.uniform(-0.2, 0.2)
        bpy.ops.mesh.primitive_uv_sphere_add(segments=10, ring_count=6, location=(math.cos(turn) * 0.12, math.sin(turn) * 0.12, 0.07))
        leaf = smooth(add(bpy.context.object, frond))
        leaf.scale = (0.14, 0.035, 0.01)
        leaf.rotation_euler = (0.0, math.radians(-25.0), turn)


def decor_mushrooms() -> None:
    rng = random.Random(52)
    cap = bumpy(noisy_material("Cap", (0.6, 0.12, 0.08), (0.8, 0.22, 0.12), 30.0, 1.0), 40.0, 0.2)
    stem = material("MushStem", (0.9, 0.86, 0.76), 0.6)
    spots = material("Spots", (0.98, 0.97, 0.92), 0.5)
    for _ in range(5):
        x, y, h = rng.uniform(-0.2, 0.2), rng.uniform(-0.2, 0.2), rng.uniform(0.05, 0.1)
        bpy.ops.mesh.primitive_cylinder_add(vertices=10, radius=0.015, depth=h, location=(x, y, h / 2.0))
        add(bpy.context.object, stem)
        bpy.ops.mesh.primitive_uv_sphere_add(segments=14, ring_count=8, location=(x, y, h))
        top = smooth(add(bpy.context.object, cap))
        top.scale = (0.045, 0.045, 0.025)
        bpy.ops.mesh.primitive_uv_sphere_add(segments=6, ring_count=4, location=(x + 0.02, y - 0.015, h + 0.02))
        smooth(add(bpy.context.object, spots)).scale = (0.008,) * 3


def glow_mushrooms(lit: bool) -> None:
    """Champignons de la forêt de l'est : pieds pâles, chapeaux bleu-violet en cloche,
    lamelles et points qui luisent turquoise la nuit."""
    rng = random.Random(57)
    stem = material("GlowStem", (0.82, 0.84, 0.9), 0.6)
    cap = bumpy(noisy_material("GlowCap", (0.16, 0.12, 0.42), (0.3, 0.24, 0.62), 25.0, 2.0), 40.0, 0.2)
    light = (0.35, 0.95, 0.95)
    glow = glowing("GlowSpot", light, 2.2 if lit else 0.0)
    if not lit:
        glow.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.5, 0.75, 0.78, 1.0)
    if lit:
        cap.node_tree.nodes["Principled BSDF"].inputs["Emission Color"].default_value = (0.35, 0.3, 0.95, 1.0)
        cap.node_tree.nodes["Principled BSDF"].inputs["Emission Strength"].default_value = 0.6
    moss = noisy_material("GlowMoss", (0.08, 0.2, 0.06), (0.18, 0.34, 0.1), 30.0, 5.0)
    blob((0.0, 0.0, 0.0), (0.2, 0.17, 0.03), moss, rng, 0.25)
    for x, y, h, r in [(0.0, 0.0, 0.2, 0.08), (0.11, 0.07, 0.13, 0.055), (-0.1, 0.06, 0.1, 0.045),
                       (0.05, -0.11, 0.08, 0.04), (-0.07, -0.08, 0.15, 0.06)]:
        bpy.ops.mesh.primitive_cylinder_add(vertices=10, radius=r * 0.22, depth=h, location=(x, y, h / 2.0))
        add(bpy.context.object, stem).rotation_euler = (rng.uniform(-0.12, 0.12), rng.uniform(-0.12, 0.12), 0.0)
        bpy.ops.mesh.primitive_uv_sphere_add(segments=16, ring_count=8, location=(x, y, h))
        top = smooth(add(bpy.context.object, cap))
        top.scale = (r, r, r * 0.7)
        # Lamelles : disque lumineux sous le chapeau.
        bpy.ops.mesh.primitive_cylinder_add(vertices=16, radius=r * 0.92, depth=0.006, location=(x, y, h - 0.004))
        add(bpy.context.object, glow)
        for _ in range(3):
            a, e = rng.uniform(0.0, 2 * math.pi), rng.uniform(0.35, 0.9)
            bpy.ops.mesh.primitive_uv_sphere_add(segments=6, ring_count=4,
                                                 location=(x + r * math.cos(a) * math.cos(e), y + r * math.sin(a) * math.cos(e), h + r * 0.7 * math.sin(e)))
            smooth(add(bpy.context.object, glow)).scale = (r * 0.18,) * 3


def decor_stump() -> None:
    bark, rings = log_materials()
    bpy.ops.mesh.primitive_cylinder_add(vertices=14, radius=0.11, depth=0.12, location=(0.0, 0.0, 0.06))
    stump = add(bpy.context.object, bark)
    stump.data.materials.append(rings)
    for polygon in stump.data.polygons:
        polygon.material_index = 1 if polygon.normal.z > 0.9 else 0
    moss = noisy_material("StumpMoss", (0.12, 0.28, 0.06), (0.25, 0.42, 0.1), 30.0, 1.0)
    blob((-0.08, 0.06, 0.07), (0.06, 0.05, 0.04), moss, random.Random(53), 0.3)


def decor_flowers() -> None:
    rng = random.Random(54)
    stem = material("FlowerStem", (0.2, 0.45, 0.12), 0.6)
    petals = [material("PetalBlue", (0.35, 0.45, 0.95), 0.5), material("PetalYellow", (1.0, 0.82, 0.2), 0.5),
              material("PetalWhite", (0.96, 0.96, 0.92), 0.5)]
    for _ in range(12):
        x, y, h = rng.uniform(-0.25, 0.25), rng.uniform(-0.25, 0.25), rng.uniform(0.05, 0.11)
        bpy.ops.mesh.primitive_cylinder_add(vertices=5, radius=0.005, depth=h, location=(x, y, h / 2.0))
        add(bpy.context.object, stem)
        bpy.ops.mesh.primitive_uv_sphere_add(segments=8, ring_count=6, location=(x, y, h))
        smooth(add(bpy.context.object, rng.choice(petals))).scale = (0.022, 0.022, 0.01)


def decor_pebbles() -> None:
    rng = random.Random(55)
    stone = noisy_material("Pebbles", (0.36, 0.34, 0.32), (0.6, 0.58, 0.55), 20.0, 2.0)
    for _ in range(6):
        blob((rng.uniform(-0.22, 0.22), rng.uniform(-0.22, 0.22), 0.0), (rng.uniform(0.03, 0.07),) * 2 + (0.03,), stone, rng, 0.25)
        smooth(bpy.context.object)


def beam(start: Vector, end: Vector, radius: float, mat: bpy.types.Material) -> None:
    """Cylindre lumineux tendu entre deux points."""
    direction = end - start
    bpy.ops.mesh.primitive_cylinder_add(vertices=8, radius=radius, depth=direction.length, location=(start + end) / 2)
    bpy.context.object.rotation_euler = direction.to_track_quat("Z", "Y").to_euler()
    add(bpy.context.object, mat)


# Effets de sorts : sprites lumineux posés au centre de la case visée.
def fx_bolt() -> None:
    """Éclair : zigzag tombant du ciel, gerbe d'étincelles au sol."""
    rng = random.Random(61)
    core = glowing("BoltCore", (0.75, 0.9, 1.0), 3.0)
    glow = glowing("BoltGlow", (0.2, 0.45, 1.0), 1.5)
    points = [Vector((0.0, 0.0, 0.0))]
    for i in range(1, 9):
        points.append(Vector((rng.uniform(-0.12, 0.12), rng.uniform(-0.12, 0.12), i * 0.24)))
    for start, end in zip(points, points[1:]):
        beam(start, end, 0.025, core)
        beam(start, end, 0.05, glow)
    # Branche secondaire.
    beam(points[5], points[5] + Vector((0.25, -0.1, -0.3)), 0.018, core)
    for i in range(10):
        angle = i * math.tau / 10 + rng.uniform(-0.2, 0.2)
        tip = Vector((math.cos(angle) * 0.3, math.sin(angle) * 0.3, rng.uniform(0.05, 0.2)))
        beam(Vector((0.0, 0.0, 0.02)), tip, 0.012, glow)


def fx_heal() -> None:
    """Soin : anneau vert au sol et feuilles de lumière qui montent en spirale."""
    rng = random.Random(62)
    green = glowing("HealGlow", (0.25, 0.95, 0.35), 1.5)
    pale = glowing("HealCore", (0.8, 1.0, 0.7), 2.5)
    bpy.ops.mesh.primitive_torus_add(major_radius=0.38, minor_radius=0.025, location=(0.0, 0.0, 0.02))
    add(bpy.context.object, green)
    for i in range(14):
        angle = i * 0.9
        height = 0.1 + i * 0.09
        radius = 0.32 - i * 0.015
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, radius=0.045 - i * 0.002,
                                              location=(math.cos(angle) * radius, math.sin(angle) * radius, height))
        leaf = add(bpy.context.object, pale if i % 3 == 0 else green)
        leaf.scale = (1.0, 0.5, 1.6)
        leaf.rotation_euler = (rng.uniform(-0.5, 0.5), rng.uniform(-0.5, 0.5), angle)
    # Croix de soin flottante au-dessus du cercle.
    for size in [(0.06, 0.06, 0.22), (0.22, 0.06, 0.06)]:
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, 0.0, 1.55))
        cross = add(bpy.context.object, pale)
        cross.scale = size
        cross.rotation_euler = (0.0, 0.0, math.radians(45.0))


def fx_summon() -> None:
    """Renfort : cercle runique violet et colonnes de lumière."""
    violet = glowing("SummonGlow", (0.55, 0.25, 1.0), 1.5)
    pale = glowing("SummonCore", (0.85, 0.7, 1.0), 2.5)
    for radius in (0.42, 0.32):
        bpy.ops.mesh.primitive_torus_add(major_radius=radius, minor_radius=0.018, location=(0.0, 0.0, 0.02))
        add(bpy.context.object, violet)
    # Étoile à six branches inscrite dans le cercle intérieur.
    corners = [Vector((math.cos(i * math.tau / 6) * 0.32, math.sin(i * math.tau / 6) * 0.32, 0.02)) for i in range(6)]
    for i in range(6):
        beam(corners[i], corners[(i + 2) % 6], 0.012, pale)
    for i in range(6):
        angle = i * math.tau / 6 + math.tau / 12
        bpy.ops.mesh.primitive_cube_add(size=0.05, location=(math.cos(angle) * 0.37, math.sin(angle) * 0.37, 0.03))
        add(bpy.context.object, pale).rotation_euler = (0.0, 0.0, angle)
        beam(Vector((math.cos(angle) * 0.37, math.sin(angle) * 0.37, 0.05)),
             Vector((math.cos(angle) * 0.37, math.sin(angle) * 0.37, 0.5 + 0.25 * (i % 2))), 0.01, violet)


def shadow() -> None:
    """Ombre douce posée sous les personnages : une boule invisible à la caméra
    projette son ombre sur un sol « attrape-ombre » ; seule l'ombre est rendue."""
    scene = bpy.context.scene
    bpy.data.objects.remove(bpy.data.objects["Fill"])
    sun = bpy.data.objects["Sun"]
    sun.rotation_euler = (0.0, 0.0, 0.0)
    sun.data.angle = math.radians(40.0)
    scene.world.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.0
    # Sol juste assez grand pour l'ombre : ailleurs, le débruitage laisserait un voile.
    bpy.ops.mesh.primitive_circle_add(vertices=32, radius=0.45, fill_type="NGON")
    bpy.context.object.is_shadow_catcher = True
    bpy.ops.mesh.primitive_uv_sphere_add(radius=0.2, location=(0.0, 0.0, 0.3))
    blocker = bpy.context.object
    blocker.scale = (1.0, 1.0, 0.6)
    blocker.visible_camera = False


def _creature_assets(kind: str, folder: str) -> dict:
    return {f"{folder}/{state}_{sector}_{frame}": (lambda s=state, k=sector, f=frame: creature(s, k, f, kind))
            for state, frames in CREATURE_FRAMES.items() for sector in range(8) for frame in range(len(frames))}


ASSETS = _creature_assets("horned", "creature") | _creature_assets("sprout", "sprout") | _creature_assets("golem", "golem") | _creature_assets("spiky", "spiky") | _creature_assets("mossy", "mossy") | _hero_assets() | _hero_assets("villager", tunic_colors=((0.08, 0.16, 0.38), (0.14, 0.26, 0.5)), axe=False) | {
    "altar_summon": lambda: altar((0.55, 0.3, 0.95)), "altar_guard": lambda: altar((1.0, 0.7, 0.15)),
    "altar_spirit": lambda: altar((0.25, 0.9, 0.4)), "altar_carrier": lambda: altar((1.0, 0.45, 0.1)),
    "grass_0": lambda: grass(0), "grass_1": lambda: grass(1), "grass_2": lambda: grass(2), "grass_3": lambda: grass(3),
    "path": path, "sand_0": lambda: sand(0), "sand_1": lambda: sand(1), "water": water, "water_1": lambda: water(1), "water_2": lambda: water(2), "water_3": lambda: water(3), "dirt_0": lambda: dirt(0), "dirt_1": lambda: dirt(1), "tree": tree, "rock": rock,
    "sawmill": sawmill, "stonecutter": stonecutter, "bridge": bridge, "bridge_y": lambda: bridge(True), "fence_post": fence_post, **{f"fence_arm_{k}": (lambda k=k: fence_arm(k)) for k in range(4)}, "duck_0": duck, "duck_1": lambda: duck(60.0), "duck_2": lambda: duck(-10.0), "rabbit_0": lambda: rabbit(False), "rabbit_1": lambda: rabbit(True), "well": well, "gemcutter": gemcutter, "chest": chest, "workbench": workbench,
    "bed": bed, "field": field, "wall": wall, "door": door, "merchant": merchant, "house": house,
    "decor/fern": decor_fern, "decor/mushrooms": decor_mushrooms, "decor/stump": decor_stump,
    "decor/flowers": decor_flowers, "glow_mushrooms": lambda: glow_mushrooms(False), "glow_mushrooms_lit": lambda: glow_mushrooms(True), "decor/pebbles": decor_pebbles,
    "pine": pine, "crystal": crystal_cluster, "shadow": shadow,
    "lantern": lambda: lantern(False), "lantern_lit": lambda: lantern(True),
    "campfire": lambda: campfire(False), "campfire_lit": lambda: campfire(True),
    "fx/bolt": fx_bolt, "fx/heal": fx_heal, "fx/summon": fx_summon,
}

if __name__ == "__main__":
    names = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else list(ASSETS) + list(ICONS)
    OUT.mkdir(parents=True, exist_ok=True)
    for name in names:
        reset()
        if name in ICONS:
            icon_camera()
            ICONS[name]()
            (OUT / f"{name}.png").parent.mkdir(parents=True, exist_ok=True)
            bpy.context.scene.render.filepath = str(OUT / f"{name}.png")
            bpy.ops.render.render(write_still=True)
            # Auto-vérification : l'objet tient dans l'icône sans toucher les bords.
            alpha = list(bpy.data.images.load(str(OUT / f"{name}.png")).pixels)[3::4]
            edges = [alpha[i] for i in range(ICON_SIZE)] + [alpha[-1 - i] for i in range(ICON_SIZE)]
            edges += [alpha[r * ICON_SIZE] for r in range(ICON_SIZE)] + [alpha[r * ICON_SIZE + ICON_SIZE - 1] for r in range(ICON_SIZE)]
            assert max(alpha) > 0.5 and max(edges) < 0.5, f"{name} : icône vide ou coupée"
            print(f"RENDU {name}")
            continue
        ASSETS[name]()
        (OUT / f"{name}.png").parent.mkdir(parents=True, exist_ok=True)
        bpy.context.scene.render.filepath = str(OUT / f"{name}.png")
        bpy.ops.render.render(write_still=True)
        # Auto-vérification du cadrage : le sprite doit toucher le sol près du centre de la case.
        image = bpy.data.images.load(str(OUT / f"{name}.png"))
        alpha = list(image.pixels)[3::4]
        rows = [y for y in range(HEIGHT) if any(a > 0.5 for a in alpha[y * WIDTH:(y + 1) * WIDTH])]
        lowest_from_top = HEIGHT - 1 - rows[0]
        assert 400 <= lowest_from_top <= 511, f"{name} : cadrage inattendu (bas du sprite à y={lowest_from_top})"
        print(f"RENDU {name} : bas à y={lowest_from_top}, haut à y={HEIGHT - 1 - rows[-1]}")
