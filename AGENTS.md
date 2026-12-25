# Continuation notes (customcar MVP)

This file is for the next agent. The previous run hit a Beijing 23:59 2026-12-25 deadline and pushed an unfinished minimum version. **Do not merge. Do not publish/release. Do not buy assets.**

Respond to the user in **中文**. Code, data, and UI strings are already Chinese where the design requires it.

## Goal

Implement the minimum playable car assembly / test-drive game from `docs/design.md`.

- Engine: **Godot 4.8.stable** + GDScript + **Jolt** + Compatibility renderer + physics **120 Hz** + interpolation.
- 3D: Blender 5.2.6 LTS → GLB (export `+Y` forward, `export_yup=True`). Godot is −Z forward, +X right, +Y up.
- Desktop keyboard/mouse. Chinese UI. Real-car-derived data, **no logos / brands / model names**.
- Five slots, 3D orbit garage, three maps, third- and first-person drive. Parts must change physics via the design formulas.
- Range in the design: stock civilian to race car, but **only the design’s minimum version**.

Design PR (do not merge this one either unless the user asks): https://github.com/Aneuuu/customcar/pull/1  
Implementation branch: `cursor/car-mod-game-mvp-b0e8`  
Stack the implementation PR on design PR **#1**, base `cursor/car-mod-game-design-989b`.

## How to run

Godot is on PATH as `godot` (binary also at `/tmp/tools/Godot_v4.8-stable_linux.x86_64`). Blender at `/tmp/tools/blender-5.2.6-linux-x64` if models must be rebuilt.

```bash
cd /agent/repos/customcar
# first import if .godot is missing
godot --headless --path . --import
godot --path .                                      # play
godot --headless --fixed-fps 120 --path . res://tests/acceptance.tscn
godot --headless --fixed-fps 120 --path . res://tests/probe_a16.tscn   # A16 only
godot --path . res://tests/screenshot.tscn          # needs a display; xvfb-run works
```

`Makefile` targets: `import`, `accept`, `run`, `shots`, `models`, `data`.

Play: garage orbit LMB / wheel, `1`–`5` slots, install, `X` cutaway. Drive: WASD, space handbrake, `C` camera, `B` A/B build, `R` reset, `T` assists, Esc pause. Mixed map `1`–`3` zones.

## What is implemented

Playable skeleton is in the repo:

| Area | Location |
|---|---|
| Project | `project.godot` (Jolt, 120 Hz, interpolation, Chinese font, autoloads `PartDatabase`, `BuildState`, `Locale`) |
| Data | `data/**/*.json` from `tools/gen_data.py` |
| Spec / mass | `scripts/core/vehicle_spec.gd` (curb conservation, SI, driver on centerline) |
| Physics | `scripts/vehicle/{tire_model,drivetrain,vehicle_controller,car_assembly,driving_camera}.gd` — custom `RigidBody3D`, 4 suspension rays, Magic Formula, drivetrain. **Not** `VehicleBody3D`. |
| Garage | `scripts/garage/*`, `scripts/ui/garage_ui.gd`, `scenes/garage/` |
| Maps | `scripts/maps/*` — straight, corner (1508 m closed), mixed + bump strip |
| Drive loop | `scripts/drive/drive_world.gd`, HUD, map select, result panel |
| 26 GLBs | `assets/models/**` sources in `art_src/blender/` |
| UI icons | Inkscape-compatible SVG from `tools/gen_ui_svg.py` → `art_src/ui/` and `assets/ui/` |
| Font | `assets/fonts/NotoSansSC-Regular.otf` + OFL |
| Acceptance | `tests/acceptance.tscn` (A1–A20), `tests/probe_a16.tscn` |

### Physics / engine gotchas already fixed

- Body `PhysicsMaterial.friction = 0` so chassis squat does not fake drag.
- Torque about **world COM** `xform * spec.com_local` (not `state.center_of_mass`).
- Rest inertia box `Vector3(width*0.95, height*0.80, length*0.90)`.
- Speed limiter lives in `drivetrain.step`, uses **signed forward** `speed_ms`, fade in last **0.2 m/s**. Do not hard-cut in the controller; that held vmax below A11.
- `_vmax` early-stop requires two 1 s samples with Δv < 0.12 km/h above 218 km/h (a 0.4 km/h/s stop fired while still climbing).
- Godot 4.8: `Environment.TONE_MAPPER_FILMIC` (not `TONE_MAP_MODE_FILMIC`).
- GLB names ending `_wheel` become `VehicleWheel3D` on import. Steering visual is `vis_steer_ring`.
- `class_name` on some UI scripts broke cache (`Could not find type GarageUI`). UI is `load("res://scripts/ui/....gd").new()`.
- `@export var spec: VehicleSpec` is invalid (`RefCounted` not `Resource`); use `var spec`.
- `n_spd.call()` needs `var n_after: float = float(...)`.
- `[debug]` treats inferred/untyped/unsafe as non-errors so CI/headless does not die on warnings.
- Map scripts `extends "res://scripts/maps/map_base.gd"` (no `class_name MapBase`).
- Corner map: **one flat grass collider**, road mesh is **visual only**. Dual-height road+ground launched the car (A16 y=3.4).
- Autopilot: locked progress `closest_s` with a **forward window** (do not snap to the parallel 40 m segment), freeze `s` when |cte| > 7 m, braking-distance speed envelope. See `scripts/maps/autopilot.gd`.
- A16 helper starts a flying lap at s=25 m (`tests/acceptance.gd` `_lap_time` and `tests/probe_a16.gd`) so a valid lap fits in ~130 s of sim.

