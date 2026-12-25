#!/usr/bin/env python3
"""Generate simplified, original, unbranded vehicle GLBs from data/*.json."""

from __future__ import annotations

import json
import math
import sys
from pathlib import Path

import bpy
import bmesh
from mathutils import Vector, Euler

REPO = Path(__file__).resolve().parents[3]
DATA = REPO / "data"
MANIFEST = REPO / "art_src" / "blender" / "manifest.json"
BLEND_DIR = REPO / "art_src" / "blender"


def load_json(path: Path):
    return json.loads(path.read_text(encoding="utf-8"))


def v(spec, key, default=0.0):
    item = spec.get(key, default)
    if isinstance(item, dict) and "v" in item:
        return item["v"]
    return item if item is not None else default


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.unit_settings.system = "METRIC"
    scene.unit_settings.scale_length = 1.0
    scene.unit_settings.length_unit = "METERS"


def mat(name, color, rough=0.55, metal=0.0, alpha=1.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Metallic"].default_value = metal
    if alpha < 0.999:
        bsdf.inputs["Alpha"].default_value = alpha
        m.blend_method = "BLEND"
        m.use_backface_culling = False
    return m


def new_obj(name, mesh, loc=(0, 0, 0), rot=(0, 0, 0), parent=None):
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.location = loc
    obj.rotation_euler = rot
    if parent:
        obj.parent = parent
    return obj


def empty(name, loc, parent=None, rot=None):
    obj = bpy.data.objects.new(name, None)
    obj.empty_display_type = "PLAIN_AXES"
    obj.empty_display_size = 0.08
    obj.location = loc
    if rot is not None:
        obj.rotation_euler = Euler(rot)
    bpy.context.collection.objects.link(obj)
    if parent:
        obj.parent = parent
    return obj


# Godot (right, up, back) -> Blender (right, forward, up)
def g_to_b(p):
    return (p[0], -p[2], p[1])


# Per-platform cabin / shell layout from docs/continuation-decisions.md §3.
# cam/steer are Godot metres. Belt and body cuts are Blender metres (Y forward, Z up).
LAYOUT = {
    "pf_rwd_coupe": {
        "cam": (-0.36, 0.77, 0.10),
        "steer": (-0.36, 0.44, -0.40),
        "ws_root_y": 0.84,
        "ws_top_y": 0.26,
        "roof_rear_y": -0.80,
        "rw_root_y": -1.42,
        "belt_z": 0.57,
        "hood_front_z": 0.34,
        "tail_z": 0.56,
    },
    "pf_fwd_hatch": {
        "cam": (-0.36, 0.86, 0.05),
        "steer": (-0.36, 0.53, -0.45),
        "ws_root_y": 0.98,
        "ws_top_y": 0.34,
        "roof_rear_y": -1.50,
        "rw_root_y": -1.95,
        "belt_z": 0.63,
        "hood_front_z": 0.37,
        "tail_z": 0.62,
    },
    "pf_awd_hatch": {
        "cam": (-0.36, 0.89, 0.05),
        "steer": (-0.36, 0.56, -0.45),
        "ws_root_y": 0.95,
        "ws_top_y": 0.32,
        "roof_rear_y": -1.45,
        "rw_root_y": -1.88,
        "belt_z": 0.64,
        "hood_front_z": 0.39,
        "tail_z": 0.64,
    },
}


def plate(name, sx, sy, sz, loc, parent, material, rot=(0.0, 0.0, 0.0)):
    obj = new_obj(name, box_mesh(name + "_m", sx, sy, sz), loc, rot, parent)
    assign(obj, material)
    return obj


def bar_y(name, p0, p1, width, thick, parent, material):
    a = Vector(p0)
    b = Vector(p1)
    delta = b - a
    length = delta.length
    if length < 1e-5:
        return None
    mid = (a + b) * 0.5
    obj = new_obj(name, box_mesh(name + "_m", width, length, thick), mid, parent=parent)
    obj.rotation_euler = delta.to_track_quat("Y", "Z").to_euler()
    assign(obj, material)
    return obj


def box_mesh(name, sx, sy, sz):
    mesh = bpy.data.meshes.new(name)
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for vert in bm.verts:
        vert.co.x *= sx
        vert.co.y *= sy
        vert.co.z *= sz
    bm.to_mesh(mesh)
    bm.free()
    mesh.update()
    return mesh


def cyl_mesh(name, radius, depth, seg=16, axis="Z"):
    mesh = bpy.data.meshes.new(name)
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=seg, radius1=radius, radius2=radius, depth=depth)
    if axis == "X":
        bmesh.ops.rotate(bm, verts=bm.verts, cent=(0, 0, 0), matrix=_rot(0, math.pi / 2, 0))
    elif axis == "Y":
        bmesh.ops.rotate(bm, verts=bm.verts, cent=(0, 0, 0), matrix=_rot(math.pi / 2, 0, 0))
    bm.to_mesh(mesh)
    bm.free()
    mesh.update()
    return mesh


