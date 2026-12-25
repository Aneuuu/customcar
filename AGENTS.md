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

Last **full** acceptance (`godot --headless --fixed-fps 120 --path . res://tests/acceptance.tscn`) after A11/A17 fixes, **before** the latest A16-only autopilot tweaks:

- **PASS** A1–A15, A17, A18, A19, A20 (A20 skipped without `--denylist`)
- **A11** RWD 224.5 km/h, AWD 229.5 km/h (targets 225 / 230 ±2)
- **A17** 40 km/h stock=2.26 track=1.52; 74 km/h stock=2.26 track=4.02
- **FAIL A16** in that full run (laps −1/−1). Later `probe_a16` **does complete laps**.

A16 probe after the curvature-feedforward / softer CTE / earlier-brake rewrite (`v_cap=34`, `a_brake=5.0*mu`, **no** extra mu exponent):

```text
PROBE_A16 stock=81.48 full=70.85 ok=true
```

Ratio ≈ 13% (need ≥5%). Prototype reference in `docs/design.md` is 59.8 vs 54.6 s; this AI is still slower in absolute time (stock ~81 s vs ~60 s) because it brakes early and the full car carries more speed through R35. **Re-run the full suite** (`res://tests/acceptance.tscn`) — the last full run was before this autopilot change. Do not re-introduce `pow(mu/1.10, …)` (it made the full car slower via CTE cuts).

**Not verified:** in-game screenshots (garage + drive), manual M1–M10, A20 with a real denylist, play in a headed window.

## What is failing / remaining

1. **Full A1–A20** after the A16 autopilot rewrite (probe passed; suite not re-run yet).
2. Keep A16 on the 12 m asphalt. The old CTE cliff (`v_max=10` at |cte|>4) made the turbo crawl the R35; the current caps are 0.90× / 14 / 8 m/s. If a later driver is faster in absolute time, re-check the 5% ratio — do not add per-car hidden coefficients.
3. **Screenshots** — `tests/screenshot.tscn`. `DISPLAY=:1` and `xvfb-run` exist on this VM. Copy PNGs out of `user://shots/` (Godot user dir) if the PR should show them; do not commit huge binaries without need.
4. **Manual M1–M10** in `docs/design.md` §12.2 — garage orbit, slot install, three maps, camera, HUD Chinese, A/B, save.
5. **PR** — open/update via `ManagePullRequest` on `cursor/car-mod-game-mvp-b0e8`, base `cursor/car-mod-game-design-989b`, `stack_on: 1`. Do not use `gh` to create the PR.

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
