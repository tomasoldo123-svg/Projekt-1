"""Geometry helpers for the Pioneer Suit build.

All geometry is authored in ROBLOX part-local space (X right, Y up, -Z forward,
1 unit = 1 stud) and converted to Blender space (X right, Y forward(-), Z up)
only when a finished mesh is exported. Keeping authoring in Roblox space means
every coordinate in this file can be compared 1:1 with Studio.
"""

from __future__ import annotations

import math

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector

TILE = 1.1  # studs covered by one texture tile (texel density ~930 px/stud)

# Roblox (x, y, z) -> Blender (x, -z, y); the FBX exporter's default
# axis conversion maps Blender back to Y-up, -Z forward, i.e. Roblox space.
RB_TO_BL = Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))


# --------------------------------------------------------------------------
# Low-level mesh assembly
# --------------------------------------------------------------------------

class MB:
    """Minimal mesh builder: vertices + faces with per-corner UVs."""

    def __init__(self):
        self.v: list[tuple[float, float, float]] = []
        self.f: list[tuple[int, ...]] = []
        self.uv: list[tuple[tuple[float, float], ...]] = []
        self.smooth: list[bool] = []

    def add_v(self, p):
        self.v.append(tuple(float(c) for c in p))
        return len(self.v) - 1

    def add_f(self, idx, uvs, smooth=True):
        self.f.append(tuple(idx))
        self.uv.append(tuple(uvs))
        self.smooth.append(smooth)

    def to_object(self, name, merge=True):
        me = bpy.data.meshes.new(name)
        me.from_pydata(self.v, [], self.f)
        uvl = me.uv_layers.new(name="UVMap")
        li = 0
        for poly, uvs in zip(me.polygons, self.uv):
            for k, loop_index in enumerate(poly.loop_indices):
                uvl.data[loop_index].uv = uvs[k]
            li += 1
        for poly, s in zip(me.polygons, self.smooth):
            poly.use_smooth = s
        me.validate()
        obj = bpy.data.objects.new(name, me)
        bpy.context.scene.collection.objects.link(obj)
        if merge:
            bm = bmesh.new()
            bm.from_mesh(me)
            bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
            bm.to_mesh(me)
            bm.free()
        return obj


def superellipse(t, rx, rz, n):
    c, s = math.cos(t), math.sin(t)
    e = 2.0 / n
    return (rx * math.copysign(abs(c) ** e, c), rz * math.copysign(abs(s) ** e, s))


class Ring:
    """Cross-section at height y. Angle t=0 points +X, t=+pi/2 points +Z (back)."""

    def __init__(self, y, rx, rz, cx=0.0, cz=0.0, n=2.4, mod=None):
        self.y, self.rx, self.rz, self.cx, self.cz, self.n = y, rx, rz, cx, cz, n
        self.mod = mod  # optional f(t) -> radial scale multiplier

    def point(self, t):
        x, z = superellipse(t, self.rx, self.rz, self.n)
        if self.mod is not None:
            k = self.mod(t)
            x, z = x * k, z * k
        return (self.cx + x, self.y, self.cz + z)

    def scaled(self, k, dy=0.0):
        return Ring(self.y + dy, self.rx * k, self.rz * k, self.cx, self.cz, self.n, self.mod)


def lerp_ring(a: Ring, b: Ring, u: float) -> Ring:
    L = lambda p, q: p + (q - p) * u
    return Ring(L(a.y, b.y), L(a.rx, b.rx), L(a.rz, b.rz), L(a.cx, b.cx), L(a.cz, b.cz), L(a.n, b.n),
                a.mod if u < 0.5 else b.mod)


def with_seams(rings, seam_ys, depth=0.011, width=0.012):
    """Insert shallow grooves (panel seams / stitch lines) into a ring stack."""
    out = list(rings)
    for sy in seam_ys:
        for i in range(len(out) - 1):
            a, b = out[i], out[i + 1]
            lo, hi = sorted((a.y, b.y))
            if lo < sy < hi:
                u = (sy - a.y) / (b.y - a.y)
                mid = lerp_ring(a, b, u)
                du = width / abs(b.y - a.y)
                r0 = lerp_ring(a, b, max(u - du, 0.0))
                r2 = lerp_ring(a, b, min(u + du, 1.0))
                k = 1.0 - depth / max(mid.rx, mid.rz)
                out[i + 1:i + 1] = [r0, mid.scaled(k), r2]
                break
    return out