def _rot(x, y, z):
    from mathutils import Matrix

    return Matrix.Rotation(x, 4, "X") @ Matrix.Rotation(y, 4, "Y") @ Matrix.Rotation(z, 4, "Z")


def torus_xz(name, major, minor, n1=28, n2=12):
    # Blender XZ plane, axial +Y. After export_yup this is Godot XY, axial -Z.
    mesh = bpy.data.meshes.new(name)
    verts = []
    faces = []
    for i in range(n1):
        u = i / n1 * math.tau
        cu, su = math.cos(u), math.sin(u)
        for j in range(n2):
            vv = j / n2 * math.tau
            cv, sv = math.cos(vv), math.sin(vv)
            r = major + minor * cv
            verts.append((r * cu, minor * sv, r * su))
    for i in range(n1):
        i2 = (i + 1) % n1
        for j in range(n2):
            j2 = (j + 1) % n2
            a = i * n2 + j
            b = i2 * n2 + j
            c = i2 * n2 + j2
            d = i * n2 + j2
            faces.append((a, b, c, d))
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    return mesh


def torus_mesh(name, major, minor, n1=28, n2=12):
    mesh = bpy.data.meshes.new(name)
    verts = []
    faces = []
    for i in range(n1):
        u = i / n1 * math.tau
        cu, su = math.cos(u), math.sin(u)
        for j in range(n2):
            v = j / n2 * math.tau
            cv, sv = math.cos(v), math.sin(v)
            r = major + minor * cv
            # Blender: X = axial (wheel spin axis), YZ = plane of tire
            verts.append((minor * sv, r * cu, r * su))
    for i in range(n1):
        i2 = (i + 1) % n1
        for j in range(n2):
            j2 = (j + 1) % n2
            a = i * n2 + j
            b = i2 * n2 + j
            c = i2 * n2 + j2
            d = i * n2 + j2
            faces.append((a, b, c, d))
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    return mesh


def assign(obj, material):
    if obj.data and hasattr(obj.data, "materials"):
        obj.data.materials.clear()
        obj.data.materials.append(material)


def apply_tf(obj):
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    obj.select_set(False)


def groove_tire(mesh, width, pattern):
    bm = bmesh.new()
    bm.from_mesh(mesh)
    n_grooves = {"allseason": 5, "summer": 3, "semislick": 1}.get(pattern, 3)
    depth = {"allseason": 0.018, "summer": 0.011, "semislick": 0.003}.get(pattern, 0.01)
    n_circ = {"allseason": 12, "summer": 8, "semislick": 0}.get(pattern, 8)
    for v in bm.verts:
        radial = Vector((0.0, v.co.y, v.co.z))
        if radial.length < 1e-6:
            continue
        nrm = radial.normalized()
        if abs(v.co.x) < width * 0.44:
            k = math.sin(v.co.x / max(width, 0.01) * n_grooves * math.pi * 2)
            if k > 0.15:
                v.co += nrm * (-depth)
        if n_circ > 0:
            ang = math.atan2(v.co.z, v.co.y)
            ck = math.sin(ang * n_circ)
            if ck > 0.55 and abs(v.co.x) < width * 0.48:
                v.co += nrm * (-depth * 0.7)
    bm.to_mesh(mesh)
    bm.free()
    mesh.update()