## What is verified

See PR #2 for the latest numbers. Earlier claims of "37 passed" and A16 `81.48 / 70.85` are **void**: the autopilot cross-track term had the wrong sign (it pushed the car away from the line), A18 did not check size or triangles, and A20 counted a skip as a pass.

- Steering convention: `steer > 0` is a **right** turn everywhere. `TrackGeometry.sample_at().right` actually points **left** of travel, so autopilot `cte > 0` means left of centre.
- `STEER-*` checks press the real input actions. A/D were swapped before this fix.
- A18 now checks hub mounts on 3 platforms, shell size within 2% and triangle budgets. Only hub mounts are checked, not strut/engine/aero mounts.
- A20 runs `scan_glb.py` with `-- --denylist FILE`; without it prints SKIP. No real brand list has been run.
- Subset: `godot --headless --fixed-fps 120 --path . res://tests/acceptance.tscn -- --only A16,A18,STEER`

## What remains

1. A16 with the corrected autopilot: stock 75.29 s, full 69.08 s (8.2% faster, passes). Suite was run on 796a7ce physics; later commits changed models, camera and materials only, and A18/A19/STEER were re-run after those.
2. First person is a camera ahead of the windscreen, **not** design `cam_driver` with dash, wheel and A-pillars. The shell is solid boxes; it needs a hollow cabin. M4 is not met.
3. A8 downforce is checked by formula, not by summing wheel loads at 160 km/h as the design asks.
4. Manual M1-M10 not done. M10 needs a real GPU.
5. Straight map sky is flat brown and lighting is overexposed; compare all three maps for M3.
6. PR https://github.com/Aneuuu/customcar/pull/2 is stacked on #1. **Do not merge.**

## A16 working notes

- Track: `TrackGeometry.corner_centerline`, A15 already passes (closed, 1508 m). Clockwise, first straight −Z.
- `TestSession`: outlap `lap_state` 0→2 after prog>80, flying=1 on line **on asphalt**. Off-asphalt during flying sets state back to 2. Checkpoints 1/4, 1/2, 3/4. Recording requires `run_valid`.
- `half_w = 6`. `get_surface_at` dirt beyond 6.4 m. Four wheels off asphalt invalidates the lap.
- Hairpin R=20 is the slowest; long straight at x=220 is where the full car overshoots the R35.
- Fast iterate: `res://tests/probe_a16.tscn` (prints `PROBE_A16 stock=… full=…`).
- Do not drive on the acceptance world’s 4000×20000 ground during laps (`_lap_time` already sets `ground.collision_layer = 0`).

## Art / audio / MCP constraints

Recorded in `art_src/README.md`. Per-asset:

| Asset | MVP | Tool |
|---|---|---|
| UI icons, `icon.svg` | yes | **Inkscape**-compatible SVG (`tools/gen_ui_svg.py`) |
| CJK font | yes | Noto Sans SC OFL |
| Car/part meshes | yes | **Blender** procedural PBR, no painted textures |
| Painted textures | no | **Krita** later |
| Raster edit/combine | no | **GIMP** later |
| SFX | no (design 1.4) | **jsfxr** generate, **Audacity** edit later |
| Godot MCP Native 1.0.8 (asset 5125) | **not used** | Editor MCP for Godot **4.6**. This project is **4.8 headless**. Runtime game must not ship it. No secrets. |

No logos. No purchased packs. CLI/scripted generation is OK.

## Deviations to keep in the PR

- Driver mass on the centerline (avoids a constant pull).
- A8 aero 992 N is from the formula, not live wheel-load integration at 160 km/h.
- No sound in MVP.
- Solid PBR, no Krita textures.
- A16 autopilot is slower than the design prototype (~76 s vs ~60 s) and does not use downforce for corner speed (the design says the prototype AI did not either).

## Tools / env

- `godot --version` → 4.8.stable
- Jolt enabled in `project.godot`
- Do not enable Blender import in Godot (`filesystem/import/blender/enabled=false`); GLBs are pre-exported.
- After pulling, run `godot --headless --path . --import` once if `.godot` is empty.
