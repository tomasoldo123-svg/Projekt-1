"""TINYVERSE Pioneer Suit (Tier 1) — every component, modelled procedurally.

Each builder returns a list of Group(role, material, tint, object). Geometry is
in the local space of the R15 body part the group is welded to (Roblox axes,
studs), centred on that part, sized for the classic R15 proportions in
BASE_SIZES. The runtime assembler rescales by actual part size, so the suit
follows avatar body scaling.

The suit replaces the visible body (covered body parts are hidden at runtime),
which is what lets the silhouette be anatomical rather than blocky: slim
tapered limbs, a real chest, gloves with fingers, boots with heels and toes.
"""

from __future__ import annotations

import math
from dataclasses import dataclass

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector

from geo import (MB, Ring, apply_modifiers, cyl, ellipsoid_patch, from_mb, join, lerp_ring, loft,
                 mirror_x, normalize_uv_density, push, rbox, rot_xyz, shade, solidify, torus, with_seams,
                 xform, TILE)

D = math.radians
FRONT = -math.pi / 2  # ring angle that points toward -Z (character front)
BACK = math.pi / 2

BASE_SIZES = {
    "Head": (1.2, 1.2, 1.2),
    "UpperTorso": (2.0, 1.6, 1.0),
    "LowerTorso": (2.0, 0.4, 1.0),
    "RightUpperArm": (1.0, 1.169, 1.0), "LeftUpperArm": (1.0, 1.169, 1.0),
    "RightLowerArm": (1.0, 1.052, 1.0), "LeftLowerArm": (1.0, 1.052, 1.0),
    "RightHand": (1.0, 0.3, 1.0), "LeftHand": (1.0, 0.3, 1.0),
    "RightUpperLeg": (1.0, 1.217, 1.0), "LeftUpperLeg": (1.0, 1.217, 1.0),
    "RightLowerLeg": (1.0, 1.193, 1.0), "LeftLowerLeg": (1.0, 1.193, 1.0),
    "RightFoot": (1.0, 0.3, 1.0), "LeftFoot": (1.0, 0.3, 1.0),
}

ARM_CX = -0.36   # arm shells sit toward the torso inside the 1-stud R15 limb box
LEG_CX = -0.12


@dataclass
class Group:
    role: str
    material: str   # Fabric | Panel | Accent | Titanium | Aluminum | Composite | Rubber | Glass | Neon | Emblem | Markings
    tint: str | None  # primary | secondary | accent | visor | lamp | screen | None
    obj: object


def G(role, material, tint, *objs):
    objs = [o for o in objs if o is not None]
    o = join(objs, role) if len(objs) > 1 else objs[0]
    return Group(role, material, tint, o)


# --------------------------------------------------------------------------
# Extra helpers
# --------------------------------------------------------------------------

def catmull(points, samples_per_seg=8):
    P = [np.array(p, dtype=float) for p in points]
    P = [P[0] + (P[0] - P[1])] + P + [P[-1] + (P[-1] - P[-2])]
    out = []
    for i in range(1, len(P) - 2):
        p0, p1, p2, p3 = P[i - 1], P[i], P[i + 1], P[i + 2]
        for k in range(samples_per_seg):
            t = k / samples_per_seg
            t2, t3 = t * t, t * t * t
            out.append(0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t2 +
                              (-p0 + 3 * p1 - 3 * p2 + p3) * t3))
    out.append(P[-2])
    return out


def sweep(name, points, radius, segs=12, samples=8, ribs=0.0, rib_freq=60.0, taper=None, caps=True):
    """Tube along a smooth path. radius may be scaled by taper(u in 0..1)."""
    path = catmull(points, samples)
    mb = MB()
    n = len(path)
    T = [path[min(i + 1, n - 1)] - path[max(i - 1, 0)] for i in range(n)]
    T = [t / (np.linalg.norm(t) + 1e-9) for t in T]
    up = np.array([0.0, 1.0, 0.0]) if abs(T[0][1]) < 0.9 else np.array([1.0, 0.0, 0.0])
    N = np.cross(T[0], up); N /= np.linalg.norm(N)
    rows = []
    dist = 0.0
    total = sum(np.linalg.norm(path[i] - path[i - 1]) for i in range(1, n))
    for i in range(n):
        if i > 0:
            # parallel transport
            N = N - T[i] * np.dot(N, T[i]); N /= np.linalg.norm(N) + 1e-9
            dist += np.linalg.norm(path[i] - path[i - 1])
        B = np.cross(T[i], N)
        u = dist / max(total, 1e-9)
        r = radius * (taper(u) if taper else 1.0)
        if ribs:
            r *= 1.0 + ribs * (0.5 + 0.5 * math.cos(dist * rib_freq))
        row = []
        for k in range(segs + 1):
            a = 2 * math.pi * k / segs
            p = path[i] + r * (math.cos(a) * N + math.sin(a) * B)
            row.append((mb.add_v(p), (a * radius / TILE, dist / TILE)))
        rows.append(row)
    for i in range(n - 1):
        for k in range(segs):
            a, b, c, d = rows[i][k], rows[i][k + 1], rows[i + 1][k + 1], rows[i + 1][k]
            mb.add_f((a[0], d[0], c[0], b[0]), (a[1], d[1], c[1], b[1]))
    if caps:
        for row, flip in ((rows[0], False), (rows[-1], True)):
            c = np.mean([mb.v[x[0]] for x in row[:-1]], axis=0)
            ci = mb.add_v(c)
            for k in range(segs):
                tri = (row[k][0], row[k + 1][0], ci)
                mb.add_f(tri[::-1] if flip else tri, ((0, 0), (0.05, 0), (0.025, 0.05)), smooth=False)
    obj = mb.to_object(name)
    _recalc_normals(obj)
    return obj


def _recalc_normals(obj):
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(obj.data)
    bm.free()


def shell(name, rings, segs=32, t0=0.0, t1=2 * math.pi, k=1.0, thick=0.0, bevel=0.0, cap_start=False,
          cap_end=False, offset=1.0, sharp=None, xf=None, lift=0.0):
    """Loft a (scaled) ring stack, optionally as a solid plate. lift pushes it along its normals."""
    mb = MB()
    rs = [r.scaled(k) for r in rings]
    loft(mb, rs, segs=segs, t0=t0, t1=t1, cap_start=cap_start, cap_end=cap_end, xf=xf)
    obj = mb.to_object(name)
    if lift:
        push(obj, lift)
    if thick > 0:
        obj = solidify(obj, thick, offset=offset, bevel=bevel)
    if sharp is not None:
        shade(obj, sharp)
    return obj


def band(name, ring_fn, y0, y1, k, thick, segs=32, steps=3, bevel=0.0):
    """Closed belt/strap band following a body profile function ring_fn(y)->Ring."""
    rs = [ring_fn(y0 + (y1 - y0) * i / steps) for i in range(steps + 1)]
    return shell(name, rs, segs=segs, k=k, thick=thick, bevel=bevel, sharp=40)