def platform_from(pid, spec, mats):
    L = v(spec, "length_m")
    W = v(spec, "width_m")
    lay = LAYOUT[pid]
    vm = spec["visual_mounts"]

    def mb(name):
        m = vm[name]
        return g_to_b((float(m["x"]), float(m["y"]), float(m["z"])))

    cam_b = mb("cam_driver")
    steer_b = mb("mount_steering")
    root = bpy.data.objects.new(pid, None)
    bpy.context.collection.objects.link(root)
    floor = new_obj("vis_floor", box_mesh("floor", W * 0.62, L * 0.55, 0.04), (0, -0.15, -0.06), parent=root)
    assign(floor, mats["chassis"])
    for sx in (-1, 1):
        sill = new_obj(
            f"vis_sill_{'l' if sx < 0 else 'r'}",
            box_mesh("sill", 0.07, L * 0.5, 0.08),
            (sx * W * 0.28, -0.1, 0.02),
            parent=root,
        )
        assign(sill, mats["chassis"])
    # Dash: driver-side lip ~0.70 m ahead and 0.27 m below the eye, front at the cowl.
    eye = Vector(cam_b)
    dash_y0 = eye.y + 0.55
    dash_y1 = lay["ws_root_y"]
    dash_z_lip = eye.z - 0.27
    dash_z_cowl = lay["belt_z"] - 0.06
    dash = plate(
        "vis_dash",
        W * 0.58,
        max(0.22, dash_y1 - dash_y0),
        0.16,
        (0.0, (dash_y0 + dash_y1) * 0.5, (dash_z_lip + dash_z_cowl) * 0.5),
        root,
        mats["interior"],
    )
    _ = dash
    shroud = plate(
        "vis_shroud",
        0.38,
        0.10,
        0.18,
        (eye.x, eye.y + 0.62, eye.z - 0.20 - 0.09),
        root,
        mats["interior"],
    )
    _ = shroud
    # Seats stay behind the 0.25 m eye sphere: front face <= eye.y - 0.28.
    seat_y = eye.y - 0.52
    seat_fl = plate("vis_seat_fl", 0.42, 0.48, 0.38, (-0.36, seat_y, 0.18), root, mats["seat"])
    seat_fr = plate("vis_seat_fr", 0.42, 0.48, 0.38, (0.36, seat_y, 0.18), root, mats["seat"])
    _ = (seat_fl, seat_fr)
    rear = plate("vis_seats_rear", W * 0.50, 0.40, 0.30, (0.0, min(-0.70, lay["roof_rear_y"] + 0.15), 0.18), root, mats["seat"])
    _ = rear
    tunnel = plate("vis_tunnel", 0.16, 0.70, 0.10, (0.0, eye.y - 0.15, 0.02), root, mats["chassis"])
    _ = tunnel
    for name in (
        "mount_hub_fl",
        "mount_hub_fr",
        "mount_hub_rl",
        "mount_hub_rr",
        "mount_strut_fl",
        "mount_strut_fr",
        "mount_strut_rl",
        "mount_strut_rr",
        "mount_engine",
        "mount_shell",
        "mount_aero_front",
        "mount_aero_rear",
        "cam_driver",
    ):
        empty(name, mb(name), root)
    empty("mount_steering", steer_b, root, rot=(-math.radians(22.0), 0.0, 0.0))
    return root


