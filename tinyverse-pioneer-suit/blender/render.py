"""Preview renders of the Pioneer Suit (Blender Cycles, CPU).

These are look-development renders made in Blender, NOT Roblox Studio
screenshots. They use the same meshes, the same PBR texture maps and the same
palettes as the Roblox runtime, posed on an R15 joint layout.

    python render.py [shot ...]      # default: all shots -> ../renders/
"""

from __future__ import annotations

import math
import os
import sys

import bpy
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

import geo  # noqa: E402
import rig  # noqa: E402
import suit  # noqa: E402
from geo import RB_TO_BL  # noqa: E402

ROOT = os.path.normpath(os.path.join(HERE, ".."))
TEX = os.path.join(ROOT, "assets", "textures")
OUT = os.path.join(ROOT, "renders")


def hex3(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) / 255 for i in (0, 2, 4))


# Must match SuitCatalog.luau palettes
PALETTES = {
    "Expedition": dict(primary="#E4E2DC", secondary="#2F3337", accent="#E8721C", visor="#C8902E", lamp="#FFB357"),
    "Survey Slate": dict(primary="#9EA6AD", secondary="#23282D", accent="#3FC3D6", visor="#4A7F8C", lamp="#7FE6F2"),
    "Highland Sand": dict(primary="#C9B593", secondary="#4B3F33", accent="#D9A441", visor="#B07A2C", lamp="#FFC870"),
    "Glacier": dict(primary="#EEF1F4", secondary="#4D6276", accent="#D23B3B", visor="#6F94B5", lamp="#FFFFFF"),
    "Night Shift": dict(primary="#3A3E44", secondary="#16181B", accent="#F2B33D", visor="#1C1F24", lamp="#FFB64A"),
    "Field Olive": dict(primary="#7D8466", secondary="#2D3027", accent="#E0662B", visor="#A88B3F", lamp="#FFD08A"),
}

# Pre-linearised for Blender (sRGB -> linear)


def lin(c):
    return tuple(((x + 0.055) / 1.055) ** 2.4 if x > 0.04045 else x / 12.92 for x in c)


_img_cache = {}


def img(name, non_color=False):
    key = (name, non_color)
    if key not in _img_cache:
        im = bpy.data.images.load(os.path.join(TEX, name), check_existing=True)
        if non_color:
            im.colorspace_settings.name = "Non-Color"
        _img_cache[key] = im
    return _img_cache[key]


def principled_material(name, tex_set, tint=None, finish_rough=None):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    bsdf = nt.nodes["Principled BSDF"]
    def tex(kind, nc):
        n = nt.nodes.new("ShaderNodeTexImage")
        n.image = img(f"{tex_set}_{kind}.png", nc)
        return n
    col = tex("Color", False)
    if tint is not None:
        mix = nt.nodes.new("ShaderNodeMix")
        mix.data_type = 'RGBA'
        mix.blend_type = 'MULTIPLY'
        mix.inputs["Factor"].default_value = 1.0
        nt.links.new(col.outputs["Color"], mix.inputs[6])
        mix.inputs[7].default_value = (*lin(tint), 1.0)
        nt.links.new(mix.outputs[2], bsdf.inputs["Base Color"])
    else:
        nt.links.new(col.outputs["Color"], bsdf.inputs["Base Color"])
    r = tex("Roughness", True)
    nt.links.new(r.outputs["Color"], bsdf.inputs["Roughness"])
    mt = tex("Metalness", True)
    nt.links.new(mt.outputs["Color"], bsdf.inputs["Metallic"])
    nm = tex("Normal", True)
    nmap = nt.nodes.new("ShaderNodeNormalMap")
    nmap.inputs["Strength"].default_value = 1.0
    nt.links.new(nm.outputs["Color"], nmap.inputs["Color"])
    nt.links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])
    return m


