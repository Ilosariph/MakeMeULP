// ULP_KLP_Lame.scad - Cherry MX ULP cut for the KLP Lame keycaps
//
// Source of the keycap geometry: KLP Lame Keycaps by Nikita Shirokov
// (braindefender), https://github.com/braindefender/KLP-Lame-Keycaps,
// CC BY-SA 4.0. Solid exterior-only base meshes live in libraries/KLP/ (see
// libraries/KLP/README.md), derived from the "Choc Stem + Choc Size" STLs by
// tools/build_klp_assets.py: skirt rim moved to z = 0, stem and cavity
// removed, flat bottom added. The ULP socket is subtracted like in the other
// profiles; the spring-fin back grows on +Y (the high edge of the Tilted caps,
// the Thumb cut is on -Y).
//
// To add another KLP variant: drop its blank STL into libraries/KLP/ and add
// the file name to the `variant` list and klp_file() below.

use <../libraries/ULP.scad>
use <../libraries/ULP_Sprue.scad>

/* [Keycap] */
// KLP Lame variant
variant = "Normal"; // [Normal, Normal_Homing, Normal_Tilted, Thumb, Thumb_Homing, Saddle, Saddle_Homing, Saddle_Tilted]
// spacing preset: Native keeps KLP's 17.5 x 16.5 mm footprint; Choc scales
// X/Y to 17.4 x 16.4 mm, MX to 18.06 x 18.06 mm (socket stays fixed)
spacing = "Native"; // [Native, Choc, MX]
// fill the cutter's thin perimeter frame above the fin tops (z 1.41..1.90, as in
// the SC profile); without it a 0.1..0.3 mm membrane is left under a perimeter void
edge_relief = true;

/* [Sprue batch] */
// connect a grid of caps with breakaway rods (single STL for MJF/SLS)
sprue_enable = false;
// grid columns
columns = 4; // [1:10]
// grid rows
rows = 2; // [1:10]
// centre-to-centre spacing in X (mm)
pitch_x = 20.0; // [10.0:0.5:60.0]
// centre-to-centre spacing in Y (mm)
pitch_y = 20.0; // [10.0:0.5:60.0]

/* [Print process] */
// process preset adds a starting retention-fin clearance offset (mm)
print_preset = "MJF_PA12"; // [MJF_PA12, SLA_Tough, FDM]

/* [Spring fin] */
// back of spring fin thickness (mm)
ulp_spring_back_growth = 0.2; // [0.00:0.01:1.00]

/* [Retention fins] */
// retention fin clearance (mm)
ulp_fin_clearance = 0.0; // [0.00:0.01:1.00]

/* [Height] */
// height offset (mm), scales the cap smoothly in Z; negative lowers, positive raises
ulpHeightLift = 0.0; // [-1.50:0.01:2.00]

/* [Hidden] */
ulp_fit = 0.0;
ulp_z_clearance = 0.0;
ulp_fin_thickness = 0.0;
ulp_fin_length = 0.0;
ulp_fin_height = 0.0;
ulp_post_clearance = 0.0;
ulp_spring_enable = true;
ulp_spring_back_side = 1;
ulp_spring_show = false;
ulp_spring_back_overlap = 0.08;
ulp_spring_back_root_embed = 0.05;
ulp_mode = "final";

KLP_FOOTPRINT_X = 17.49;
KLP_FOOTPRINT_Y = 16.49;

ulp_effective_fin_clearance = ulp_fin_clearance
    + ulp_print_fin_clearance_offset(print_preset);

function klp_file(v) = str("../libraries/KLP/KLP_", v, ".stl");

// blank heights (rim at z = 0)
function klp_height(v) =
    (v == "Normal_Tilted" || v == "Saddle_Tilted") ? 7.841 :
    (v == "Saddle" || v == "Saddle_Homing") ? 4.284 :
    4.37;

module klp_cap() {
    h = klp_height(variant);
    sz = max(0.1, h + ulpHeightLift) / h;
    sx = spacing == "Native" ? 1 : ulp_spacing_x(spacing) / KLP_FOOTPRINT_X;
    sy = spacing == "Native" ? 1 : ulp_spacing_y(spacing) / KLP_FOOTPRINT_Y;
    scale([sx, sy, sz]) import(klp_file(variant), convexity = 10);
}

// Same outer edge/corner cutter relief as the SC profile.
module klp_edge_relief() {
    translate([0, 0, (1.41 + 1.90) / 2])
        difference() {
            cube([2 * 7.60, 2 * 7.60, 1.90 - 1.41], center = true);
            cube([2 * 6.90, 2 * 6.40, 1.90 - 1.41], center = true);
        }
}

module klp_cutter() {
  difference() {
    ulp_cutout(
        fit = ulp_fit,
        z_clearance = ulp_z_clearance,
        fin_clearance = ulp_effective_fin_clearance,
        fin_thickness = ulp_fin_thickness,
        fin_length = ulp_fin_length,
        fin_height = ulp_fin_height,
        post_clearance = ulp_post_clearance,
        spring_enable = false
    );
    if (edge_relief) klp_edge_relief();
  }
}

module klp_growth() {
    ulp_growth(
        fit = ulp_fit,
        z_clearance = ulp_z_clearance,
        spring_enable = ulp_spring_enable,
        spring_back_growth = ulp_spring_back_growth,
        spring_back_side = ulp_spring_back_side,
        spring_back_overlap = ulp_spring_back_overlap,
        spring_back_root_embed = ulp_spring_back_root_embed
    );
}

if (ulp_mode == "base") {
    ulp_sprue_repeat(
        enable = sprue_enable, columns = columns, rows = rows,
        pitch_x = pitch_x, pitch_y = pitch_y
    ) klp_cap();
} else if (ulp_mode == "raw") {
    ulp_sprue_repeat(
        enable = sprue_enable, columns = columns, rows = rows,
        pitch_x = pitch_x, pitch_y = pitch_y
    ) klp_cutter();
} else if (ulp_mode == "growth") {
    ulp_sprue_repeat(
        enable = sprue_enable, columns = columns, rows = rows,
        pitch_x = pitch_x, pitch_y = pitch_y
    ) klp_growth();
} else if (ulp_mode == "cutter") {
    ulp_sprue_repeat(
        enable = sprue_enable, columns = columns, rows = rows,
        pitch_x = pitch_x, pitch_y = pitch_y
    ) difference() {
        klp_cutter();
        klp_growth();
    }
} else if (ulp_mode == "sprue") {
    if (sprue_enable)
        ulp_sprue_layout(
            columns = columns, rows = rows,
            pitch_x = pitch_x, pitch_y = pitch_y
        );
} else {
    ulp_sprue_grid(
        enable = sprue_enable, columns = columns, rows = rows,
        pitch_x = pitch_x, pitch_y = pitch_y
    ) difference() {
        klp_cap();
        difference() {
            klp_cutter();
            klp_growth();
        }
    }
}