def shell_from(pid, spec, mats, color):
    L = v(spec, "length_m")
    W = v(spec, "width_m")
    H = v(spec, "height_m")
    wb = v(spec, "wheelbase_m")
    lay = LAYOUT[pid.replace("sh_", "pf_")]
    root = bpy.data.objects.new(pid, None)
    bpy.context.collection.objects.link(root)
    roof_z = H - 0.32
    sill_z = -0.13
    t = 0.05
    belt = lay["belt_z"]
    ws_root = lay["ws_root_y"]
    ws_top = lay["ws_top_y"]
    roof_rear = lay["roof_rear_y"]
    rw_root = lay["rw_root_y"]
    hood_fz = lay["hood_front_z"]
    tail_z = lay["tail_z"]
    half = W * 0.5
    y_f = L * 0.5
    y_r = -L * 0.5
    hub_f = wb * 0.5
    hub_r = -wb * 0.5
    arch = 0.38
    arch_top = 0.40
    body = mats["body"]
    pillar_m = mats["pillar"]
    glass_f = mats["glass_f"]
    glass_s = mats["glass"]
    # Nose, hood, tail, trunk — outer envelope hits L × W × (H − R).
    plate("vis_shell_nose", W, t, hood_fz - sill_z, (0.0, y_f - t * 0.5, (hood_fz + sill_z) * 0.5), root, body)
    bar_y(
        "vis_shell_hood",
        (0.0, y_f, hood_fz - 0.02),
        (0.0, ws_root, belt - 0.02),
        W,
        0.04,
        root,
        body,
    )
    plate("vis_shell_cowl", W - 0.04, 0.10, 0.12, (0.0, ws_root - 0.02, belt - 0.04), root, body)
    plate("vis_shell_tail", W, t, tail_z - sill_z, (0.0, y_r + t * 0.5, (tail_z + sill_z) * 0.5), root, body)
    trunk_len = max(0.20, rw_root - y_r)
    plate(
        "vis_shell_trunk",
        W - 0.08,
        trunk_len,
        0.04,
        (0.0, (rw_root + y_r) * 0.5, tail_z - 0.02),
        root,
        body,
    )
    plate("vis_shell_bumper_f", W * 0.92, 0.10, 0.14, (0.0, y_f - 0.06, sill_z + 0.10), root, body)
    plate("vis_shell_bumper_r", W * 0.92, 0.10, 0.14, (0.0, y_r + 0.06, sill_z + 0.10), root, body)
    plate("vis_shell_roof", 2.0 * (half - 0.20), max(0.20, ws_top - roof_rear), t, (0.0, (ws_top + roof_rear) * 0.5, roof_z - t * 0.5 - 0.01), root, body)
    # Headliner only aft of the eye so VIEW-clear stays clear.
    plate(
        "vis_shell_headliner",
        2.0 * (half - 0.24),
        max(0.15, -0.35 - roof_rear),
        0.03,
        (0.0, (-0.35 + roof_rear) * 0.5, roof_z - 0.05),
        root,
        pillar_m,
    )
    # Side skins with wheel-arch openings (front/rear ±0.38 m, open below z=0.40).
    for sx, side in ((-1.0, "l"), (1.0, "r")):
        x = sx * (half - t * 0.5)
        t_arch = (hub_f + arch - ws_root) / max(y_f - ws_root, 0.1)
        t_arch = max(0.0, min(1.0, t_arch))
        arch_f_top = belt + t_arch * (hood_fz - belt)
        arch_f_top = max(arch_f_top, arch_top + 0.05)
        segs = [
            ("nose", hub_f + arch, y_f, sill_z, hood_fz),
            ("door", hub_r + arch, hub_f - arch, sill_z, belt),
            ("tail", y_r, hub_r - arch, sill_z, belt),
            ("arch_f", hub_f - arch, hub_f + arch, arch_top, arch_f_top),
            ("arch_r", hub_r - arch, hub_r + arch, arch_top, belt),
        ]
        for key, ya, yb, z0, z1 in segs:
            ly = abs(yb - ya)
            lz = abs(z1 - z0)
            if ly < 0.04 or lz < 0.03:
                continue
            plate(
                f"vis_shell_{key}_{side}",
                t,
                ly,
                lz,
                (x, (ya + yb) * 0.5, (z0 + z1) * 0.5),
                root,
                body,
            )
        # A/B/C pillars. Root half-width W/2−0.10, roof W/2−0.20.
        x_root = sx * (half - 0.10)
        x_roof = sx * (half - 0.20)
        bar_y(f"vis_shell_apillar_{side}", (x_root, ws_root, belt), (x_roof, ws_top, roof_z - 0.04), 0.06, 0.09, root, pillar_m)
        b_y = (ws_top + roof_rear) * 0.5
        bar_y(f"vis_shell_bpillar_{side}", (x_root, b_y, belt), (x_roof, b_y, roof_z - 0.04), 0.06, 0.09, root, pillar_m)
        bar_y(f"vis_shell_cpillar_{side}", (x_root, rw_root, belt), (x_roof, roof_rear, roof_z - 0.04), 0.06, 0.09, root, pillar_m)
        g_h = roof_z - belt - 0.08
        plate(
            f"vis_glass_side_{side}",
            0.02,
            max(0.20, ws_top - roof_rear - 0.08),
            g_h,
            (sx * (half - 0.14), (ws_top + roof_rear) * 0.5, belt + 0.02 + g_h * 0.5),
            root,
            glass_s,
        )
    bar_y(
        "vis_glass_front",
        (0.0, ws_root, belt + 0.02),
        (0.0, ws_top, roof_z - 0.05),
        2.0 * (half - 0.22),
        0.02,
        root,
        glass_f,
    )
    bar_y(
        "vis_glass_rear",
        (0.0, roof_rear, roof_z - 0.05),
        (0.0, rw_root, belt + 0.04),
        2.0 * (half - 0.24),
        0.02,
        root,
        glass_s,
    )
    for sx in (-1.0, 1.0):
        plate(f"vis_lamp_f_{int(sx)}", 0.22, 0.05, 0.08, (sx * W * 0.32, y_f - 0.04, hood_fz - 0.12), root, mats["lamp"])
        plate(f"vis_lamp_r_{int(sx)}", 0.20, 0.05, 0.08, (sx * W * 0.32, y_r + 0.04, tail_z - 0.14), root, mats["rear"])
    _ = color
    return root