def glass_material(name, color):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    c = lin(color)
    b.inputs["Base Color"].default_value = (c[0] * 0.5, c[1] * 0.5, c[2] * 0.5, 1)
    b.inputs["Metallic"].default_value = 0.85
    b.inputs["Roughness"].default_value = 0.04
    b.inputs["Coat Weight"].default_value = 1.0
    b.inputs["Alpha"].default_value = 0.88
    return m


def emissive_material(name, color, strength=8.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    c = lin(color)
    b.inputs["Base Color"].default_value = (*c, 1)
    b.inputs["Emission Color"].default_value = (*c, 1)
    b.inputs["Emission Strength"].default_value = strength
    return m


def decal_material(name, file):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    b = nt.nodes["Principled BSDF"]
    t = nt.nodes.new("ShaderNodeTexImage")
    t.image = img(file)
    nt.links.new(t.outputs["Color"], b.inputs["Base Color"])
    nt.links.new(t.outputs["Alpha"], b.inputs["Alpha"])
    b.inputs["Roughness"].default_value = 0.5
    return m


def plain_material(name, color, rough=0.5, metal=0.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*lin(color), 1)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    return m


class MaterialBank:
    def __init__(self, palette, finish="satin", emblem="Emblem_Core.png"):
        self.p = {k: hex3(v) for k, v in palette.items()}
        self.finish = finish
        self.emblem = emblem
        self.cache = {}

    def get(self, material, tint):
        key = (material, tint)
        if key in self.cache:
            return self.cache[key]
        t = self.p.get(tint) if tint else None
        if material == "Panel":
            m = principled_material(f"Panel_{tint}", f"Panel_{self.finish}", t)
        elif material in ("Fabric", "Accent"):
            m = principled_material(f"{material}_{tint}", material, t)
        elif material in ("Titanium", "Aluminum", "Composite", "Rubber"):
            m = principled_material(material, material, t)
        elif material == "Glass":
            m = glass_material("Visor", self.p["visor"])
        elif material == "Neon":
            if tint == "screen":
                m = emissive_material("Screen", hex3("#3FD7E6"), 3.0)
            else:
                m = emissive_material("Lamp", self.p["lamp"], 10.0)
        elif material == "Emblem":
            m = decal_material("Emblem", self.emblem)
        elif material == "Markings":
            m = decal_material("Markings", "Markings_Pioneer.png")
        else:
            m = plain_material(material, (0.5, 0.5, 0.5))
        self.cache[key] = m
        return m


# --------------------------------------------------------------------------
# Scene assembly
# --------------------------------------------------------------------------

SUIT = None  # {item: {"category", "parts": {part: [Group]}}} built once, in Roblox space


def build_suit_once():
    global SUIT
    if SUIT is None:
        SUIT = suit.build_all()
        # hide the authoring originals
        for it in SUIT.values():
            for groups in it["parts"].values():
                for g in groups:
                    g.obj.hide_render = True
                    g.obj.hide_viewport = True
        head_proxy()
    return SUIT


HEAD_MESH = None


def head_proxy():
    """Neutral head so the face reads through the visor (the game uses the player's own head)."""
    global HEAD_MESH
    from geo import MB, Ring, loft
    mb = MB()
    rs = [Ring(-0.6, 0.20, 0.20), Ring(-0.45, 0.42, 0.44), Ring(-0.2, 0.52, 0.53), Ring(0.1, 0.55, 0.55),
          Ring(0.35, 0.50, 0.50), Ring(0.52, 0.34, 0.34), Ring(0.6, 0.1, 0.1)]
    loft(mb, rs, segs=32, cap_start=True, cap_end=True)
    o = mb.to_object("HeadProxy")
    eyes = [geo.cyl(f"Eye{s}", 0.055, 0.03, pos=(s * 0.19, 0.06, -0.535), rot=(math.radians(90), 0, 0), segs=16, bevel=0.0)
            for s in (-1, 1)]
    o.hide_render = True
    for e in eyes:
        e.hide_render = True
    HEAD_MESH = (o, eyes)


def place_character(bank, pose=None, root=None, items=None, helmet=True, visor_open=0.0):
    """Instance the suit on an R15 pose. Returns the created objects."""
    S = build_suit_once()
    world = rig.solve(pose, root)
    made = []
    skin = plain_material("Skin", hex3("#B98A6A"), 0.55)
    eye = plain_material("EyeDark", hex3("#141414"), 0.3)
    for item_id, it in S.items():
        if items is not None and item_id not in items:
            continue
        if item_id == "Pioneer_Helmet" and not helmet:
            continue
        for part, groups in it["parts"].items():
            for g in groups:
                o = bpy.data.objects.new(g.obj.name + "_i", g.obj.data)
                bpy.context.scene.collection.objects.link(o)
                o.material_slots  # ensure
                if not o.data.materials:
                    o.data.materials.append(None)
                o.material_slots[0].link = 'OBJECT'
                o.material_slots[0].material = bank.get(g.material, g.tint)
                local = Matrix.Identity(4)
                if g.role == "Visor" and visor_open:
                    c = Vector(suit.HELMET_C)
                    local = Matrix.Translation(c) @ Matrix.Rotation(math.radians(visor_open), 4, 'X') @ Matrix.Translation(-c)
                o.matrix_world = RB_TO_BL @ world[part] @ local
                made.append(o)
    ho, eyes = HEAD_MESH
    for src, mat in [(ho, skin)] + [(e, eye) for e in eyes]:
        o = bpy.data.objects.new(src.name + "_i", src.data)
        bpy.context.scene.collection.objects.link(o)
        if not o.data.materials:
            o.data.materials.append(None)
        o.material_slots[0].link = 'OBJECT'
        o.material_slots[0].material = mat
        o.matrix_world = RB_TO_BL @ world["Head"]
        made.append(o)
    return made, world


def clear_instances():
    for o in list(bpy.data.objects):
        if o.name.endswith("_i") or o.get("tv_env"):
            bpy.data.objects.remove(o, do_unlink=True)
    for l in list(bpy.data.lights):
        if l.users == 0:
            bpy.data.lights.remove(l)


# --------------------------------------------------------------------------
# Environments
# --------------------------------------------------------------------------

def env_obj(o):
    o["tv_env"] = True
    return o


def rb(x, y, z):
    return Vector((x, -z, y))  # Roblox -> Blender position


def add_light(kind, name, pos_rb, energy, color=(1, 1, 1), size=1.0, target_rb=None, spot=None):
    ld = bpy.data.lights.new(name, kind)
    ld.energy = energy
    ld.color = color
    if kind == 'AREA':
        ld.size = size
    if kind == 'SPOT' and spot:
        ld.spot_size = math.radians(spot)
        ld.spot_blend = 0.4
        ld.shadow_soft_size = 0.05
    if kind == 'SUN':
        ld.angle = math.radians(size)
    o = bpy.data.objects.new(name, ld)
    bpy.context.scene.collection.objects.link(o)
    o.location = rb(*pos_rb)
    if target_rb is not None:
        d = rb(*target_rb) - o.location
        o.rotation_euler = d.to_track_quat('-Z', 'Y').to_euler()
    return env_obj(o)


def world_color(c, strength=1.0):
    w = bpy.data.worlds.get("W") or bpy.data.worlds.new("W")
    w.use_nodes = True
    bg = w.node_tree.nodes["Background"]
    bg.inputs["Color"].default_value = (*c, 1)
    bg.inputs["Strength"].default_value = strength
    bpy.context.scene.world = w


def floor(color, rough=0.35, size=60, metal=0.0, y=0.0):
    bpy.ops.mesh.primitive_plane_add(size=size, location=(0, 0, y))
    o = bpy.context.active_object
    o.data.materials.append(plain_material("Floor", color, rough, metal))
    return env_obj(o)


def box_env(name, size_rb, pos_rb, mat):
    o = geo.rbox(name, size_rb, pos=pos_rb, bevel=0.0)
    o.data.transform(RB_TO_BL)
    o.data.materials.append(mat)
    return env_obj(o)


def studio_env(backdrop="#0E1115"):
    world_color(lin(hex3(backdrop)), 0.6)
    floor(hex3("#15181C"), 0.32)
    # curved cyclorama
    bpy.ops.mesh.primitive_cylinder_add(radius=14, depth=20, location=(0, 14 - 6, 0), vertices=96)
    o = bpy.context.active_object
    o.data.materials.append(plain_material("Cyc", hex3(backdrop), 0.8))
    env_obj(o)
    add_light('AREA', "Key", (-4.5, 6.5, -6.0), 900, (1.0, 0.95, 0.9), 4.0, (0, 2.8, 0))
    add_light('AREA', "Fill", (5.0, 3.5, -4.0), 220, (0.85, 0.92, 1.0), 5.0, (0, 2.5, 0))
    add_light('AREA', "RimL", (-3.5, 5.0, 4.5), 700, (0.55, 0.85, 1.0), 2.0, (0, 3.0, 0))
    add_light('AREA', "RimR", (3.8, 4.5, 4.0), 550, (1.0, 0.72, 0.4), 2.0, (0, 3.0, 0))
    add_light('AREA', "Top", (0, 10, 0), 300, (1, 1, 1), 3.0, (0, 0, 0))


def daylight_env():
    w = bpy.data.worlds.get("W") or bpy.data.worlds.new("W")
    w.use_nodes = True
    nt = w.node_tree
    for n in list(nt.nodes):
        if n.type == 'TEX_SKY':
            nt.nodes.remove(n)
    sky = nt.nodes.new("ShaderNodeTexSky")
    try:
        sky.sky_type = 'NISHITA'
        sky.sun_elevation = math.radians(28)
        sky.sun_rotation = math.radians(200)
    except Exception:
        pass
    nt.links.new(sky.outputs["Color"], nt.nodes["Background"].inputs["Color"])
    nt.nodes["Background"].inputs["Strength"].default_value = 0.35
    bpy.context.scene.world = w
    floor(hex3("#8A6A4E"), 0.95, 200)
    add_light('SUN', "Sun", (-10, 8, -6), 4.0, (1.0, 0.93, 0.82), 1.5, (0, 0, 0))
    rock_mat = plain_material("Rock", hex3("#5E4B3C"), 0.9)
    for i, (x, z, s) in enumerate(((-6, 9, 2.4), (7, 12, 3.2), (3, 18, 1.6), (-12, 20, 4.0))):
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, radius=s, location=rb(x, s * 0.35, z))
        o = bpy.context.active_object
        o.scale = (1.3, 0.9, 0.7)
        o.data.materials.append(rock_mat)
        env_obj(o)