def decal_patch(name, rings, t0, t1, k=1.012, segs=10, lift=0.0):
    """Curved quad that hugs a surface, with UVs normalised to 0..1 for a decal texture."""
    mb = MB()
    loft(mb, [r.scaled(k) for r in rings], segs=segs, t0=t0, t1=t1)
    obj = mb.to_object(name)
    if lift:
        push(obj, lift)
    uvl = obj.data.uv_layers.active.data
    us = np.array([d.uv[:] for d in uvl])
    lo, hi = us.min(axis=0), us.max(axis=0)
    for d in uvl:
        u = (d.uv[0] - lo[0]) / (hi[0] - lo[0])
        v = (d.uv[1] - lo[1]) / (hi[1] - lo[1])
        d.uv = (u, v)
    return obj


def flip_u(obj):
    for d in obj.data.uv_layers.active.data:
        d.uv = (1.0 - d.uv[0], d.uv[1])


# --------------------------------------------------------------------------
# Body profiles (fabric undersuit) — the anatomy every plate is fitted to
# --------------------------------------------------------------------------

def torso_rings():
    return [
        Ring(-0.86, 0.55, 0.35, n=2.2),
        Ring(-0.60, 0.56, 0.36, n=2.2),
        Ring(-0.30, 0.62, 0.39, cz=-0.01, n=2.3),
        Ring(0.00, 0.72, 0.43, cz=-0.03, n=2.4),
        Ring(0.28, 0.82, 0.45, cz=-0.03, n=2.5),
        Ring(0.48, 0.88, 0.44, cz=-0.02, n=2.6),
        Ring(0.62, 0.85, 0.41, n=2.5),
        Ring(0.72, 0.72, 0.39, n=2.3),
        Ring(0.78, 0.55, 0.37, n=2.1),
    ]


def torso_at(y):
    rs = torso_rings()
    for a, b in zip(rs, rs[1:]):
        if a.y <= y <= b.y:
            u = (y - a.y) / (b.y - a.y)
            return lerp_ring(a, b, u)
    return rs[0] if y < rs[0].y else rs[-1]


def pelvis_rings():
    return [
        Ring(0.34, 0.55, 0.35, n=2.2),
        Ring(0.12, 0.575, 0.37, n=2.3),
        Ring(-0.08, 0.60, 0.39, cz=0.01, n=2.4),
        Ring(-0.22, 0.56, 0.38, cz=0.02, n=2.3),
        Ring(-0.34, 0.42, 0.33, cz=0.02, n=2.1),
        Ring(-0.42, 0.22, 0.22, cz=0.01, n=2.0),
    ]


def ring_at(rings, y):
    rs = sorted(rings, key=lambda r: r.y)
    for a, b in zip(rs, rs[1:]):
        if a.y <= y <= b.y:
            return lerp_ring(a, b, (y - a.y) / (b.y - a.y))
    return rs[0] if y < rs[0].y else rs[-1]


def upper_arm_rings():
    c = ARM_CX
    return [
        Ring(0.58, 0.07, 0.07, cx=c, n=2.0),
        Ring(0.55, 0.17, 0.17, cx=c, n=2.0),
        Ring(0.48, 0.23, 0.23, cx=c, n=2.0),
        Ring(0.38, 0.255, 0.25, cx=c, n=2.1),
        Ring(0.20, 0.245, 0.245, cx=c, n=2.1),
        Ring(0.00, 0.232, 0.235, cx=c, n=2.1),
        Ring(-0.20, 0.222, 0.228, cx=c, n=2.1),
        Ring(-0.30, 0.215, 0.222, cx=c, n=2.1),
    ]


def lower_arm_rings():
    c = ARM_CX
    return [
        Ring(0.22, 0.212, 0.224, cx=c, n=2.1),
        Ring(0.14, 0.214, 0.228, cx=c, n=2.1),
        Ring(0.05, 0.200, 0.215, cx=c, n=2.1),
        Ring(-0.20, 0.175, 0.190, cx=c, n=2.1),
        Ring(-0.40, 0.158, 0.170, cx=c, n=2.1),
        Ring(-0.52, 0.152, 0.165, cx=c, n=2.1),
    ]


def upper_leg_rings():
    c = LEG_CX
    return [
        Ring(0.62, 0.28, 0.32, cx=c, n=2.2),
        Ring(0.40, 0.285, 0.32, cx=c, cz=-0.02, n=2.2),
        Ring(0.15, 0.265, 0.30, cx=c, cz=-0.02, n=2.2),
        Ring(-0.10, 0.24, 0.27, cx=c, cz=-0.01, n=2.1),
        Ring(-0.30, 0.215, 0.24, cx=c, n=2.1),
        Ring(-0.42, 0.20, 0.22, cx=c, n=2.1),
        Ring(-0.52, 0.195, 0.215, cx=c, n=2.1),
    ]


def lower_leg_rings():
    c = LEG_CX
    return [
        Ring(0.46, 0.205, 0.225, cx=c, n=2.1),
        Ring(0.30, 0.20, 0.22, cx=c, n=2.1),
        Ring(0.10, 0.21, 0.235, cx=c, cz=0.02, n=2.1),
        Ring(-0.10, 0.195, 0.225, cx=c, cz=0.02, n=2.1),
        Ring(-0.30, 0.17, 0.19, cx=c, n=2.1),
        Ring(-0.46, 0.155, 0.17, cx=c, n=2.1),
        Ring(-0.56, 0.15, 0.165, cx=c, n=2.1),
    ]


# --------------------------------------------------------------------------
# HELMET (Head)
# --------------------------------------------------------------------------

HELMET_C = (0.0, 0.07, 0.0)
HELMET_R = (0.75, 0.79, 0.77)
VIS_AZ = D(54)
VIS_EL = (D(-24), D(28))
FRAME = D(7)
HELMET_EL_BOTTOM = D(-42)


