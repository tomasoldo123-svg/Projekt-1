"""Procedural, tileable PBR texture library for the TINYVERSE Pioneer Suit.

Every map is generated from seeded noise, so the output is reproducible and
contains no third-party imagery. All tiling maps are 1024x1024 (the Roblox
SurfaceAppearance maximum) and wrap seamlessly because every noise field is
built in the frequency domain or with periodic functions.

Conventions
  * Color maps of tintable zones (fabric, panel, accent) are near-white so the
    runtime tint (SurfaceAppearance.Color) decides the final hue.
  * Normal maps are OpenGL style (+Y up / green = up), which is what Roblox
    SurfaceAppearance expects.
  * Roughness and metalness are single-channel grayscale PNGs.

Run with any Python that has numpy + Pillow:
    python textures.py <output_dir>
"""

from __future__ import annotations

import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

SIZE = 1024
RNG_SEED = 1977


# --------------------------------------------------------------------------
# Noise primitives (all periodic on the SIZE x SIZE torus)
# --------------------------------------------------------------------------

def _freqs(size: int):
    f = np.fft.fftfreq(size) * size
    fx, fy = np.meshgrid(f, f)
    return fx, fy


def band_noise(rng, size=SIZE, lo=1.0, hi=64.0, aniso=(1.0, 1.0)):
    """Band-limited tileable noise in [-1, 1]. aniso stretches the spectrum."""
    fx, fy = _freqs(size)
    r = np.sqrt((fx * aniso[0]) ** 2 + (fy * aniso[1]) ** 2)
    mask = ((r >= lo) & (r <= hi)).astype(np.float64)
    # 1/f falloff gives natural-looking variation inside the band
    mask = mask / np.maximum(r, 1.0)
    spec = (rng.standard_normal((size, size)) + 1j * rng.standard_normal((size, size))) * mask
    out = np.real(np.fft.ifft2(spec))
    out -= out.mean()
    out /= np.abs(out).max() + 1e-9
    return out


def fbm(rng, octaves=5, base=2.0, size=SIZE, aniso=(1.0, 1.0)):
    acc = np.zeros((size, size))
    amp = 1.0
    lo = base
    for _ in range(octaves):
        acc += amp * band_noise(rng, size, lo, lo * 2.0, aniso)
        amp *= 0.55
        lo *= 2.0
    acc /= np.abs(acc).max() + 1e-9
    return acc


def height_to_normal(h, strength=2.0):
    """OpenGL-style tangent-space normal map from a tileable height field."""
    dx = (np.roll(h, -1, axis=1) - np.roll(h, 1, axis=1)) * 0.5
    dy = (np.roll(h, -1, axis=0) - np.roll(h, 1, axis=0)) * 0.5
    nx = -dx * strength
    ny = dy * strength  # image rows grow downward; flip for +Y up
    nz = np.ones_like(h)
    ln = np.sqrt(nx * nx + ny * ny + nz * nz)
    n = np.stack([nx / ln, ny / ln, nz / ln], axis=-1)
    return ((n * 0.5 + 0.5) * 255).clip(0, 255).astype(np.uint8)


def save_gray(path, a):
    Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8), "L").save(path, optimize=True)


def save_rgb(path, a):
    if a.dtype != np.uint8:
        a = (np.clip(a, 0, 1) * 255).astype(np.uint8)
    Image.fromarray(a, "RGB").save(path, optimize=True)


def gray_rgb(v, tint=(1.0, 1.0, 1.0)):
    return np.stack([v * tint[0], v * tint[1], v * tint[2]], axis=-1)


def scratches(rng, count, length=(20, 120), size=SIZE):
    """Thin random scratches (tileable by wrapping coordinates)."""
    img = Image.new("L", (size * 3, size * 3), 0)
    d = ImageDraw.Draw(img)
    for _ in range(count):
        x, y = rng.uniform(0, size, 2)
        ang = rng.uniform(0, np.pi)
        ln = rng.uniform(*length)
        dx, dy = np.cos(ang) * ln, np.sin(ang) * ln
        w = int(rng.integers(1, 3))
        val = int(rng.integers(60, 200))
        for ox in (0, size, 2 * size):
            for oy in (0, size, 2 * size):
                d.line([(x + ox, y + oy), (x + ox + dx, y + oy + dy)], fill=val, width=w)
    big = np.asarray(img, dtype=np.float64) / 255.0
    # fold the 3x3 canvas back onto one tile so wrapping is exact
    out = np.zeros((size, size))
    for i in range(3):
        for j in range(3):
            out = np.maximum(out, big[i * size:(i + 1) * size, j * size:(j + 1) * size])
    return out