def night_env():
    world_color(lin(hex3("#0A1020")), 0.15)
    floor(hex3("#3C4048"), 0.9, 200)
    add_light('SUN', "Moon", (8, 10, 6), 0.25, (0.6, 0.72, 1.0), 2.0, (0, 0, 0))


def cave_env():
    world_color((0.0, 0.0, 0.0), 0.0)
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=4, radius=9, location=(0, 0, 2))
    o = bpy.context.active_object
    o.scale = (1.0, 1.6, 0.6)
    tex = bpy.data.textures.new("caveN", 'CLOUDS')
    tex.noise_scale = 1.2
    m = o.modifiers.new("d", 'DISPLACE')
    m.texture = tex
    m.strength = 1.4
    o.data.materials.append(plain_material("CaveRock", hex3("#4A4038"), 0.92))
    env_obj(o)
    floor(hex3("#3A332D"), 0.95, 40)
    # crystals give the scene a second light source
    cm = emissive_material("Crystal", hex3("#46D2E8"), 4.0)
    for i, (x, z) in enumerate(((3.5, 2.5), (4.2, 1.2), (-4.0, 3.5))):
        bpy.ops.mesh.primitive_cone_add(radius1=0.25, radius2=0.0, depth=1.4, location=rb(x, 0.6, z))
        c = bpy.context.active_object
        c.rotation_euler = (0.3 * i, 0.2, 0.4)
        c.data.materials.append(cm)
        env_obj(c)
    add_light('POINT', "CrystalGlow", (3.6, 1.2, 2.0), 60, (0.3, 0.85, 1.0))