def engine_from(eid, mats):
    root = bpy.data.objects.new(eid, None)
    bpy.context.collection.objects.link(root)
    if eid == "en_na20":
        block = new_obj("vis_block", box_mesh("b", 0.42, 0.38, 0.32), (0, 0, 0), parent=root)
        assign(block, mats["al"])
        head = new_obj("vis_head", box_mesh("h", 0.42, 0.36, 0.12), (0, 0, 0.22), parent=root)
        assign(head, mats["al2"])
        intake = new_obj("vis_intake", box_mesh("i", 0.16, 0.32, 0.1), (0.22, 0, 0.18), parent=root)
        assign(intake, mats["black"])
    elif eid == "en_na24":
        block = new_obj("vis_block", box_mesh("b", 0.48, 0.48, 0.28), (0, 0, -0.02), parent=root)
        assign(block, mats["iron"])
        head = new_obj("vis_head", box_mesh("h", 0.48, 0.46, 0.12), (0, 0, 0.18), parent=root)
        assign(head, mats["al2"])
        cover = new_obj("vis_cover", box_mesh("c", 0.4, 0.4, 0.03), (0, 0, 0.255), parent=root)
        assign(cover, mats["black"])
        intake = new_obj("vis_intake", cyl_mesh("i", 0.06, 0.36, 12, "Y"), (0.28, 0, 0.14), parent=root)
        assign(intake, mats["al"])
    else:
        block = new_obj("vis_block", box_mesh("b", 0.4, 0.36, 0.3), (0, 0, 0), parent=root)
        assign(block, mats["iron"])
        head = new_obj("vis_head", box_mesh("h", 0.4, 0.34, 0.12), (0, 0, 0.21), parent=root)
        assign(head, mats["al2"])
        snail = new_obj("vis_snail", cyl_mesh("s", 0.09, 0.08, 16, "X"), (-0.28, -0.05, 0.02), parent=root)
        assign(snail, mats["cast"])
        pipe = new_obj("vis_pipe", cyl_mesh("p", 0.035, 0.22, 10, "Y"), (-0.28, 0.12, 0.02), parent=root)
        assign(pipe, mats["cast"])
        ic = new_obj("vis_cooler", box_mesh("ic", 0.34, 0.12, 0.18), (0, 0.28, 0.05), parent=root)
        assign(ic, mats["al"])
    return root