def loft(mb: MB, rings, segs=32, t0=0.0, t1=2 * math.pi, cap_start=False, cap_end=False,
         xf=None, uv_offset=(0.0, 0.0)):
    """Skin a stack of rings. xf: optional 4x4 Matrix applied to points (Roblox space)."""
    closed = abs((t1 - t0) - 2 * math.pi) < 1e-6
    rings = sorted(rings, key=lambda r: r.y)  # winding below assumes ascending y
    n = segs
    ts = [t0 + (t1 - t0) * i / n for i in range(n + 1)]
    grid = []
    pts_all = []
    for r in rings:
        pts = [r.point(t) for t in ts]
        if xf is not None:
            pts = [tuple(xf @ Vector(p)) for p in pts]
        pts_all.append(pts)
        grid.append([mb.add_v(p) for p in pts])
    # UVs: u = arc length along the ring (averaged), v = distance along the stack
    us = []
    for pts in pts_all:
        acc = [0.0]
        for i in range(1, len(pts)):
            acc.append(acc[-1] + math.dist(pts[i], pts[i - 1]))
        us.append(acc)
    vs = [0.0]
    for j in range(1, len(rings)):
        a, b = pts_all[j - 1], pts_all[j]
        vs.append(vs[-1] + sum(math.dist(a[i], b[i]) for i in range(len(a))) / len(a))
    uo, vo = uv_offset
    for j in range(len(rings) - 1):
        for i in range(n):
            q = (grid[j][i], grid[j][i + 1], grid[j + 1][i + 1], grid[j + 1][i])
            uvq = ((uo + us[j][i] / TILE, vo + vs[j] / TILE), (uo + us[j][i + 1] / TILE, vo + vs[j] / TILE),
                   (uo + us[j + 1][i + 1] / TILE, vo + vs[j + 1] / TILE), (uo + us[j + 1][i] / TILE, vo + vs[j + 1] / TILE))
            # outward winding: rings ascend in y, t ascends from +X toward +Z
            mb.add_f(q[::-1], uvq[::-1])
    def cap(row_pts, row_idx, flip):
        c = np.mean(np.array(row_pts[:-1] if closed else row_pts), axis=0)
        ci = mb.add_v(c)
        for i in range(n):
            a, b = row_idx[i], row_idx[i + 1]
            pa, pb = row_pts[i], row_pts[i + 1]
            uv = ((pa[0] / TILE, pa[2] / TILE), (pb[0] / TILE, pb[2] / TILE), (c[0] / TILE, c[2] / TILE))
            tri = (a, b, ci)
            # (a, b, centre) faces -Y; the end cap (top) needs the reverse
            if flip:
                mb.add_f(tri[::-1], uv[::-1], smooth=False)
            else:
                mb.add_f(tri, uv, smooth=False)
    if cap_start:
        cap(pts_all[0], grid[0], flip=False)
    if cap_end:
        cap(pts_all[-1], grid[-1], flip=True)
    return grid