def station_env():
    world_color(lin(hex3("#05070A")), 0.1)
    wall = plain_material("Wall", hex3("#5C636B"), 0.45, 0.3)
    dark = plain_material("Dark", hex3("#1E2227"), 0.6)
    glow = emissive_material("Panel", hex3("#CFE8FF"), 6.0)
    amber = emissive_material("Amber", hex3("#FF9A3C"), 5.0)
    floor(hex3("#2A2F35"), 0.4, 40)
    box_env("WallL", (0.3, 6, 30), (-4, 3, 0), wall)
    box_env("WallR", (0.3, 6, 30), (4, 3, 0), wall)
    box_env("Ceil", (8.3, 0.3, 30), (0, 6, 0), dark)
    box_env("WallBack", (8, 6, 0.3), (0, 3, 6), wall)
    for z in (-6, -2, 2):
        box_env(f"LightL{z}", (0.05, 0.25, 2.5), (-3.83, 4.6, z), glow)
        box_env(f"LightR{z}", (0.05, 0.25, 2.5), (3.83, 4.6, z), glow)
        box_env(f"Strip{z}", (7.5, 0.04, 0.12), (0, 0.03, z + 1), amber)
    add_light('AREA', "CeilA", (0, 5.7, -1), 250, (0.85, 0.92, 1.0), 3.0, (0, 0, -1))
    add_light('AREA', "CeilB", (0, 5.7, 3), 150, (0.85, 0.92, 1.0), 3.0, (0, 0, 3))