def build_helmet():
    groups = []

    def in_window(az, el, pad=0.0):
        return abs(az) < VIS_AZ + pad and VIS_EL[0] - pad < el < VIS_EL[1] + pad

    # Shell: full ellipsoid minus the window and frame band
    mb = MB()
    ellipsoid_patch(mb, HELMET_C, HELMET_R, -math.pi, math.pi, HELMET_EL_BOTTOM, D(89.5), nu=48, nv=22,
                    keep=lambda az, el: not in_window(az, el, FRAME))
    shell_o = solidify(mb.to_object("Shell"), 0.04, offset=-1.0)
    shade(shell_o, 50)
    groups.append(Group("Shell", "Panel", "primary", shell_o))

    # Visor frame (titanium) ring around the window, standing slightly proud
    mb = MB()
    ellipsoid_patch(mb, HELMET_C, tuple(r * 1.0 for r in HELMET_R), -VIS_AZ - FRAME, VIS_AZ + FRAME,
                    VIS_EL[0] - FRAME, VIS_EL[1] + FRAME, nu=30, nv=12,
                    keep=lambda az, el: not in_window(az, el))
    frame_o = solidify(mb.to_object("Frame"), 0.075, offset=0.2)
    shade(frame_o, 45)
    groups.append(Group("Frame", "Titanium", None, frame_o))

    # Visor glass: sits outside the shell so it can rotate up over the dome
    mb = MB()
    vr = tuple(r * 1.032 for r in HELMET_R)
    ellipsoid_patch(mb, HELMET_C, vr, -VIS_AZ - D(2), VIS_AZ + D(2), VIS_EL[0] - D(2), VIS_EL[1] + D(2),
                    nu=24, nv=10)
    visor = mb.to_object("Visor")
    visor = solidify(visor, 0.012, offset=-1.0)
    shade(visor, 80)
    groups.append(Group("Visor", "Glass", "visor", visor))

    # Neck seal: rubber cone from the helmet rim down onto the suit collar ring
    rim_y = HELMET_C[1] + HELMET_R[1] * math.sin(HELMET_EL_BOTTOM)
    rim_rx = HELMET_R[0] * math.cos(HELMET_EL_BOTTOM)
    rim_rz = HELMET_R[2] * math.cos(HELMET_EL_BOTTOM)
    seal_rings = [Ring(rim_y + 0.02, rim_rx * 0.97, rim_rz * 0.97, n=2.0),
                  Ring(rim_y - 0.03, rim_rx * 0.93, rim_rz * 0.90, n=2.0),
                  Ring(rim_y - 0.07, 0.50, 0.42, n=2.0)]
    seal = shell("Seal", seal_rings, segs=40, thick=0.02)
    groups.append(Group("Seal", "Rubber", None, seal))

    # Locking ring at the rim
    mb = MB()
    torus(mb, (rim_rx + rim_rz) / 2 * 0.985, 0.035, segs=48, tube=8,
          xf=Matrix.Translation((0, rim_y + 0.005, 0)) @ Matrix.Diagonal((1, 1, rim_rz / rim_rx, 1)))
    ring = mb.to_object("LockRing")
    shade(ring, 60)

    # Ear / comms modules on both sides
    ear_r = rbox("EarR", (0.06, 0.20, 0.26), pos=(HELMET_R[0] - 0.005, -0.02, 0.10), rot=(0, D(-8), 0), bevel=0.025)
    ear_l = rbox("EarL", (0.06, 0.20, 0.26), pos=(-HELMET_R[0] + 0.005, -0.02, 0.10), rot=(0, D(8), 0), bevel=0.025)
    ear_cap_r = cyl("EarCapR", 0.055, 0.03, pos=(HELMET_R[0] + 0.035, -0.02, 0.10), rot=(0, 0, D(90)), segs=20, bevel=0.008)
    ear_cap_l = cyl("EarCapL", 0.055, 0.03, pos=(-HELMET_R[0] - 0.035, -0.02, 0.10), rot=(0, 0, D(90)), segs=20, bevel=0.008)
    groups.append(G("Metal", "Titanium", None, ring, ear_cap_r, ear_cap_l))
    groups.append(G("Modules", "Composite", None, ear_r, ear_l))

    # Dorsal spine: raised strip over the crown and down the back, plus a rear sensor block
    mb = MB()
    ellipsoid_patch(mb, HELMET_C, HELMET_R, -D(6), D(6), D(78), D(89.5), nu=4, nv=4)
    ellipsoid_patch(mb, HELMET_C, HELMET_R, D(174), D(186), D(12), D(89.5), nu=3, nv=10)
    spine = solidify(mb.to_object("Spine"), 0.05, offset=1.0)
    shade(spine, 45)
    ridge2 = rbox("Sensor", (0.22, 0.24, 0.10), pos=(0, 0.42, 0.74), rot=(D(-38), 0, 0), bevel=0.03)
    groups.append(G("Dorsal", "Panel", "secondary", spine, ridge2))

    # Accent stripe: thin band over the crown from frame to ridge
    mb = MB()
    ellipsoid_patch(mb, HELMET_C, tuple(r * 1.0 for r in HELMET_R), -D(4.5), D(4.5), VIS_EL[1] + FRAME + D(2), D(76),
                    nu=4, nv=10)
    stripe = solidify(mb.to_object("Stripe"), 0.012, offset=1.0)
    side_r = MB()
    ellipsoid_patch(side_r, HELMET_C, HELMET_R, D(96), D(140), D(-14), D(-8), nu=12, nv=2)
    side_r = solidify(side_r.to_object("SideStripeR"), 0.012, offset=1.0)
    side_l = mirror_x(side_r, "SideStripeL")
    groups.append(G("Stripe", "Accent", "accent", stripe, side_r, side_l))

    # Indicators: three tiny LEDs on the left module, one under the right module
    leds = [rbox(f"Led{i}", (0.02, 0.02, 0.03), pos=(-HELMET_R[0] - 0.03, 0.06 - i * 0.04, 0.19), bevel=0.004)
            for i in range(3)]
    leds.append(rbox("LedR", (0.02, 0.02, 0.07), pos=(HELMET_R[0] + 0.03, -0.09, 0.10), bevel=0.004))
    groups.append(G("Indicators", "Neon", "lamp", *leds))
    return groups


# --------------------------------------------------------------------------
# TORSO (UpperTorso) — fabric undersuit, yoke, chest plates, collar
# --------------------------------------------------------------------------

def build_torso():
    groups = []
    rings = folded(with_seams(torso_rings(), [-0.45, 0.18]), 0.008, 5)
    suit = shell("Suit", rings, segs=36, cap_start=False, cap_end=True)
    groups.append(Group("Suit", "Fabric", "primary", suit))

    # Shoulder yoke (hard collar) — carries the helmet locking ring
    yoke_rings = [
        Ring(0.52, 0.93, 0.455, cz=-0.02, n=2.7),
        Ring(0.62, 0.90, 0.44, n=2.6),
        Ring(0.70, 0.79, 0.43, n=2.4),
        Ring(0.76, 0.64, 0.43, n=2.2),
        Ring(0.80, 0.53, 0.43, n=2.0),
    ]
    yoke = shell("Yoke", yoke_rings, segs=44, k=1.02, thick=0.05, bevel=0.012, sharp=50)

    # Chest plates (split left/right) and segmented abdominal plates
    chest_rs = [torso_at(y) for y in np.linspace(0.06, 0.50, 6)]
    pec_r = shell("PecR", chest_rs, segs=10, t0=FRONT + D(3), t1=FRONT + D(58), k=1.03, thick=0.035, bevel=0.012, sharp=45)
    pec_l = shell("PecL", chest_rs, segs=10, t0=FRONT - D(58), t1=FRONT - D(3), k=1.03, thick=0.035, bevel=0.012, sharp=45)
    # Side ribs (flex panels under the arms)
    rib_rs = [torso_at(y) for y in np.linspace(-0.5, 0.2, 5)]
    rib_r = shell("RibR", rib_rs, segs=6, t0=-D(14), t1=D(14), k=1.03, thick=0.03, bevel=0.008, sharp=45)
    rib_l = shell("RibL", rib_rs, segs=6, t0=math.pi - D(14), t1=math.pi + D(14), k=1.03, thick=0.03, bevel=0.008, sharp=45)
    groups.append(G("Plates", "Panel", "secondary", yoke, pec_r, pec_l))
    groups.append(G("Flex", "Rubber", None, rib_r, rib_l))

    # Collar locking ring (titanium) + rubber gasket
    mb = MB()
    torus(mb, 0.505, 0.042, segs=40, tube=8, xf=Matrix.Translation((0, 0.805, 0)) @ Matrix.Diagonal((1, 1, 0.84, 1)))
    collar = mb.to_object("Collar")
    shade(collar, 60)
    # Chest hardware: hose ports either side of the sternum
    # Life-support ports on the back of the yoke (hoses from the backpack plug in here)
    port_r = cyl("PortR", 0.06, 0.08, pos=(0.40, 0.76, 0.40), rot=(D(-60), 0, 0), segs=20, bevel=0.01)
    port_l = cyl("PortL", 0.06, 0.08, pos=(-0.40, 0.76, 0.40), rot=(D(-60), 0, 0), segs=20, bevel=0.01)
    groups.append(G("Metal", "Titanium", None, collar, port_r, port_l))

    # Accent: orange stripe down the right pec + collar tabs
    stripe_rs = [torso_at(y) for y in np.linspace(0.10, 0.46, 4)]
    stripe = shell("ChestStripe", stripe_rs, segs=3, t0=FRONT + D(46), t1=FRONT + D(53), k=1.03, lift=0.039, thick=0.012)
    tab_r = rbox("TabR", (0.08, 0.05, 0.03), pos=(0.36, 0.79, -0.37), rot=(D(25), D(-30), 0), bevel=0.01)
    tab_l = rbox("TabL", (0.08, 0.05, 0.03), pos=(-0.36, 0.79, -0.37), rot=(D(25), D(30), 0), bevel=0.01)
    groups.append(G("Accent", "Accent", "accent", stripe, tab_r, tab_l))

    # Status LEDs on the right pec
    leds = [rbox(f"Led{i}", (0.035, 0.022, 0.02), pos=(0.20 + i * 0.05, 0.40, -0.535 - i * 0.004), rot=(D(-8), D(18), 0), bevel=0.004)
            for i in range(3)]
    groups.append(G("Indicators", "Neon", "lamp", *leds))

    # Name/ID decal on the left pec
    tag_rs = [torso_at(y) for y in (0.13, 0.37)]
    tag = decal_patch("ChestEmblem", tag_rs, FRONT - D(46), FRONT - D(18), k=1.03, lift=0.05)
    flip_u(tag)
    groups.append(Group("Emblem", "Emblem", "emblem", tag))
    return groups