def ellipsoid_patch(mb: MB, center, radii, az0, az1, el0, el1, nu=24, nv=16, keep=None, xf=None):
    """Lat/long patch of an ellipsoid. Azimuth 0 = front (-Z), positive toward +X.
    keep(az, el) -> bool lets callers punch openings (e.g. a visor window)."""
    cx, cy, cz = center
    rx, ry, rz = radii
    def P(az, el):
        x = rx * math.cos(el) * math.sin(az)
        z = -rz * math.cos(el) * math.cos(az)
        y = ry * math.sin(el)
        p = (cx + x, cy + y, cz + z)
        return tuple(xf @ Vector(p)) if xf is not None else p
    idx = {}
    def V(i, j):
        if (i, j) not in idx:
            az = az0 + (az1 - az0) * i / nu
            el = el0 + (el1 - el0) * j / nv
            idx[(i, j)] = mb.add_v(P(az, el))
        return idx[(i, j)]
    for i in range(nu):
        for j in range(nv):
            azm = az0 + (az1 - az0) * (i + 0.5) / nu
            elm = el0 + (el1 - el0) * (j + 0.5) / nv
            if keep is not None and not keep(azm, elm):
                continue
            q = (V(i, j), V(i + 1, j), V(i + 1, j + 1), V(i, j + 1))
            span_u = (az1 - az0) * max(rx, rz) / TILE
            span_v = (el1 - el0) * ry / TILE
            uv = ((span_u * i / nu, span_v * j / nv), (span_u * (i + 1) / nu, span_v * j / nv),
                  (span_u * (i + 1) / nu, span_v * (j + 1) / nv), (span_u * i / nu, span_v * (j + 1) / nv))
            mb.add_f(q[::-1], uv[::-1])


def torus(mb: MB, R, r, segs=32, tube=10, xf=None, rz_scale=1.0, uv=True):
    """Torus around the local Y axis, in the XZ plane."""
    grid = []
    for i in range(segs + 1):
        a = 2 * math.pi * i / segs
        row = []
        for j in range(tube + 1):
            b = 2 * math.pi * j / tube
            rr = R + r * math.cos(b)
            p = (rr * math.cos(a), r * math.sin(b), rr * math.sin(a) * rz_scale)
            if xf is not None:
                p = tuple(xf @ Vector(p))
            row.append(mb.add_v(p))
        grid.append(row)
    L = 2 * math.pi * R / TILE
    l = 2 * math.pi * r / TILE
    for i in range(segs):
        for j in range(tube):
            q = (grid[i][j], grid[i + 1][j], grid[i + 1][j + 1], grid[i][j + 1])
            u0, u1 = L * i / segs, L * (i + 1) / segs
            v0, v1 = l * j / tube, l * (j + 1) / tube
            mb.add_f(q[::-1], ((u0, v1), (u1, v1), (u1, v0), (u0, v0)))


# --------------------------------------------------------------------------
# bmesh primitives (rounded boxes, cylinders) — Roblox space
# --------------------------------------------------------------------------

def _obj_from_bm(bm, name):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    obj = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(obj)
    return obj


def _bevel_sharp(bm, offset, segments=3, angle_deg=40.0):
    if offset <= 0:
        return
    bm.normal_update()
    edges = [e for e in bm.edges if len(e.link_faces) == 2 and
             e.calc_face_angle(0.0) > math.radians(angle_deg)]
    if edges:
        bmesh.ops.bevel(bm, geom=edges, offset=offset, offset_type='OFFSET', segments=segments,
                        profile=0.5, affect='EDGES', clamp_overlap=True)


def rot_xyz(rx=0.0, ry=0.0, rz=0.0):
    """Rotation matrix equal to Roblox CFrame.Angles(rx, ry, rz) (radians)."""
    return (Matrix.Rotation(rx, 4, 'X') @ Matrix.Rotation(ry, 4, 'Y') @ Matrix.Rotation(rz, 4, 'Z'))


def xform(pos=(0, 0, 0), rot=(0, 0, 0)):
    return Matrix.Translation(Vector(pos)) @ rot_xyz(*rot)


def rbox(name, size, pos=(0, 0, 0), rot=(0, 0, 0), bevel=0.04, segments=3, taper=None):
    """Rounded box. taper=(sx, sz) scales the +Y face for wedge-like plates."""
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0, calc_uvs=True)
    for v in bm.verts:
        x, y, z = v.co
        if taper is not None and y > 0:
            x *= taper[0]
            z *= taper[1]
        v.co = Vector((x * size[0], y * size[1], z * size[2]))
    _bevel_sharp(bm, bevel, segments)
    bm.transform(xform(pos, rot))
    obj = _obj_from_bm(bm, name)
    normalize_uv_density(obj)
    shade(obj, 35)
    return obj