def shoulder_spot(world, energy=120):
    """Spot light at the TV_ShoulderLight attachment, aimed forward and slightly down."""
    m = world["UpperTorso"]
    p = m @ Vector((0.84, 0.783, -0.40))
    t = m @ Vector((0.6, -1.5, -8.0))
    return add_light('SPOT', "ShoulderSpot", tuple(p), energy, (1.0, 0.86, 0.68), target_rb=tuple(t), spot=55)


# --------------------------------------------------------------------------
# Camera + render
# --------------------------------------------------------------------------

def camera(pos_rb, target_rb, lens=50):
    cam = bpy.data.objects.get("Cam")
    if cam is None:
        cd = bpy.data.cameras.new("Cam")
        cam = bpy.data.objects.new("Cam", cd)
        bpy.context.scene.collection.objects.link(cam)
    cam.data.lens = lens
    cam.location = rb(*pos_rb)
    d = rb(*target_rb) - cam.location
    cam.rotation_euler = d.to_track_quat('-Z', 'Y').to_euler()
    bpy.context.scene.camera = cam
    return cam


def setup_render(res=(1200, 1200), samples=64):
    sc = bpy.context.scene
    sc.render.engine = 'CYCLES'
    sc.cycles.device = 'CPU'
    sc.cycles.samples = samples
    sc.cycles.use_adaptive_sampling = True
    try:
        sc.cycles.use_denoising = True
        sc.cycles.denoiser = 'OPENIMAGEDENOISE'
    except Exception:
        pass
    sc.render.resolution_x, sc.render.resolution_y = res
    sc.render.resolution_percentage = 100
    sc.view_settings.view_transform = 'AgX'
    try:
        sc.view_settings.look = 'AgX - Medium High Contrast'
    except TypeError:
        pass
    sc.render.film_transparent = False
    sc.cycles.max_bounces = 6


