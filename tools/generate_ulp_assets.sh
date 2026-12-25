#!/usr/bin/env bash
# Regenerate the clean ULP insert/cutout/keepout meshes from a known-good ULP cap.
#
# ULP_Insert.stl  : trimmed functional socket material (lower clips/fins,
#                   centre post/fin and clearance/merge rim) plus a continuous
#                   smaller top connection plate with chamfered outer edges:
#                   bottom 14x14 mm at z=1.35 -> top 11.2x11.2 mm at z=1.80.
#                   This is the single-sheet socket connection (volume ~122.6 mm^3).
# ULP_Cutout.stl  : 15 x 15 box from z=-2.0..1.36 minus ULP_Insert.stl. The part
#                   below z=0 is the socket keepout block into the empty switch
#                   space (no material may remain below the cap base there).
#                   The box stops just below the top of the trimmed lower socket
#                   (z=1.365; 1.36 avoids coplanar faces that OpenSCAD's CGAL
#                   rejects as not closed): above
#                   it the solid cap stays solid, like the reference cap's
#                   ceiling. (A box up to z=1.8 cut a closed ~0.45 mm void ring
#                   above the tapered plate edge, floored by a 0.02..0.45 mm
#                   sheet, into every solid cap.)
# ULP_Keepout.stl : standalone 15 x 15 x 2 keepout block for z=-2.0..0.
#
# Usage:
#   ./tools/generate_ulp_assets.sh /path/to/known-good-ulp-cap.stl
#
# Requires OpenSCAD plus Python trimesh + manifold3d:
#   nix-shell -p openscad python3Packages.trimesh python3Packages.scipy \
#     python3Packages.networkx python3Packages.manifold3d --run \
#     './tools/generate_ulp_assets.sh /path/to/Cherry_CS_r3.stl'

set -euo pipefail

if [ $# -lt 1 ]; then
    echo "usage: $0 /path/to/known-good-ulp-cap.stl" >&2
    exit 1
fi

REF="$1"
if [ ! -f "$REF" ]; then
    echo "reference cap not found: $REF" >&2
    exit 1
fi

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

# 1. Functional lower socket material up to z=1.365 (no old 15x15 top plate).
cat > "$TMP/lower.scad" <<SCAD
intersection() {
    translate([0, 0, 1.365/2]) cube([15, 15, 1.365], center = true);
    import("$REF");
}
SCAD
openscad -o "$TMP/lower.stl" --export-format binstl "$TMP/lower.scad"

# 2-4. Add the chamfered connection plate and build cutter/keepout using
# Manifold booleans so the result is watertight.
python3 - "$TMP" <<'PY'
import sys
from pathlib import Path
import numpy as np
import trimesh

tmp = Path(sys.argv[1])
lower = trimesh.load(tmp / "lower.stl", process=True)
if not isinstance(lower, trimesh.Trimesh) or not lower.is_watertight:
    raise SystemExit("lower socket trim is not watertight")

# Continuous smaller top bridge plate, chamfered inward on all outer edges:
# 14x14 at z=1.35 to 11.2x11.2 at z=1.80.
pts = []
for z, half in ((1.35, 7.0), (1.80, 5.6)):
    for sx in (-1.0, 1.0):
        for sy in (-1.0, 1.0):
            pts.append([sx * half, sy * half, z])
plate = trimesh.convex.convex_hull(np.asarray(pts, dtype=float))

insert = trimesh.boolean.union([lower, plate], engine="manifold")
if not insert.is_watertight:
    raise SystemExit("ULP insert is not watertight")
if len(insert.split(only_watertight=False)) != 1:
    raise SystemExit("ULP insert is not a single connected component")
insert.export(tmp / "ULP_Insert.stl")

# 15x15 box spanning z=-2.0..1.36 (just below the z=1.365 top of the trimmed
# lower socket; exactly 1.365 gives coplanar faces / edge contacts that
# OpenSCAD 2021 CGAL rejects), minus insert = cutter + keepout volume. Nothing
# above it is cut: going up to z=1.8 would leave a closed void ring above the
# tapered plate's thin edge.
box = trimesh.creation.box(extents=[15.0, 15.0, 3.36])
box.apply_translation([0.0, 0.0, -0.32])
cutout = trimesh.boolean.difference([box, insert], engine="manifold")
if not cutout.is_watertight:
    raise SystemExit("ULP cutout is not watertight")
cutout.export(tmp / "ULP_Cutout.stl")

keepout = trimesh.creation.box(extents=[15.0, 15.0, 2.0])
keepout.apply_translation([0.0, 0.0, -1.0])
keepout.export(tmp / "ULP_Keepout.stl")

print(
    f"insert: {insert.volume:.2f} mm^3, cutout: {cutout.volume:.2f} mm^3, "
    f"cutout components: {len(cutout.split(only_watertight=False))}"
)
PY

cp "$TMP/ULP_Insert.stl" "$ROOT/libraries/ULP_Insert.stl"
cp "$TMP/ULP_Cutout.stl" "$ROOT/libraries/ULP_Cutout.stl"
cp "$TMP/ULP_Keepout.stl" "$ROOT/libraries/ULP_Keepout.stl"

echo "wrote:"
echo "  $ROOT/libraries/ULP_Insert.stl"
echo "  $ROOT/libraries/ULP_Cutout.stl"
echo "  $ROOT/libraries/ULP_Keepout.stl"