# --------------------------------------------------------------------------
# PELVIS (LowerTorso) — undersuit, utility belt, buckle, pouches
# --------------------------------------------------------------------------

def build_pelvis():
    groups = []
    rs = folded(with_seams(pelvis_rings(), [-0.32]), 0.01, 6)
    suit = shell("Suit", rs, segs=36, cap_end=False, cap_start=True)
    groups.append(Group("Suit", "Fabric", "primary", suit))

    belt = band("Belt", lambda y: ring_at(pelvis_rings(), y), -0.06, 0.10, 1.045, 0.035, steps=2)
    groups.append(Group("Belt", "Rubber", None, belt))

    buckle = rbox("Buckle", (0.24, 0.15, 0.05), pos=(0, 0.02, -0.47), bevel=0.02)
    buckle_in = rbox("BuckleIn", (0.12, 0.07, 0.03), pos=(0, 0.02, -0.495), bevel=0.01)
    loop_r = rbox("LoopR", (0.06, 0.2, 0.04), pos=(0.56, 0.02, -0.26), rot=(0, D(-50), 0), bevel=0.012)
    loop_l = rbox("LoopL", (0.06, 0.2, 0.04), pos=(-0.56, 0.02, -0.26), rot=(0, D(50), 0), bevel=0.012)
    groups.append(G("Metal", "Titanium", None, buckle, loop_r, loop_l))
    groups.append(G("BuckleCore", "Composite", None, buckle_in))

    pouches = []
    for side in (1, -1):
        pouches.append(rbox(f"Pouch{side}", (0.24, 0.24, 0.13), pos=(side * 0.60, -0.04, 0.12),
                            rot=(0, side * D(78), 0), bevel=0.04))
        pouches.append(rbox(f"Flap{side}", (0.25, 0.08, 0.14), pos=(side * 0.61, 0.08, 0.12),
                            rot=(D(-6), side * D(78), 0), bevel=0.025))
    pouches.append(rbox("RearPouch", (0.38, 0.22, 0.14), pos=(0, -0.02, 0.48), bevel=0.05))
    groups.append(G("Pouches", "Fabric", "secondary", *pouches))

    tabs = [rbox(f"Tab{s}", (0.05, 0.07, 0.02), pos=(s * 0.61, 0.07, 0.04), rot=(0, s * D(78), 0), bevel=0.008)
            for s in (1, -1)]
    groups.append(G("Accent", "Accent", "accent", *tabs))
    return groups


# --------------------------------------------------------------------------
# ARMS — sleeves, shoulder pads, elbow bellows, forearm guard, wrist computer
# --------------------------------------------------------------------------

def folded(rings, amp=0.018, seed=0):
    """Give fabric rings irregular, natural folds (deterministic per seed)."""
    rng = np.random.default_rng(seed)
    out = []
    for r in rings:
        p1, p2, p3 = rng.uniform(0, 2 * math.pi, 3)
        a = amp * rng.uniform(0.5, 1.0)
        mod = (lambda a, p1, p2, p3: lambda t: 1.0 + a * (0.55 * math.sin(3 * t + p1) + 0.3 * math.sin(5 * t + p2)
                                                         + 0.15 * math.sin(9 * t + p3)))(a, p1, p2, p3)
        out.append(Ring(r.y, r.rx, r.rz, r.cx, r.cz, r.n, mod))
    return out


def bellows(name, y0, y1, r0, r1, cx=0.0, cz=0.0, folds=7, depth=0.07, n=2.1, t0=0.0, t1=2 * math.pi):
    rs = []
    steps = folds * 2
    for i in range(steps + 1):
        u = i / steps
        y = y0 + (y1 - y0) * u
        r = r0 + (r1 - r0) * u
        k = 1.0 if i % 2 == 0 else 1.0 - depth
        rs.append(Ring(y, r * k, r * k * 1.03, cx=cx, cz=cz, n=n))
    closed = abs(t1 - t0 - 2 * math.pi) < 1e-6
    o = shell(name, rs, segs=24 if closed else 12, t0=t0, t1=t1)
    if not closed:
        o = solidify(o, 0.015, offset=-1.0)
    return o