def render(name):
    os.makedirs(OUT, exist_ok=True)
    bpy.context.scene.render.filepath = os.path.join(OUT, name + ".png")
    bpy.ops.render.render(write_still=True)
    print("[render]", name)


def reset_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    global SUIT, _img_cache
    SUIT = None
    _img_cache = {}


IDLE = {"RightShoulder": (0, 0, 3), "LeftShoulder": (0, 0, -3), "RightElbow": (10, 0, 0), "LeftElbow": (10, 0, 0),
        "RightHip": (0, 0, 2), "LeftHip": (0, 0, -2)}

SHOTS = {}


def shot(fn):
    SHOTS[fn.__name__] = fn
    return fn


@shot
def hero_front():
    setup_render((1200, 1500), 96)
    studio_env()
    bank = MaterialBank(PALETTES["Expedition"])
    place_character(bank, IDLE)
    camera((2.6, 3.4, -9.0), (0, 2.55, 0), 55)
    render("01_hero_three_quarter")


@shot
def turnaround():
    setup_render((2400, 1000), 64)
    studio_env()
    bank = MaterialBank(PALETTES["Expedition"])
    for i, yaw in enumerate((0, 90, 180, 270)):
        root = Matrix.Translation((-5.4 + i * 3.6, rig.HRP_HEIGHT, 0)) @ Matrix.Rotation(math.radians(yaw), 4, 'Y')
        place_character(bank, IDLE, root=root)
    camera((0, 3.0, -17.5), (0, 2.5, 0), 50)
    render("02_turnaround")


@shot
def palettes():
    setup_render((2400, 1100), 64)
    studio_env()
    for i, name in enumerate(PALETTES):
        bank = MaterialBank(PALETTES[name])
        root = Matrix.Translation((-6.25 + i * 2.5, rig.HRP_HEIGHT, (abs(i - 2.5)) * 0.6)) @ Matrix.Rotation(math.radians(-12 + i * 5), 4, 'Y')
        place_character(bank, IDLE, root=root)
    camera((0, 3.2, -19.0), (0, 2.5, 0), 50)
    render("03_palettes_six")


@shot
def closeup_helmet():
    setup_render((1200, 1200), 96)
    studio_env()
    bank = MaterialBank(PALETTES["Expedition"])
    place_character(bank, IDLE)
    camera((1.3, 4.6, -3.0), (0, 4.3, 0), 70)
    render("04_closeup_helmet")


@shot
def closeup_visor_open():
    setup_render((1200, 1200), 96)
    studio_env()
    bank = MaterialBank(PALETTES["Expedition"])
    place_character(bank, IDLE, visor_open=72)
    camera((-1.4, 4.6, -3.0), (0, 4.35, 0), 70)
    render("05_closeup_visor_open")


@shot
def closeup_wrist():
    setup_render((1200, 1200), 96)
    studio_env()
    bank = MaterialBank(PALETTES["Expedition"])
    pose = dict(IDLE)
    pose.update({"LeftShoulder": (40, 0, 30), "LeftElbow": (95, 0, 0), "LeftWrist": (0, 0, 0),
                 "Neck": (-18, -15, 0)})
    place_character(bank, pose)
    camera((-2.4, 3.8, -2.6), (-0.7, 3.2, -0.5), 60)
    render("06_closeup_wrist_computer")


@shot
def closeup_back():
    setup_render((1200, 1200), 96)
    studio_env()
    bank = MaterialBank(PALETTES["Expedition"])
    place_character(bank, IDLE)
    camera((-2.6, 4.2, 4.4), (0, 3.2, 0.4), 55)
    render("07_closeup_backpack")


@shot
def closeup_boots_gloves():
    setup_render((1200, 1200), 96)
    studio_env()
    bank = MaterialBank(PALETTES["Expedition"])
    place_character(bank, IDLE)
    camera((1.8, 1.4, -3.4), (0.4, 1.0, 0), 50)
    render("08_closeup_gloves_boots")