def tire_from(tid, width_mm, pattern, mats):
    width = width_mm / 1000.0
    aspect = 0.40
    rim_in = 18.0
    r = (rim_in * 25.4 + 2 * width_mm * aspect) / 2000.0
    minor = width * 0.42
    major = r - minor
    root = bpy.data.objects.new(tid, None)
    bpy.context.collection.objects.link(root)
    mesh = torus_mesh("tire", major, minor, 48, 20)
    groove_tire(mesh, width, pattern)
    t = new_obj("vis_tire", mesh, (0, 0, 0), parent=root)
    assign(t, mats["rubber"])
    return root


def rim_from(mats):
    root = bpy.data.objects.new("rim_18", None)
    bpy.context.collection.objects.link(root)
    hub = new_obj("vis_hub", cyl_mesh("hub", 0.06, 0.08, 16, "X"), parent=root)
    assign(hub, mats["rim"])
    barrel = new_obj("vis_barrel", cyl_mesh("bar", 0.20, 0.16, 24, "X"), parent=root)
    assign(barrel, mats["rim"])
    for i in range(5):
        a = i / 5 * math.tau
        sp = new_obj(f"vis_spoke_{i}", box_mesh("sp", 0.04, 0.16, 0.03), (0, math.sin(a) * 0.1, math.cos(a) * 0.1), (0, 0, a), parent=root)
        assign(sp, mats["rim"])
    return root


def susp_from(sid, coil_col, mats):
    root = bpy.data.objects.new(sid, None)
    bpy.context.collection.objects.link(root)
    tube = new_obj("vis_tube", cyl_mesh("tube", 0.028, 0.32, 12, "Z"), (0, 0, -0.16), parent=root)
    assign(tube, mats["metal"])
    coil = new_obj("coil", cyl_mesh("coil", 0.07, 0.20, 12, "Z"), (0.0, 0.0, -0.12), parent=root)
    cm = mat(f"mat_coil_{sid}", tuple(coil_col), 0.35, 0.05)
    bsdf = cm.node_tree.nodes.get("Principled BSDF")
    if bsdf and "Emission Color" in bsdf.inputs:
        bsdf.inputs["Emission Color"].default_value = (*tuple(coil_col), 1.0)
        bsdf.inputs["Emission Strength"].default_value = 0.55
    assign(coil, cm)
    fork = new_obj("vis_fork", box_mesh("fk", 0.12, 0.04, 0.04), (0, 0, -0.32), parent=root)
    assign(fork, mats["metal"])
    return root


def export_glb(path: Path):
    path.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=str(path),
        export_format="GLB",
        export_yup=True,
        export_apply=True,
        export_cameras=False,
        export_lights=False,
        export_animations=False,
        export_extras=True,
        export_copyright="",
        export_skins=False,
        export_morph=False,
    )


def save_blend(path: Path):
    path.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(path), compress=True)


