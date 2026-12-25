# Solidized KLP Lamé base meshes

Solid, flat-bottomed exterior-only blanks derived from **KLP Lamé Keycaps**:

- Source: <https://github.com/braindefender/KLP-Lame-Keycaps> (`STL/Choc Stem + Choc Size/`)
- License: **CC BY-SA 4.0** (see `LICENSE.md` in this directory)
- Original author: Nikita Shirokov (braindefender)

Changes (by `tools/build_klp_assets.py`): skirt rim moved from `z = 1.3`
(`z = 0.8` for the tilted caps) to `z = 0`, Choc stem and hollow cavity
removed, footprint closed with a flat bottom. Saddle Tilted is rebuilt as
Normal Tilted minus everything above the Saddle Tilted top (the KLP mesh has a
crack at the front cut). Thumb Homing is not part of KLP: Normal Homing's three
bumps on the Thumb top. The exterior surface is otherwise unchanged. These
derived meshes are shared under the same CC BY-SA 4.0 license.

| Asset | Original source | Height |
|---|---|---|
| `KLP_Normal.stl` | `Choc_Stem_Choc_Size_Normal.stl` | 4.37 mm |
| `KLP_Normal_Homing.stl` | `Choc_Stem_Choc_Size_Normal_Homing.stl` | 4.37 mm |
| `KLP_Normal_Tilted.stl` | `Choc_Stem_Choc_Size_Normal_Tilted.stl` | 7.84 mm |
| `KLP_Thumb.stl` | `Choc_Stem_Choc_Size_Thumb.stl` | 4.37 mm |
| `KLP_Thumb_Homing.stl` | Thumb + Normal Homing bumps | 4.37 mm |
| `KLP_Saddle.stl` | `Choc_Stem_Choc_Size_Saddle.stl` | 4.28 mm |
| `KLP_Saddle_Homing.stl` | `Choc_Stem_Choc_Size_Saddle_Homing.stl` | 4.28 mm |
| `KLP_Saddle_Tilted.stl` | Normal Tilted cut to `Choc_Stem_Choc_Size_Saddle_Tilted.stl` | 7.84 mm |

Footprint 17.49 x 16.49 mm. Tilted: high edge on `+Y` (spring-fin side).
Thumb: cut on `-Y`.

Rebuild:

```bash
git clone --depth 1 https://github.com/braindefender/KLP-Lame-Keycaps /tmp/klp
python3 tools/build_klp_assets.py /tmp/klp --out libraries/KLP
```

To add another variant, put its blank (`KLP_<name>.stl`, rim at `z = 0`) here
and add `<name>` to the `variant` list in `profiles/ULP_KLP_Lame.scad` (and to
`klp_height()` if its height differs).