# --------------------------------------------------------------------------
# Material generators
# --------------------------------------------------------------------------

def tech_fabric(rng):
    """Reinforced ripstop technical fabric (primary tint zone)."""
    y, x = np.mgrid[0:SIZE, 0:SIZE] / SIZE
    weave_f = 256  # threads per tile
    warp = np.sin(2 * np.pi * x * weave_f)
    weft = np.sin(2 * np.pi * y * weave_f)
    checker = np.sign(np.sin(np.pi * x * weave_f) * np.sin(np.pi * y * weave_f))
    weave = 0.5 * (warp * (checker > 0) + weft * (checker <= 0))
    # ripstop reinforcement grid every 1/16 tile
    rip_f = 40
    gx = np.abs(((x * rip_f) % 1.0) - 0.5)
    gy = np.abs(((y * rip_f) % 1.0) - 0.5)
    rip = np.clip(1.0 - np.minimum(gx, gy) * 14.0, 0, 1)
    lowf = fbm(rng, octaves=4, base=2)
    wrinkles = band_noise(rng, lo=3, hi=10, aniso=(1.0, 2.2))
    height = 0.25 * weave + 0.30 * rip + 0.45 * wrinkles + 0.05 * lowf
    normal = height_to_normal(height, strength=3.0)
    albedo_v = 0.86 + 0.025 * lowf - 0.008 * np.clip(rip, 0, 1) + 0.015 * weave
    grime = np.clip(fbm(rng, octaves=5, base=3) * 0.5 + 0.5, 0, 1) ** 3
    albedo_v -= 0.05 * grime
    albedo = gray_rgb(albedo_v, (1.0, 0.99, 0.965))
    rough = 0.80 + 0.06 * lowf - 0.05 * rip + 0.05 * grime
    metal = np.zeros_like(rough)
    return albedo, normal, rough, metal


def ceramic_panel(rng, finish):
    """Ceramic/composite protective panel (secondary tint zone)."""
    base_r = {"matte": 0.62, "satin": 0.42, "gloss": 0.22}[finish]
    low = fbm(rng, octaves=4, base=2)
    speck = band_noise(rng, lo=180, hi=400)
    scr = scratches(rng, 140)
    height = 0.04 * low + 0.06 * speck - 0.35 * scr
    normal = height_to_normal(height, strength=2.0)
    albedo_v = 0.88 + 0.02 * low + 0.01 * speck - 0.08 * scr
    smudge = np.clip(fbm(rng, octaves=5, base=4) * 0.5 + 0.5, 0, 1) ** 2.5
    albedo_v -= 0.035 * smudge
    albedo = gray_rgb(albedo_v, (1.0, 0.995, 0.985))
    rough = base_r + 0.06 * low + 0.12 * smudge + 0.25 * scr
    metal = np.zeros_like(rough)
    return albedo, normal, rough, metal


def accent_paint(rng):
    """Industrial safety paint with edge chips (accent tint zone)."""
    low = fbm(rng, octaves=4, base=2)
    chip_field = fbm(rng, octaves=6, base=8)
    chips = np.clip((chip_field - 0.62) * 12.0, 0, 1)
    height = 0.05 * low - 0.6 * chips
    normal = height_to_normal(height, strength=2.5)
    albedo_v = 0.90 + 0.02 * low - 0.42 * chips
    albedo = gray_rgb(albedo_v)
    rough = 0.48 + 0.05 * low + 0.12 * chips
    metal = 0.55 * chips
    return albedo, normal, rough, metal


def brushed_titanium(rng):
    streak = band_noise(rng, lo=8, hi=420, aniso=(0.04, 1.0))
    fine = band_noise(rng, lo=200, hi=500, aniso=(0.02, 1.0))
    low = fbm(rng, octaves=3, base=2)
    scr = scratches(rng, 60, (10, 60))
    height = 0.25 * streak + 0.2 * fine - 0.3 * scr
    normal = height_to_normal(height, strength=1.2)
    v = 0.62 + 0.04 * streak + 0.02 * low
    albedo = gray_rgb(v, (0.985, 0.99, 1.0))
    rough = 0.30 + 0.05 * streak + 0.06 * low + 0.15 * scr
    metal = np.ones_like(rough)
    return albedo, normal, rough, metal


def industrial_aluminum(rng):
    blast = band_noise(rng, lo=120, hi=500)
    low = fbm(rng, octaves=4, base=2)
    scr = scratches(rng, 90, (10, 80))
    height = 0.1 * blast - 0.35 * scr
    normal = height_to_normal(height, strength=1.5)
    v = 0.74 + 0.03 * low + 0.02 * blast
    albedo = gray_rgb(v)
    rough = 0.50 + 0.06 * low + 0.04 * blast - 0.15 * scr
    metal = np.ones_like(rough)
    return albedo, normal, rough, metal