def build_item(item, platforms, mats):
    kind = item["kind"]
    iid = item["id"]
    clear_scene()
    mats = make_mats()
    if kind == "platform":
        spec = platforms[iid]["spec"]
        platform_from(iid, spec, mats)
    elif kind == "shell":
        spec = platforms[item["platform"]]["spec"]
        colors = {
            "sh_fwd_hatch": (0.26, 0.28, 0.30),
            "sh_rwd_coupe": (0.22, 0.24, 0.28),
            "sh_awd_hatch": (0.40, 0.36, 0.32),
        }
        mats["body"] = mat("mat_body", colors[iid], 0.65, 0.0)
        shell_from(iid, spec, mats, colors[iid])
    elif kind == "engine":
        engine_from(iid, mats)
    elif kind == "tire":
        tire_from(iid, item["width_mm"], item["pattern"], mats)
    elif kind == "rim":
        rim_from(mats)
    elif kind == "suspension":
        susp_from(iid, item["coil"], mats)
    elif kind == "panel":
        root = bpy.data.objects.new(iid, None)
        bpy.context.collection.objects.link(root)
        p = new_obj("vis_panel", box_mesh("p", 1.1, 0.08, 0.42), (0, 0, 0.2), parent=root)
        assign(p, mats["interior"])
    elif kind == "splitter":
        root = bpy.data.objects.new(iid, None)
        bpy.context.collection.objects.link(root)
        p = new_obj("vis_splitter", box_mesh("sp", 1.55, 0.28, 0.04), (0, 0, 0), parent=root)
        assign(p, mats["aero"])
        fence = new_obj("vis_fence", box_mesh("fn", 1.55, 0.03, 0.06), (0, -0.12, 0.04), parent=root)
        assign(fence, mats["aero"])
    elif kind == "wing":
        root = bpy.data.objects.new(iid, None)
        bpy.context.collection.objects.link(root)
        plane = new_obj("vis_wing", box_mesh("w", 1.35, 0.22, 0.04), (0, 0, 0.18), parent=root)
        assign(plane, mats["aero"])
        for sx in (-1, 1):
            end = new_obj(f"vis_end_{sx}", box_mesh("e", 0.04, 0.22, 0.16), (sx * 0.67, 0, 0.18), parent=root)
            assign(end, mats["aero"])
        stalk = new_obj("vis_stalk", box_mesh("st", 0.08, 0.08, 0.18), (0, 0, 0.09), parent=root)
        assign(stalk, mats["aero"])
    elif kind == "steering":
        root = bpy.data.objects.new(iid, None)
        bpy.context.collection.objects.link(root)
        rim = new_obj("vis_steer_ring", torus_xz("sw", 0.175, 0.016, 28, 10), parent=root)
        assign(rim, mats["black"])
        hub = new_obj("vis_hub", cyl_mesh("sh", 0.035, 0.03, 12, "Y"), parent=root)
        assign(hub, mats["metal"])
        for i, ang in enumerate((math.radians(30.0), math.radians(150.0), math.radians(270.0))):
            sp = new_obj(
                f"vis_spoke_{i}",
                box_mesh("sp", 0.14, 0.03, 0.02),
                (math.cos(ang) * 0.08, 0.0, math.sin(ang) * 0.08),
                (0.0, 0.0, ang - math.pi * 0.5),
                parent=root,
            )
            assign(sp, mats["metal"])
        mark = new_obj("vis_steer_mark", box_mesh("mk", 0.03, 0.02, 0.04), (0.0, 0.0, 0.175), parent=root)
        assign(mark, mats["mark"])
    elif kind == "garage":
        root = bpy.data.objects.new(iid, None)
        bpy.context.collection.objects.link(root)
        floor = new_obj("vis_floor", box_mesh("gf", 16, 16, 0.2), (0, 0, -0.1), parent=root)
        assign(floor, mats["concrete"])
        for i, loc in enumerate(((0, 8, 2.4), (0, -8, 2.4), (8, 0, 2.4), (-8, 0, 2.4))):
            w = new_obj(f"vis_wall_{i}", box_mesh("w", 16 if loc[0] == 0 else 0.2, 0.2 if loc[0] == 0 else 16, 4.8), loc, parent=root)
            assign(w, mats["wall"])
        ceil = new_obj("vis_ceil", box_mesh("c", 16, 16, 0.15), (0, 0, 4.8), parent=root)
        assign(ceil, mats["wall"])
        for i, loc in enumerate(((-4, 4, 4.5), (4, 4, 4.5), (-4, -4, 4.5), (4, -4, 4.5))):
            lamp = new_obj(f"vis_lamp_{i}", box_mesh("lp", 1.6, 0.4, 0.08), loc, parent=root)
            assign(lamp, mats["lamp"])
    elif kind == "cone":
        root = bpy.data.objects.new(iid, None)
        bpy.context.collection.objects.link(root)
        c = new_obj("vis_cone", cyl_mesh("c", 0.08, 0.45, 10, "Z"), (0, 0, 0.22), parent=root)
        assign(c, mats["orange"])
        base = new_obj("vis_base", box_mesh("b", 0.28, 0.28, 0.04), (0, 0, 0.02), parent=root)
        assign(base, mats["orange"])
    elif kind == "barrier":
        root = bpy.data.objects.new(iid, None)
        bpy.context.collection.objects.link(root)
        b = new_obj("vis_barrier-convcol", box_mesh("b", 2.4, 0.35, 0.85), (0, 0, 0.42), parent=root)
        assign(b, mats["barrier"])
    elif kind == "board":
        root = bpy.data.objects.new(iid, None)
        bpy.context.collection.objects.link(root)
        pole = new_obj("vis_pole", cyl_mesh("p", 0.03, 1.4, 8, "Z"), (0, 0, 0.7), parent=root)
        assign(pole, mats["metal"])
        board = new_obj("vis_board", box_mesh("bd", 0.7, 0.06, 0.35), (0, 0, 1.25), parent=root)
        assign(board, mats["board"])
    else:
        raise SystemExit(f"unknown kind {kind}")

    out = REPO / item["out"]
    blend = BLEND_DIR / "generated" / f"{iid}.blend"
    save_blend(blend)
    export_glb(out)
    print("built", iid, "->", out)