@shot
def env_daylight():
    setup_render((1400, 1000), 64)
    daylight_env()
    bank = MaterialBank(PALETTES["Expedition"])
    place_character(bank, IDLE, root=Matrix.Translation((0, rig.HRP_HEIGHT, 0)) @ Matrix.Rotation(math.radians(-25), 4, 'Y'))
    camera((3.2, 3.0, -9.0), (0, 2.6, 0), 45)
    render("10_env_planet_day")


@shot
def env_night():
    setup_render((1400, 1000), 96)
    night_env()
    bank = MaterialBank(PALETTES["Expedition"])
    _, w = place_character(bank, IDLE, root=Matrix.Translation((0, rig.HRP_HEIGHT, 0)) @ Matrix.Rotation(math.radians(-25), 4, 'Y'))
    shoulder_spot(w, 300)
    camera((3.2, 3.0, -9.0), (0, 2.6, 0), 45)
    render("11_env_planet_night")


@shot
def env_cave():
    setup_render((1400, 1000), 128)
    cave_env()
    bank = MaterialBank(PALETTES["Expedition"])
    _, w = place_character(bank, IDLE, root=Matrix.Translation((0, rig.HRP_HEIGHT, 0)) @ Matrix.Rotation(math.radians(-35), 4, 'Y'))
    shoulder_spot(w, 250)
    camera((2.6, 3.2, -7.0), (0, 2.6, 0), 40)
    render("12_env_cave")


@shot
def env_station():
    setup_render((1400, 1000), 96)
    station_env()
    bank = MaterialBank(PALETTES["Expedition"])
    place_character(bank, IDLE, root=Matrix.Translation((0, rig.HRP_HEIGHT, 1.0)) @ Matrix.Rotation(math.radians(-20), 4, 'Y'))
    camera((1.8, 3.2, -8.0), (0, 2.7, 1.0), 38)
    render("13_env_research_station")


def _anim_sheet(fn, out, frames=5, yaw=-60):
    import anims
    a = fn()
    dur = a["keys"][-1][0]
    setup_render((2400, 900), 48)
    studio_env()
    bank = MaterialBank(PALETTES["Expedition"])
    n = frames
    for i in range(n):
        t = dur * i / (n if a["loop"] else n - 1)
        root = Matrix.Translation((-(n - 1) * 1.6 + i * 3.2, rig.HRP_HEIGHT, 0)) @ Matrix.Rotation(math.radians(yaw), 4, 'Y')
        place_character(bank, anims.sample(a, t), root=root)
    camera((0, 2.9, -19.0), (0, 2.5, 0), 26 + (5 - n) * 6)
    render(out)


@shot
def anim_walk():
    import anims
    _anim_sheet(anims.walk, "20_anim_walk", 5, -90)


@shot
def anim_run():
    import anims
    _anim_sheet(anims.run, "21_anim_run", 5, -90)


@shot
def anim_idle():
    import anims
    _anim_sheet(anims.idle, "22_anim_idle", 4, -20)


@shot
def anim_wristcheck():
    import anims
    _anim_sheet(anims.wrist_check, "23_anim_wristcheck", 5, -30)


@shot
def anim_visortoggle():
    import anims
    _anim_sheet(anims.visor_toggle, "24_anim_visortoggle", 4, -30)


def quick(names):
    """Fast low-sample variant for look-dev iteration."""
    import functools
    global setup_render
    orig = setup_render
    def fast(res=(1200, 1200), samples=64):
        orig((res[0] // 2, res[1] // 2), 20)
    setup_render = fast
    main(names)


def main(names):
    for n in names:
        reset_scene()
        SHOTS[n]()


if __name__ == "__main__":
    args = [a for a in sys.argv[1:] if a in SHOTS]
    (quick if "--quick" in sys.argv else main)(args or list(SHOTS))