def build_upper_arm_right():
    groups = []
    rs = folded(with_seams([r for r in upper_arm_rings() if r.y > -0.27] + [Ring(-0.26, 0.218, 0.224, cx=ARM_CX, n=2.1)], [0.08]), 0.012, 1)
    sleeve = shell("Sleeve", rs, segs=24)
    groups.append(Group("Suit", "Fabric", "primary", sleeve))

    elbow = bellows("Elbow", -0.24, -0.42, 0.206, 0.202, cx=ARM_CX, folds=4, depth=0.07)
    # joint filler: keeps the inside of the elbow closed when the arm bends
    joint = MB()
    ellipsoid_patch(joint, (ARM_CX, -0.334, 0.0), (0.19, 0.19, 0.19), -math.pi, math.pi, -D(85), D(85), nu=16, nv=8)
    joint = joint.to_object("ElbowJoint")
    groups.append(G("Flex", "Rubber", None, elbow, joint))

    # Shoulder pad over the deltoid (outer side = +X for the right arm)
    mb = MB()
    pc = (ARM_CX, 0.26, 0.0)
    ellipsoid_patch(mb, pc, (0.29, 0.30, 0.295), D(15), D(165), D(-5), D(84), nu=16, nv=10)
    pad = solidify(mb.to_object("Pad"), 0.05, offset=1.0, bevel=0.012)
    shade(pad, 45)
    mb = MB()
    ellipsoid_patch(mb, (ARM_CX, 0.10, 0.0), (0.265, 0.27, 0.27), D(25), D(155), D(-4), D(22), nu=14, nv=3)
    pad2 = solidify(mb.to_object("Pad2"), 0.04, offset=1.0, bevel=0.01)
    shade(pad2, 45)
    groups.append(G("Plates", "Panel", "secondary", pad, pad2))

    mb = MB()
    ellipsoid_patch(mb, pc, (0.348, 0.358, 0.353), D(70), D(110), D(30), D(40), nu=6, nv=2)
    stripe = solidify(mb.to_object("PadStripe"), 0.012, offset=1.0)
    groups.append(G("Accent", "Accent", "accent", stripe))

    mb = MB()
    torus(mb, 0.226, 0.02, segs=32, tube=6, xf=Matrix.Translation((ARM_CX, -0.19, 0)))
    cuff = mb.to_object("ArmRing")
    shade(cuff, 60)
    groups.append(G("Metal", "Titanium", None, cuff))
    return groups


def build_upper_arm_left_extras():
    """Mission emblem on the left sleeve (curved decal)."""
    rs = [ring_at(upper_arm_rings(), y) for y in (-0.16, 0.06)]
    left_rs = [Ring(r.y, r.rx, r.rz, cx=-r.cx, cz=r.cz, n=r.n) for r in rs]
    em = decal_patch("SleeveEmblem", left_rs, math.pi - D(34), math.pi + D(34), k=1.02)
    flip_u(em)
    return [Group("Emblem", "Emblem", "emblem", em)]


def build_lower_arm_right():
    groups = []
    rs = folded(with_seams(lower_arm_rings(), [-0.05]), 0.012, 2)
    sleeve = shell("Sleeve", rs, segs=24)
    groups.append(Group("Suit", "Fabric", "primary", sleeve))

    mb = MB()
    torus(mb, 0.16, 0.03, segs=32, tube=8, xf=Matrix.Translation((ARM_CX, -0.47, 0)) @ Matrix.Diagonal((1, 1, 1.07, 1)))
    cuff = mb.to_object("WristRing")
    shade(cuff, 60)
    groups.append(G("Metal", "Titanium", None, cuff))
    return groups


def build_forearm_guard_right():
    groups = []
    rs = [ring_at(lower_arm_rings(), y) for y in np.linspace(-0.34, 0.26, 5)]
    guard = shell("Guard", rs, segs=10, t0=-D(62), t1=D(62), k=1.07, thick=0.045, bevel=0.01, sharp=45)
    groups.append(G("Plates", "Panel", "secondary", guard))
    srs = [ring_at(lower_arm_rings(), y) for y in np.linspace(-0.30, 0.20, 4)]
    stripe = shell("GuardStripe", srs, segs=3, t0=-D(40), t1=-D(31), k=1.07, lift=0.049, thick=0.01)
    groups.append(G("Accent", "Accent", "accent", stripe))
    straps = [band(f"Strap{i}", lambda y: ring_at(lower_arm_rings(), y), y, y + 0.05, 1.03, 0.02, segs=28, steps=1)
              for i, y in enumerate((-0.38, 0.28))]
    groups.append(G("Straps", "Rubber", None, *straps))
    return groups


def build_wrist_computer_left():
    """Signature wrist computer on the LEFT forearm, outer side (-X)."""
    groups = []
    cx = -ARM_CX  # left arm centre is mirrored
    outer = cx - 0.195
    housing = rbox("Housing", (0.08, 0.46, 0.30), pos=(outer - 0.02, -0.10, 0.0), bevel=0.03)
    cradle = rbox("Cradle", (0.05, 0.50, 0.34), pos=(outer + 0.02, -0.10, 0.0), bevel=0.02)
    groups.append(G("Body", "Composite", None, housing, cradle))
    bezel = rbox("Bezel", (0.03, 0.40, 0.26), pos=(outer - 0.065, -0.10, 0.0), bevel=0.012)
    sensor = cyl("Sensor", 0.04, 0.05, pos=(outer - 0.03, 0.19, 0.0), rot=(0, 0, D(90)), segs=16, bevel=0.01)
    groups.append(G("Bezel", "Panel", "secondary", bezel))
    screen = rbox("Screen", (0.008, 0.33, 0.21), pos=(outer - 0.081, -0.10, 0.0), bevel=0.0)
    groups.append(G("Screen", "Neon", "screen", screen))
    buttons = [cyl(f"Btn{i}", 0.022, 0.03, pos=(outer - 0.02, -0.30 + i * 0.06, -0.16), rot=(D(90), 0, 0), segs=12, bevel=0.005)
               for i in range(3)]
    groups.append(G("Metal", "Titanium", None, sensor, *buttons))
    dial = cyl("Dial", 0.03, 0.03, pos=(outer - 0.02, 0.08, 0.165), rot=(D(90), 0, 0), segs=16, bevel=0.006)
    groups.append(G("Accent", "Accent", "accent", dial))
    straps = [band(f"Strap{i}", lambda y: Ring(y, 0.18, 0.195, cx=cx, n=2.1), y, y + 0.05, 1.0, 0.02, segs=28, steps=1)
              for i, y in enumerate((-0.30, 0.06))]
    groups.append(G("Straps", "Rubber", None, *straps))
    return groups


# --------------------------------------------------------------------------
# GLOVES (Hand) — anatomical, fingers slightly curled, palm toward the body
# --------------------------------------------------------------------------