def carbon_composite(rng):
    """2x2 twill carbon / graphite composite under a satin clear coat."""
    y, x = np.mgrid[0:SIZE, 0:SIZE] / SIZE
    f = 48
    u, v = x * f, y * f
    cell = (np.floor(u) + np.floor(v)) % 4
    twill = np.where(cell < 2, np.sin(np.pi * (u % 1.0)) ** 0.5, np.sin(np.pi * (v % 1.0)) ** 0.5)
    tow_dir = np.where(cell < 2, 1.0, 0.0)
    low = fbm(rng, octaves=3, base=2)
    scr = scratches(rng, 50, (10, 60))
    height = 0.15 * twill - 0.2 * scr
    normal = height_to_normal(height, strength=1.2)
    val = 0.055 + 0.03 * twill + 0.012 * tow_dir + 0.008 * low + 0.06 * scr
    albedo = gray_rgb(val, (1.0, 1.0, 1.04))
    rough = 0.30 + 0.06 * tow_dir + 0.04 * low + 0.2 * scr
    metal = np.zeros_like(rough)
    return albedo, normal, rough, metal


def textured_rubber(rng):
    pebble = band_noise(rng, lo=90, hi=220)
    pebble = np.clip(pebble * 2.0, -1, 1)
    low = fbm(rng, octaves=4, base=2)
    dust = np.clip(fbm(rng, octaves=5, base=4) * 0.5 + 0.5, 0, 1) ** 2
    height = 0.5 * pebble + 0.05 * low
    normal = height_to_normal(height, strength=2.2)
    v = 0.075 + 0.012 * pebble + 0.01 * low + 0.06 * dust
    albedo = gray_rgb(v, (1.0, 1.0, 1.02))
    rough = 0.86 + 0.05 * pebble + 0.05 * dust
    metal = np.zeros_like(rough)
    return albedo, normal, rough, metal


MATERIALS = {
    "Fabric": tech_fabric,
    "Accent": accent_paint,
    "Titanium": brushed_titanium,
    "Aluminum": industrial_aluminum,
    "Composite": carbon_composite,
    "Rubber": textured_rubber,
}
PANEL_FINISHES = ("matte", "satin", "gloss")


# --------------------------------------------------------------------------
# Decals: expedition emblems and identification markings (RGBA)
# --------------------------------------------------------------------------

FONT_DIR = "/usr/share/fonts/opentype/inter"


def _font(name, size):
    try:
        return ImageFont.truetype(os.path.join(FONT_DIR, name), size)
    except OSError:
        return ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", size)


def emblem_core(path, size=512):
    """TINYVERSE Expedition core emblem: orbit ring around a small planet."""
    s = size * 4
    img = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    c = s / 2
    ink = (238, 238, 232, 255)
    amber = (245, 150, 40, 255)
    # outer hexagonal badge outline
    r = s * 0.46
    hexagon = [(c + r * np.cos(k * np.pi / 3), c + r * np.sin(k * np.pi / 3)) for k in range(6)]
    d.polygon(hexagon, outline=ink, width=int(s * 0.022))
    # planet
    pr = s * 0.13
    cy = c - s * 0.08
    d.ellipse([c - pr, cy - pr, c + pr, cy + pr], fill=ink)
    # orbit ring (thick ellipse arc broken in front of the planet)
    bb = [c - s * 0.27, cy - s * 0.09, c + s * 0.27, cy + s * 0.09]
    d.arc(bb, 200, 340, fill=ink, width=int(s * 0.025))
    d.arc(bb, -10, 175, fill=amber, width=int(s * 0.03))
    # small moon
    mr = s * 0.035
    d.ellipse([c + s * 0.22 - mr, cy - s * 0.15 - mr, c + s * 0.22 + mr, cy - s * 0.15 + mr], fill=amber)
    f = _font("Inter-Bold.otf", int(s * 0.072))
    text = "TINYVERSE"
    w = d.textlength(text, font=f)
    d.text((c - w / 2, c + s * 0.11), text, font=f, fill=ink)
    f2 = _font("Inter-SemiBold.otf", int(s * 0.036))
    t2 = "EXPEDITION CORPS"
    w2 = d.textlength(t2, font=f2)
    d.text((c - w2 / 2, c + s * 0.215), t2, font=f2, fill=amber)
    img.resize((size, size), Image.LANCZOS).save(path, optimize=True)


