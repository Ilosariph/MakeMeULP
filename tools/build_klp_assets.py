#!/usr/bin/env python3
"""Build solid exterior-only KLP Lamé base meshes for the ULP profile.

KLP Lamé Keycaps by Nikita Shirokov (braindefender), CC BY-SA 4.0:
    https://github.com/braindefender/KLP-Lame-Keycaps

The original "Choc Stem + Choc Size" STLs are hollow 17.5 x 16.5 mm shells
with a Choc stem; the skirt rim sits at z=1.3 (z=0.8 for the tilted caps).
This script moves the rim to z=0, keeps the complete exterior surface, drops
the cavity and stem, and closes the footprint with a flat bottom, giving the
same kind of blank as libraries/SC/ for the subtractive ULP cut.

KLP's Saddle Tilted mesh is not closed (sliver at the front cut, also in the
STEP), so it is rebuilt as Normal Tilted minus everything above the Saddle
Tilted top surface (0.05 mm ray-cast grid). Thumb Homing is not in KLP: the
three Normal Homing bumps are added onto the Thumb top.

Usage:
    git clone --depth 1 https://github.com/braindefender/KLP-Lame-Keycaps /tmp/klp
    python3 tools/build_klp_assets.py /tmp/klp --out libraries/KLP

Requires: trimesh, numpy, scipy, rtree, manifold3d.
"""

from __future__ import annotations

import argparse
from pathlib import Path

import numpy as np
import trimesh
from scipy.ndimage import median_filter

from solidize_keycap import solidize_outer

SUBDIR = "STL/Choc Stem + Choc Size"

# output name -> KLP variant (or a special builder)
MODELS = [
    ("KLP_Normal.stl", "Normal"),
    ("KLP_Normal_Homing.stl", "Normal_Homing"),
    ("KLP_Normal_Tilted.stl", "Normal_Tilted"),
    ("KLP_Thumb.stl", "Thumb"),
    ("KLP_Thumb_Homing.stl", "Thumb_Homing"),
    ("KLP_Saddle.stl", "Saddle"),
    ("KLP_Saddle_Homing.stl", "Saddle_Homing"),
    ("KLP_Saddle_Tilted.stl", "Saddle_Tilted"),
]


def klp(src: Path, v: str) -> trimesh.Trimesh:
    return trimesh.load(src / SUBDIR / f"Choc_Stem_Choc_Size_{v}.stl", process=True)


def rim_z(m: trimesh.Trimesh) -> float:
    v = m.vertices
    outer = v[(np.abs(v[:, 0]) > 5) | (np.abs(v[:, 1]) > 5)]
    return float(outer[:, 2].min())


def top_heights(m, xs, ys):
    X, Y = np.meshgrid(xs, ys, indexing="ij")
    o = np.c_[X.ravel(), Y.ravel(), np.full(X.size, 50.0)]
    loc, idx, _ = m.ray.intersects_location(o, np.tile([0, 0, -1.0], (len(o), 1)))
    h = np.full(len(o), np.nan)
    np.fmax.at(h, idx, loc[:, 2])
    return h.reshape(X.shape)


def heightfield_solid(xs, ys, Z, ztop):
    """Closed mesh: bottom surface Z over the grid, flat top at ztop."""
    nx, ny = len(xs), len(ys)
    X, Y = np.meshgrid(xs, ys, indexing="ij")
    bot = np.c_[X.ravel(), Y.ravel(), Z.ravel()]
    top = bot.copy()
    top[:, 2] = ztop
    v = np.vstack([bot, top])
    n = nx * ny
    i = lambda a, b: a * ny + b  # noqa: E731
    f = []
    for a in range(nx - 1):
        for b in range(ny - 1):
            q = [i(a, b), i(a + 1, b), i(a + 1, b + 1), i(a, b + 1)]
            f += [[q[0], q[2], q[1]], [q[0], q[3], q[2]]]
            f += [[q[0] + n, q[1] + n, q[2] + n], [q[0] + n, q[2] + n, q[3] + n]]
    ring = [i(a, 0) for a in range(nx)] + [i(nx - 1, b) for b in range(1, ny)] + \
           [i(a, ny - 1) for a in range(nx - 2, -1, -1)] + [i(0, b) for b in range(ny - 2, 0, -1)]
    for j in range(len(ring)):
        a, b = ring[j], ring[(j + 1) % len(ring)]
        f += [[a, b, b + n], [a, b + n, a + n]]
    m = trimesh.Trimesh(v, f)
    m.fix_normals()
    return m


def saddle_tilted(src: Path, res: float = 0.05) -> trimesh.Trimesh:
    good, bad = klp(src, "Normal_Tilted"), klp(src, "Saddle_Tilted")
    xs = np.arange(-9, 9 + res / 2, res)
    ys = np.arange(-8.5, 8.5 + res / 2, res)
    hb, hg = top_heights(bad, xs, ys), top_heights(good, xs, ys)
    hb = median_filter(np.nan_to_num(hb, nan=-10), size=5)  # rays leaking through the crack
    cut = np.isfinite(hb) & np.isfinite(hg) & (hb < hg - 0.01)
    Z = np.where(cut, hb, 20.0)
    return trimesh.boolean.difference([good, heightfield_solid(xs, ys, Z, 30.0)], engine="manifold")


def thumb_homing(src: Path) -> trimesh.Trimesh:
    dots = [trimesh.creation.cylinder(radius=0.7, height=2, sections=64).apply_translation([x, 0, 5.6])
            for x in (-1.48, 0, 1.48)]
    bumps = trimesh.boolean.intersection(
        [klp(src, "Normal_Homing"), trimesh.boolean.union(dots, engine="manifold")], engine="manifold")
    return trimesh.boolean.union([klp(src, "Thumb"), bumps], engine="manifold")


SPECIAL = {"Saddle_Tilted": saddle_tilted, "Thumb_Homing": thumb_homing}


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("source", type=Path, help="KLP-Lame-Keycaps checkout")
    ap.add_argument("--out", type=Path, default=Path("libraries/KLP"))
    args = ap.parse_args()
    args.out.mkdir(parents=True, exist_ok=True)
    for out_name, v in MODELS:
        m = SPECIAL[v](args.source) if v in SPECIAL else klp(args.source, v)
        if not m.is_watertight:
            raise SystemExit(f"{v}: source mesh is not watertight")
        z0 = rim_z(m)
        m.apply_translation([0, 0, -z0])
        solid = solidize_outer(m, v)
        c = (solid.bounds[0] + solid.bounds[1]) / 2
        solid.apply_translation([-c[0], -c[1], 0])
        solid.export(args.out / out_name)
        print(f"{out_name:24s} rim z={z0:.2f} faces={len(solid.faces):6d} vol={solid.volume:7.1f} "
              f"bounds={np.round(solid.bounds, 3).tolist()}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