def build_glove_right():
    groups = []
    c = ARM_CX
    rs = [
        Ring(0.24, 0.165, 0.18, cx=c, n=2.1),
        Ring(0.12, 0.15, 0.18, cx=c, n=2.1),
        Ring(0.02, 0.120, 0.215, cx=c - 0.01, n=2.6),
        Ring(-0.12, 0.110, 0.232, cx=c - 0.015, n=3.0),
        Ring(-0.26, 0.100, 0.230, cx=c - 0.02, n=3.0),
        Ring(-0.33, 0.090, 0.215, cx=c - 0.025, n=2.8),
        Ring(-0.36, 0.060, 0.17, cx=c - 0.03, n=2.4),
    ]
    palm = shell("Palm", rs, segs=28, cap_end=False, cap_start=True)
    fingers = []
    # index (front, -Z) ... little finger (back, +Z)
    for zf, ln, rr in ((-0.155, 0.25, 0.050), (-0.052, 0.27, 0.052), (0.052, 0.25, 0.050), (0.150, 0.20, 0.045)):
        y0 = -0.30
        pts = [(c - 0.02, y0, zf), (c - 0.035, y0 - ln * 0.45, zf), (c - 0.075, y0 - ln * 0.85, zf * 0.97),
               (c - 0.11, y0 - ln, zf * 0.95)]
        fingers.append(sweep(f"F{zf}", pts, rr, segs=8, samples=4, taper=lambda u: 1.0 - 0.18 * u))
    thumb = sweep("Thumb", [(c - 0.04, -0.02, -0.18), (c - 0.08, -0.14, -0.25), (c - 0.12, -0.25, -0.26),
                            (c - 0.14, -0.31, -0.24)], 0.058, segs=8, samples=4, taper=lambda u: 1.0 - 0.2 * u)
    groups.append(G("Glove", "Fabric", "secondary", palm, *fingers, thumb))

    # Knuckle guard on the back of the hand (+X for the right hand)
    krs = [Ring(y, 0.11, 0.232, cx=c - 0.015, n=3.0) for y in np.linspace(-0.30, -0.08, 4)]
    knuckle = shell("Knuckle", krs, segs=10, t0=-D(60), t1=D(60), k=1.06, thick=0.03, bevel=0.01, sharp=45)
    groups.append(G("Plates", "Panel", "secondary", knuckle))
    # Grip pads (palm side, -X) and fingertip caps
    prs = [Ring(y, 0.11, 0.232, cx=c - 0.015, n=3.0) for y in np.linspace(-0.28, -0.02, 4)]
    grip = shell("Grip", prs, segs=10, t0=math.pi - D(60), t1=math.pi + D(60), k=1.06, thick=0.02, bevel=0.006, sharp=45)
    groups.append(G("Grip", "Rubber", None, grip))
    cuff_rs = [Ring(0.26, 0.17, 0.185, cx=c, n=2.1), Ring(0.18, 0.165, 0.18, cx=c, n=2.1)]
    cuff = shell("Cuff", cuff_rs, segs=28, k=1.04, thick=0.025, bevel=0.006)
    groups.append(G("Accent", "Accent", "accent", cuff))
    return groups


# --------------------------------------------------------------------------
# LEGS — thighs, knee pads, shin guards, accent stripe, thigh pouch
# --------------------------------------------------------------------------

def build_upper_leg_right():
    groups = []
    rs = folded(with_seams(upper_leg_rings(), [0.25, -0.25]), 0.014, 3)
    suit = shell("Suit", rs, segs=28)
    groups.append(Group("Suit", "Fabric", "primary", suit))
    srs = [ring_at(upper_leg_rings(), y) for y in np.linspace(-0.46, 0.55, 6)]
    stripe = shell("Stripe", srs, segs=2, t0=-D(5), t1=D(5), k=1.025, thick=0.01)
    groups.append(G("Accent", "Accent", "accent", stripe))
    return groups


def build_thigh_pouch_right():
    c = LEG_CX
    body = rbox("Pouch", (0.11, 0.34, 0.28), pos=(c + 0.30, 0.12, -0.02), rot=(0, 0, D(-3)), bevel=0.035)
    flap = rbox("Flap", (0.12, 0.10, 0.29), pos=(c + 0.305, 0.26, -0.02), rot=(0, 0, D(-3)), bevel=0.025)
    snap = cyl("Snap", 0.025, 0.02, pos=(c + 0.37, 0.25, -0.02), rot=(0, 0, D(90)), segs=12, bevel=0.004)
    return [G("Pouch", "Fabric", "secondary", body, flap), G("Metal", "Titanium", None, snap)]


def build_lower_leg_right():
    groups = []
    rs = folded(with_seams(lower_leg_rings(), [0.0]), 0.012, 4)
    suit = shell("Suit", rs, segs=28)
    groups.append(Group("Suit", "Fabric", "primary", suit))
    mb = MB()
    ellipsoid_patch(mb, (LEG_CX, 0.28, -0.03), (0.215, 0.19, 0.225), -D(62), D(62), D(-50), D(62), nu=14, nv=10)
    knee = solidify(mb.to_object("Knee"), 0.04, offset=1.0, bevel=0.012)
    shade(knee, 45)
    shin_rs = [ring_at(lower_leg_rings(), y) for y in np.linspace(-0.22, 0.06, 4)]
    shin = shell("Shin", shin_rs, segs=10, t0=FRONT - D(42), t1=FRONT + D(42), k=1.05, thick=0.03, bevel=0.01, sharp=45)
    groups.append(G("Plates", "Panel", "secondary", knee, shin))
    mb = MB()
    ellipsoid_patch(mb, (LEG_CX, 0.28, -0.03), (0.262, 0.237, 0.272), -D(36), D(36), D(-14), D(-6), nu=8, nv=2)
    kstripe = solidify(mb.to_object("KneeStripe"), 0.01, offset=1.0)
    groups.append(G("Accent", "Accent", "accent", kstripe))
    kj = MB()
    ellipsoid_patch(kj, (LEG_CX, 0.294, 0.0), (0.19, 0.19, 0.19), -math.pi, math.pi, -D(85), D(85), nu=16, nv=8)
    kj = kj.to_object("KneeJoint")
    back = bellows("KneeBack", 0.40, 0.14, 0.228, 0.228, cx=LEG_CX, cz=0.01, folds=4, depth=0.05, t0=BACK - D(75), t1=BACK + D(75))
    groups.append(G("Flex", "Rubber", None, back, kj))
    return groups


# --------------------------------------------------------------------------
# BOOTS (Foot) — sole with tread grooves, hard upper, toe cap, ankle ring
# --------------------------------------------------------------------------

BOOT_XF = Matrix.Rotation(D(90), 4, 'X')  # loft axis (local Y) -> +Z length; local Z -> -Y height


def boot_section(z, hw, cy, hh, n=2.6, cx=LEG_CX):
    # Ring point (cx+x, z, cz+zz) -> Rx(90): (x, -(cz+zz), z)  => height = -(cz+zz)
    return Ring(z, hw * 0.93, hh, cx=cx, cz=-cy, n=n)