def emblem_signal(path, size=512):
    """Lost Signal emblem variant: concentric broadcast arcs."""
    s = size * 4
    img = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    c = s / 2
    ink = (236, 240, 240, 255)
    cyan = (90, 210, 230, 255)
    d.ellipse([c - s * 0.46, c - s * 0.46, c + s * 0.46, c + s * 0.46], outline=ink, width=int(s * 0.02))
    d.ellipse([c - s * 0.05, c - s * 0.05, c + s * 0.05, c + s * 0.05], fill=cyan)
    for i, rr in enumerate((0.13, 0.21, 0.29)):
        col = cyan if i == 0 else ink
        d.arc([c - s * rr, c - s * rr, c + s * rr, c + s * rr], 210, 330, fill=col, width=int(s * 0.025))
        d.arc([c - s * rr, c - s * rr, c + s * rr, c + s * rr], 30, 150, fill=col, width=int(s * 0.025))
    f = _font("Inter-Bold.otf", int(s * 0.06))
    t = "SIGNAL 7"
    w = d.textlength(t, font=f)
    d.text((c - w / 2, c + s * 0.32), t, font=f, fill=ink)
    img.resize((size, size), Image.LANCZOS).save(path, optimize=True)


def emblem_survey(path, size=512):
    """Survey Division emblem: compass rose within a square frame."""
    s = size * 4
    img = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    c = s / 2
    ink = (236, 236, 230, 255)
    amber = (240, 170, 60, 255)
    m = s * 0.08
    d.rounded_rectangle([m, m, s - m, s - m], radius=s * 0.08, outline=ink, width=int(s * 0.02))
    L, W = s * 0.30, s * 0.06
    d.polygon([(c, c - L), (c + W, c), (c, c + L), (c - W, c)], fill=ink)
    d.polygon([(c - L, c), (c, c - W), (c + L, c), (c, c + W)], fill=ink)
    d.polygon([(c, c - L), (c + W, c), (c - W, c)], fill=amber)
    f = _font("Inter-Bold.otf", int(s * 0.06))
    t = "SURVEY"
    w = d.textlength(t, font=f)
    d.text((c - w / 2, s - m - s * 0.11), t, font=f, fill=ink)
    img.resize((size, size), Image.LANCZOS).save(path, optimize=True)


def markings_sheet(path, size=512):
    """Identification markings used on the backpack and helmet: serials and warnings."""
    img = Image.new("RGBA", (size * 2, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    ink = (30, 32, 34, 255)
    f = _font("Inter-Bold.otf", 64)
    f2 = _font("Inter-Medium.otf", 34)
    d.text((24, 20), "PNR-01", font=f, fill=ink)
    d.text((24, 100), "LIFE SUPPORT  //  O₂ 14.2 MPa", font=f2, fill=ink)
    d.text((24, 150), "TV-EXP  REV C", font=f2, fill=ink)
    # hazard chevrons strip
    for k in range(14):
        x0 = 24 + k * 70
        d.polygon([(x0, 230), (x0 + 35, 230), (x0 + 70, 290), (x0 + 35, 290)], fill=ink)
    d.rectangle([24, 320, size * 2 - 24, 326], fill=ink)
    d.text((24, 340), "DO NOT DETACH UNDER PRESSURE", font=f2, fill=ink)
    img.save(path, optimize=True)


def build_all(out_dir):
    os.makedirs(out_dir, exist_ok=True)
    manifest = {}
    for name, fn in MATERIALS.items():
        rng = np.random.default_rng(RNG_SEED + sum(map(ord, name)))
        a, n, r, m = fn(rng)
        _write_set(out_dir, name, a, n, r, m)
        manifest[name] = name
    for fin in PANEL_FINISHES:
        rng = np.random.default_rng(RNG_SEED + 31)
        a, n, r, m = ceramic_panel(rng, fin)
        nm = f"Panel_{fin}"
        _write_set(out_dir, nm, a, n, r, m)
        manifest[nm] = nm
    emblem_core(os.path.join(out_dir, "Emblem_Core.png"))
    emblem_signal(os.path.join(out_dir, "Emblem_Signal.png"))
    emblem_survey(os.path.join(out_dir, "Emblem_Survey.png"))
    markings_sheet(os.path.join(out_dir, "Markings_Pioneer.png"))
    return manifest


def _write_set(out_dir, name, a, n, r, m):
    save_rgb(os.path.join(out_dir, f"{name}_Color.png"), a)
    save_rgb(os.path.join(out_dir, f"{name}_Normal.png"), n)
    save_gray(os.path.join(out_dir, f"{name}_Roughness.png"), r)
    save_gray(os.path.join(out_dir, f"{name}_Metalness.png"), m)


if __name__ == "__main__":
    build_all(sys.argv[1] if len(sys.argv) > 1 else "textures")