def cyl(name, r, h, pos=(0, 0, 0), rot=(0, 0, 0), segs=24, bevel=0.015, r2=None, cap=True):
    """Cylinder along local Y."""
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=cap, cap_tris=False, segments=segs, radius1=r,
                          radius2=r if r2 is None else r2, depth=h,
                          matrix=Matrix.Rotation(math.radians(-90), 4, 'X'), calc_uvs=True)
    _bevel_sharp(bm, bevel, 2)
    bm.transform(xform(pos, rot))
    obj = _obj_from_bm(bm, name)
    normalize_uv_density(obj)
    shade(obj, 35)
    return obj


def from_mb(mb: MB, name, sharp_angle=None):
    obj = mb.to_object(name)
    if sharp_angle is not None:
        shade(obj, sharp_angle)
    return obj


# --------------------------------------------------------------------------
# Modifiers, shading, UV density
# --------------------------------------------------------------------------

def apply_modifiers(obj):
    dg = bpy.context.evaluated_depsgraph_get()
    ev = obj.evaluated_get(dg)
    me = bpy.data.meshes.new_from_object(ev)
    old = obj.data
    obj.modifiers.clear()
    obj.data = me
    bpy.data.meshes.remove(old)
    return obj


def solidify(obj, thickness, offset=1.0, bevel=0.0, rim=True):
    m = obj.modifiers.new("solid", 'SOLIDIFY')
    m.thickness = thickness
    m.offset = offset
    m.use_rim = rim
    m.use_even_offset = True
    if bevel > 0:
        b = obj.modifiers.new("bevel", 'BEVEL')
        b.width = bevel
        b.segments = 1
        b.limit_method = 'ANGLE'
        b.angle_limit = math.radians(50)
        b.harden_normals = False
    return apply_modifiers(obj)


def shade(obj, angle_deg):
    me = obj.data
    for p in me.polygons:
        p.use_smooth = True
    try:
        me.set_sharp_from_angle(angle=math.radians(angle_deg))
    except AttributeError:  # older Blender
        pass


def normalize_uv_density(obj):
    """Scale UVs so 1 UV unit == TILE studs (consistent texel density)."""
    me = obj.data
    if not me.uv_layers:
        return
    uvl = me.uv_layers.active.data
    a3 = 0.0
    a2 = 0.0
    for p in me.polygons:
        a3 += p.area
        pts = [uvl[li].uv for li in p.loop_indices]
        s = 0.0
        for i in range(len(pts)):
            x0, y0 = pts[i]
            x1, y1 = pts[(i + 1) % len(pts)]
            s += x0 * y1 - x1 * y0
        a2 += abs(s) * 0.5
    if a2 <= 1e-12:
        return
    k = math.sqrt(a3 / a2) / TILE
    for d in uvl:
        d.uv = d.uv * k


def join(objs, name):
    objs = [o for o in objs if o is not None]
    if not objs:
        return None
    for o in bpy.context.view_layer.objects:
        o.select_set(False)
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    with bpy.context.temp_override(active_object=objs[0], selected_editable_objects=objs,
                                   selected_objects=objs):
        bpy.ops.object.join()
    o = objs[0]
    o.name = name
    o.data.name = name
    return o


def mirror_x(obj, name):
    """Duplicate an object mirrored across X (Left <-> Right), fixing winding."""
    me = obj.data.copy()
    me.name = name
    me.transform(Matrix.Scale(-1, 4, Vector((1, 0, 0))))
    me.flip_normals()
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    return o


def push(obj, d):
    """Offset every vertex along its normal (used to float stripes/decals on plates)."""
    me = obj.data
    me.update()
    for v in me.vertices:
        v.co += v.normal * d
    me.update()


def tri_count(obj):
    return sum(len(p.vertices) - 2 for p in obj.data.polygons)


def bbox(obj):
    co = np.array([v.co[:] for v in obj.data.vertices])
    lo, hi = co.min(axis=0), co.max(axis=0)
    return (lo + hi) / 2, hi - lo