def build_boot_right():
    groups = []
    # Upper: from heel (+Z) to toe (-Z); the loft runs along +Z so order heel->toe is descending
    upper_secs = [
        boot_section(0.30, 0.10, 0.02, 0.07),
        boot_section(0.27, 0.175, 0.03, 0.11),
        boot_section(0.12, 0.195, 0.035, 0.115),
        boot_section(-0.08, 0.205, 0.01, 0.095),
        boot_section(-0.28, 0.205, -0.02, 0.075),
        boot_section(-0.44, 0.19, -0.035, 0.06),
        boot_section(-0.52, 0.15, -0.04, 0.05),
        boot_section(-0.555, 0.07, -0.045, 0.035),
    ]
    upper_secs = sorted(upper_secs, key=lambda r: r.y)
    up = shell("Upper", upper_secs, segs=24, xf=BOOT_XF, cap_start=True, cap_end=True)
    # Ankle shaft rising into the lower leg
    shaft_rs = [Ring(-0.02, 0.18, 0.20, cx=LEG_CX, cz=0.08, n=2.3),
                Ring(0.14, 0.188, 0.205, cx=LEG_CX, cz=0.03, n=2.2),
                Ring(0.32, 0.19, 0.208, cx=LEG_CX, cz=0.0, n=2.2),
                Ring(0.44, 0.205, 0.228, cx=LEG_CX, cz=0.0, n=2.2)]
    shaft = shell("Shaft", with_seams(shaft_rs, [0.22]), segs=24, thick=0.02, offset=-1.0)
    groups.append(G("Upper", "Fabric", "secondary", up, shaft))

    # Sole with tread grooves
    sole_secs = [
        boot_section(0.32, 0.12, -0.11, 0.035, n=5),
        boot_section(0.29, 0.195, -0.112, 0.04, n=5),
        boot_section(0.10, 0.215, -0.112, 0.04, n=5),
        boot_section(-0.10, 0.222, -0.112, 0.04, n=5),
        boot_section(-0.32, 0.222, -0.110, 0.04, n=5),
        boot_section(-0.48, 0.205, -0.105, 0.04, n=5),
        boot_section(-0.56, 0.16, -0.10, 0.038, n=4),
        boot_section(-0.59, 0.08, -0.095, 0.03, n=3),
    ]
    sole_secs = with_seams(sorted(sole_secs, key=lambda r: r.y), [0.22, 0.14, -0.14, -0.22, -0.30, -0.38], depth=0.012, width=0.015)
    sole = shell("Sole", sole_secs, segs=24, xf=BOOT_XF, cap_start=True, cap_end=True, sharp=40)
    groups.append(G("Sole", "Rubber", None, sole))

    # Toe cap and heel counter (hard primary panels)
    toe_secs = sorted([boot_section(z, hw * 1.05, cy, hh * 1.06) for z, hw, cy, hh in
                       ((-0.30, 0.205, -0.02, 0.075), (-0.44, 0.19, -0.035, 0.06), (-0.52, 0.15, -0.04, 0.05),
                        (-0.56, 0.075, -0.045, 0.036))], key=lambda r: r.y)
    toe = shell("Toe", toe_secs, segs=16, t0=-math.pi * 0.98, t1=-math.pi * 0.02, xf=BOOT_XF, thick=0.025, bevel=0.006, sharp=50)
    heel_rs = [Ring(y, 0.18, 0.20, cx=LEG_CX, cz=0.09, n=2.4) for y in (-0.06, 0.06, 0.14)]
    heel = shell("Heel", heel_rs, segs=10, t0=BACK - D(70), t1=BACK + D(70), k=1.05, thick=0.03, bevel=0.008, sharp=45)
    groups.append(G("Caps", "Panel", "secondary", toe, heel))

    # Straps across the instep with titanium buckles; ankle ring
    straps = []
    buckles = []
    for i, (z, y) in enumerate(((-0.16, 0.10), (-0.33, 0.058))):
        s = rbox(f"Strap{i}", (0.41, 0.03, 0.08), pos=(LEG_CX, y, z), rot=(D(-12), 0, 0), bevel=0.012)
        straps.append(s)
        buckles.append(rbox(f"Buckle{i}", (0.03, 0.06, 0.09), pos=(LEG_CX + 0.20, y - 0.035, z), rot=(D(-12), 0, 0), bevel=0.01))
    groups.append(G("Straps", "Composite", None, *straps))
    mb = MB()
    torus(mb, 0.21, 0.028, segs=32, tube=8, xf=Matrix.Translation((LEG_CX, 0.43, 0.0)) @ Matrix.Diagonal((1, 1, 1.1, 1)))
    ankle = mb.to_object("AnkleRing")
    shade(ankle, 60)
    groups.append(G("Metal", "Titanium", None, ankle, *buckles))
    tab = rbox("HeelTab", (0.07, 0.12, 0.03), pos=(LEG_CX, 0.36, 0.245), rot=(D(6), 0, 0), bevel=0.01)
    groups.append(G("Accent", "Accent", "accent", tab))
    return groups


# --------------------------------------------------------------------------
# BACKPACK (UpperTorso, back) — chassis, O2 tanks, frame, hoses, pouch
# --------------------------------------------------------------------------

def build_backpack():
    groups = []
    z0 = 0.47  # torso back surface
    chassis = rbox("Chassis", (1.02, 1.12, 0.30), pos=(0, 0.10, z0 + 0.17), bevel=0.07, taper=(0.86, 0.9))
    lid = rbox("Lid", (0.84, 0.10, 0.30), pos=(0, 0.69, z0 + 0.16), bevel=0.04)
    groups.append(G("Chassis", "Panel", "primary", chassis, lid))

    frame = []
    for x in (-0.52, 0.52):
        frame.append(cyl(f"Rail{x}", 0.032, 1.16, pos=(x, 0.10, z0 + 0.12), segs=14, bevel=0.0))
    frame.append(cyl("TopBar", 0.03, 1.04, pos=(0, 0.66, z0 + 0.36), rot=(0, 0, D(90)), segs=14, bevel=0.0))
    frame.append(rbox("Mount", (0.6, 0.5, 0.06), pos=(0, 0.12, z0 + 0.0), bevel=0.02))
    groups.append(G("Frame", "Aluminum", None, *frame))

    tanks = []
    bands = []
    valves = []
    for x in (-0.27, 0.27):
        t_rs = [Ring(-0.36, 0.02, 0.02, cx=x, cz=z0 + 0.43, n=2.0)]
        for y, r in ((-0.35, 0.07), (-0.33, 0.105), (-0.30, 0.12), (0.34, 0.12), (0.37, 0.105), (0.39, 0.07), (0.40, 0.02)):
            t_rs.append(Ring(y + 0.06, r, r, cx=x, cz=z0 + 0.43, n=2.0))
        tanks.append(shell(f"Tank{x}", t_rs, segs=20, cap_start=True, cap_end=True))
        for yb in (-0.16, 0.30):
            mb = MB()
            torus(mb, 0.124, 0.018, segs=20, tube=4, xf=Matrix.Translation((x, yb, z0 + 0.43)))
            o = mb.to_object(f"Band{x}{yb}")
            shade(o, 60)
            bands.append(o)
        valves.append(cyl(f"Valve{x}", 0.04, 0.10, pos=(x, 0.50, z0 + 0.43), segs=16, bevel=0.01))
        valves.append(cyl(f"Knob{x}", 0.055, 0.025, pos=(x, 0.555, z0 + 0.43), segs=16, bevel=0.006))
    groups.append(G("Tanks", "Titanium", None, *tanks, *valves))
    groups.append(G("Accent", "Accent", "accent", *bands))

    vent = rbox("Vent", (0.26, 0.70, 0.06), pos=(0, 0.02, z0 + 0.335), bevel=0.02)
    slats = [rbox(f"Slat{i}", (0.20, 0.022, 0.03), pos=(0, -0.24 + i * 0.07, z0 + 0.37), bevel=0.0) for i in range(6)]
    groups.append(G("Vents", "Composite", None, vent, *slats))
    light = rbox("Status", (0.16, 0.025, 0.02), pos=(0, 0.25, z0 + 0.372), bevel=0.004)
    groups.append(G("Indicators", "Neon", "lamp", light))

    pouch = rbox("Pouch", (0.80, 0.24, 0.28), pos=(0, -0.60, z0 + 0.18), bevel=0.08)
    pflap = rbox("PouchFlap", (0.82, 0.08, 0.29), pos=(0, -0.50, z0 + 0.185), bevel=0.03)
    groups.append(G("Pouch", "Fabric", "secondary", pouch, pflap))

    # Life-support hoses from the tank valves over the shoulders to the chest ports
    hoses = []
    for s in (1, -1):
        pts = [(s * 0.27, 0.53, z0 + 0.43), (s * 0.30, 0.70, z0 + 0.40), (s * 0.37, 0.80, z0 + 0.18),
               (s * 0.40, 0.79, 0.44)]
        hoses.append(sweep(f"Hose{s}", pts, 0.045, segs=8, samples=8, ribs=0.12, rib_freq=70.0))
    groups.append(G("Hoses", "Rubber", None, *hoses))

    # Identification markings between the tank valves (back-facing quad, +Z normal)
    mk = MB()
    zf = z0 + 0.327
    p = [(-0.18, 0.48, zf), (0.18, 0.48, zf), (0.18, 0.63, zf), (-0.18, 0.63, zf)]
    ids = [mk.add_v(q) for q in p]
    mk.add_f(tuple(ids), ((1, 0), (0, 0), (0, 0.83), (1, 0.83)))
    marks = mk.to_object("Markings")
    groups.append(Group("Markings", "Markings", "markings", marks))
    return groups