def make_mats():
    return {
        "chassis": mat("mat_chassis", (0.14, 0.14, 0.15), 0.6, 0.3),
        "interior": mat("mat_interior", (0.18, 0.18, 0.2), 0.7, 0.0),
        "seat": mat("mat_seat", (0.12, 0.13, 0.14), 0.8, 0.0),
        "glass": mat("mat_glass", (0.12, 0.16, 0.2), 0.05, 0.0, 0.25),
        "glass_f": mat("mat_glass_f", (0.10, 0.14, 0.18), 0.04, 0.0, 0.06),
        "pillar": mat("mat_pillar", (0.12, 0.12, 0.13), 0.85, 0.0),
        "mark": mat("mat_mark", (0.85, 0.35, 0.08), 0.5, 0.0),
        "lamp": mat("mat_lamp", (0.92, 0.92, 0.88), 0.2, 0.0),
        "rear": mat("mat_rear", (0.55, 0.1, 0.1), 0.35, 0.0),
        "al": mat("mat_al", (0.72, 0.73, 0.74), 0.35, 0.8),
        "al2": mat("mat_al2", (0.55, 0.56, 0.58), 0.4, 0.7),
        "iron": mat("mat_iron", (0.28, 0.28, 0.3), 0.5, 0.6),
        "cast": mat("mat_cast", (0.22, 0.2, 0.18), 0.55, 0.5),
        "black": mat("mat_black", (0.04, 0.04, 0.04), 0.6, 0.0),
        "rubber": mat("mat_rubber", (0.04, 0.04, 0.045), 0.85, 0.0),
        "rim": mat("mat_rim", (0.78, 0.79, 0.8), 0.3, 0.7),
        "metal": mat("mat_metal", (0.35, 0.36, 0.38), 0.4, 0.7),
        "aero": mat("mat_aero", (0.07, 0.07, 0.08), 0.4, 0.1),
        "concrete": mat("mat_concrete", (0.38, 0.37, 0.35), 0.9, 0.0),
        "wall": mat("mat_wall", (0.55, 0.54, 0.5), 0.85, 0.0),
        "orange": mat("mat_orange", (0.85, 0.35, 0.08), 0.6, 0.0),
        "barrier": mat("mat_barrier", (0.75, 0.55, 0.12), 0.55, 0.0),
        "board": mat("mat_board", (0.9, 0.9, 0.88), 0.5, 0.0),
        "body": mat("mat_body", (0.5, 0.5, 0.52), 0.45, 0.05),
    }


def main():
    man = load_json(MANIFEST)
    platforms = {}
    for p in (DATA / "parts" / "platform").glob("*.json"):
        doc = load_json(p)
        platforms[doc["id"]] = doc
    only = None
    if "--" in sys.argv:
        only = set(sys.argv[sys.argv.index("--") + 1 :])
    for item in man["models"]:
        if item.get("mode") == "manual":
            print("skip manual", item["id"])
            continue
        if only and item["id"] not in only and item["out"] not in only:
            continue
        build_item(item, platforms, None)
    print("done")


if __name__ == "__main__":
    main()