def build_antenna():
    z0 = 0.47
    base = cyl("Base", 0.05, 0.08, pos=(-0.40, 0.76, z0 + 0.26), segs=16, bevel=0.01)
    mast = cyl("Mast", 0.014, 0.62, pos=(-0.40, 1.08, z0 + 0.26), segs=10, bevel=0.0, r2=0.01)
    tip = cyl("Tip", 0.022, 0.04, pos=(-0.40, 1.40, z0 + 0.26), segs=10, bevel=0.006)
    return [G("Metal", "Titanium", None, base, mast), G("Indicators", "Neon", "lamp", tip)]


def build_shoulder_light():
    pos = (0.84, 0.80, -0.20)
    housing = rbox("Housing", (0.15, 0.13, 0.24), pos=pos, rot=(D(-8), 0, 0), bevel=0.035)
    fins = [rbox(f"Fin{i}", (0.16, 0.012, 0.12), pos=(pos[0], pos[1] + 0.07, pos[2] + 0.03 + i * 0.0), rot=(D(-8), 0, 0), bevel=0.004)
            for i in range(1)]
    bracket = rbox("Bracket", (0.08, 0.10, 0.10), pos=(pos[0], pos[1] - 0.09, pos[2] + 0.04), bevel=0.015)
    bezel = cyl("Bezel", 0.06, 0.03, pos=(pos[0], pos[1] - 0.017, pos[2] - 0.125), rot=(D(82), 0, 0), segs=20, bevel=0.006)
    lens = cyl("Lens", 0.046, 0.012, pos=(pos[0], pos[1] - 0.019, pos[2] - 0.142), rot=(D(82), 0, 0), segs=20, bevel=0.0)
    return [G("Housing", "Composite", None, housing, *fins), G("Metal", "Titanium", None, bracket, bezel),
            Group("Lens", "Neon", "lamp", lens)]


# --------------------------------------------------------------------------
# Registry
# --------------------------------------------------------------------------

def _mirror_groups(groups, suffix="L"):
    out = []
    for g in groups:
        out.append(Group(g.role, g.material, g.tint, mirror_x(g.obj, g.obj.name + "_" + suffix)))
    return out


def build_all():
    """Returns {item_id: {category, parts: {bodyPart: [Group]}}}."""
    items = {}

    def add(item, category, part, groups):
        items.setdefault(item, {"category": category, "parts": {}})["parts"].setdefault(part, []).extend(groups)

    add("Pioneer_Helmet", "Helmet", "Head", build_helmet())
    add("Pioneer_Suit", "Suit", "UpperTorso", build_torso())
    add("Pioneer_Suit", "Suit", "LowerTorso", build_pelvis())

    ua = build_upper_arm_right()
    add("Pioneer_Suit", "Suit", "RightUpperArm", ua)
    add("Pioneer_Suit", "Suit", "LeftUpperArm", _mirror_groups(ua) + build_upper_arm_left_extras())
    la = build_lower_arm_right()
    add("Pioneer_Suit", "Suit", "RightLowerArm", la + build_forearm_guard_right())
    add("Pioneer_Suit", "Suit", "LeftLowerArm", _mirror_groups(la))
    add("Pioneer_WristComputer", "WristComputer", "LeftLowerArm", build_wrist_computer_left())

    ul = build_upper_leg_right()
    add("Pioneer_Suit", "Suit", "RightUpperLeg", ul)
    add("Pioneer_Suit", "Suit", "LeftUpperLeg", _mirror_groups(ul))
    ll = build_lower_leg_right()
    add("Pioneer_Suit", "Suit", "RightLowerLeg", ll)
    add("Pioneer_Suit", "Suit", "LeftLowerLeg", _mirror_groups(ll))

    gl = build_glove_right()
    add("Pioneer_Gloves", "Gloves", "RightHand", gl)
    add("Pioneer_Gloves", "Gloves", "LeftHand", _mirror_groups(gl))
    bt = build_boot_right()
    add("Pioneer_Boots", "Boots", "RightFoot", bt)
    add("Pioneer_Boots", "Boots", "LeftFoot", _mirror_groups(bt))

    add("Pioneer_Backpack", "Backpack", "UpperTorso", build_backpack())
    add("Acc_ShoulderLight", "Accessory", "UpperTorso", build_shoulder_light())
    add("Acc_Antenna", "Accessory", "UpperTorso", build_antenna())
    add("Acc_ThighPouch", "Accessory", "RightUpperLeg", build_thigh_pouch_right())
    return items


# Equipment attachment points (part-local position in studs, rotation in degrees XYZ)
ATTACHMENTS = [
    # name, part, position, rotation
    ("TV_ToolMount_Back", "UpperTorso", (0.0, 0.05, 0.98), (0, 0, 35)),
    ("TV_ToolMount_PackSide", "UpperTorso", (0.62, 0.0, 0.66), (0, 0, -12)),
    ("TV_ToolMount_HipLeft", "LowerTorso", (-0.74, -0.10, 0.02), (0, 0, 8)),
    ("TV_ToolMount_HipRight", "LowerTorso", (0.74, -0.10, 0.02), (0, 0, -8)),
    ("TV_ToolMount_Chest", "UpperTorso", (-0.32, 0.20, -0.60), (0, 0, 0)),
    ("TV_ShoulderLight", "UpperTorso", (0.84, 0.783, -0.36), (-8, 0, 0)),
    ("TV_WristScreen", "LeftLowerArm", (-ARM_CX - 0.195 - 0.09, -0.10, 0.0), (0, 0, 0)),
    ("TV_VisorPivot", "Head", HELMET_C, (0, 0, 0)),
    ("TV_HelmetLamp", "Head", (HELMET_R[0] + 0.1, -0.08, 0.03), (0, 0, 0)),
    ("TV_BackpackStatus", "UpperTorso", (0.0, 0.25, 0.85), (0, 0, 0)),
    ("TV_DustEmitter", "LowerTorso", (0.0, -0.4, 0.0), (0, 0, 0)),
]
