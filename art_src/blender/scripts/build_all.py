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


def empty(name, loc, parent=None):
    obj = bpy.data.objects.new(name, None)
    obj.empty_display_type = "PLAIN_AXES"
    obj.empty_display_size = 0.08
    obj.location = loc
    bpy.context.collection.objects.link(obj)
    if parent:
        obj.parent = parent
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
    # extra rings as visual tread via vertex offset
    bm = bmesh.new()
    bm.from_mesh(mesh)
    n_grooves = {"allseason": 5, "summer": 3, "semislick": 1}.get(pattern, 3)
    for v in bm.verts:
        # torus after rotate: x is axial (width)
        if abs(v.co.x) < width * 0.42:
            k = math.sin(v.co.x / max(width, 0.01) * n_grooves * math.pi * 2)
            radial = Vector((0.0, v.co.y, v.co.z))
            if radial.length > 1e-6:
                v.co += radial.normalized() * (-0.004 * (1.0 if k > 0 else 0.0))
    bm.to_mesh(mesh)
    bm.free()
    mesh.update()


def platform_from(pid, spec, mats):
    L = v(spec, "length_m")
    W = v(spec, "width_m")
    H = v(spec, "height_m")
    wb = v(spec, "wheelbase_m")
    tf = v(spec, "track_front_m")
    tr = v(spec, "track_rear_m")
    el = spec.get("engine_local", {})
    root = bpy.data.objects.new(pid, None)
    bpy.context.collection.objects.link(root)
    floor = new_obj("vis_floor", box_mesh("floor", W * 0.72, L * 0.78, 0.06), (0, 0, -0.04), parent=root)
    assign(floor, mats["chassis"])
    for sx in (-1, 1):
        sill = new_obj(
            f"vis_sill_{'l' if sx < 0 else 'r'}",
            box_mesh("sill", 0.08, L * 0.7, 0.12),
            (sx * W * 0.32, 0, 0.04),
            parent=root,
        )
        assign(sill, mats["chassis"])
    dash = new_obj("vis_dash", box_mesh("dash", W * 0.62, 0.28, 0.22), (0, wb * 0.18, 0.42), parent=root)
    assign(dash, mats["interior"])
    seat_f = new_obj("vis_seat_fl", box_mesh("seat", 0.42, 0.48, 0.38), (-0.32, 0.12, 0.22), parent=root)
    assign(seat_f, mats["seat"])
    seat_fr = new_obj("vis_seat_fr", box_mesh("seat2", 0.42, 0.48, 0.38), (0.32, 0.12, 0.22), parent=root)
    assign(seat_fr, mats["seat"])
    rear = new_obj("vis_seats_rear", box_mesh("rseat", W * 0.55, 0.42, 0.32), (0, -0.55, 0.2), parent=root)
    assign(rear, mats["seat"])
    tunnel = new_obj("vis_tunnel", box_mesh("tun", 0.18, L * 0.45, 0.1), (0, 0, 0.04), parent=root)
    assign(tunnel, mats["chassis"])
    # mounts in Blender: +Y forward, +X right, +Z up. Godot hub FL = (-tf/2, 0, -wb/2) -> BL (-tf/2, wb/2, 0)
    empty("mount_hub_fl", (-tf / 2, wb / 2, 0), root)
    empty("mount_hub_fr", (tf / 2, wb / 2, 0), root)
    empty("mount_hub_rl", (-tr / 2, -wb / 2, 0), root)
    empty("mount_hub_rr", (tr / 2, -wb / 2, 0), root)
    empty("mount_strut_fl", (-tf / 2, wb / 2, 0.30), root)
    empty("mount_strut_fr", (tf / 2, wb / 2, 0.30), root)
    empty("mount_strut_rl", (-tr / 2, -wb / 2, 0.30), root)
    empty("mount_strut_rr", (tr / 2, -wb / 2, 0.30), root)
    # engine_local is Godot (x,y,z)=(right, up, back). Blender (x, y_fwd, z_up) = (x, -z, y)
    empty("mount_engine", (el.get("x", 0), -el.get("z", -1.1), el.get("y", 0.16)), root)
    empty("mount_shell", (0, 0, 0), root)
    empty("mount_aero_front", (0, L / 2 - 0.08, -0.12), root)
    empty("mount_aero_rear", (0, -L / 2 + 0.12, 0.42), root)
    empty("mount_steering", (-0.32, 0.38, 0.52), root)
    empty("cam_driver", (-0.32, 0.08, 0.62), root)
    _ = (H,)  # height used by shells
    return root


def shell_from(pid, spec, mats, color):
    L = v(spec, "length_m")
    W = v(spec, "width_m")
    H = v(spec, "height_m")
    root = bpy.data.objects.new(pid, None)
    bpy.context.collection.objects.link(root)
    # original boxy cabin: no brand grille, rectangular lamps
    # Origin is hub height, so the roof sits at overall height minus the wheel radius.
    roof = H - 0.32
    belt = H * 0.43
    cab_l = L * 0.42
    cab_y = -0.08
    glass_h = (roof - belt) * 0.74
    glass_z = belt + (roof - belt) * 0.5
    body = new_obj("vis_shell_body", box_mesh("body", W * 0.995, L * 0.985, H * 0.42), (0, 0, H * 0.22), parent=root)
    assign(body, mats["body"])
    cabin = new_obj("vis_shell_cabin", box_mesh("cabin", W * 0.82, cab_l, roof - H * 0.31), (0, cab_y, (roof + H * 0.31) / 2), parent=root)
    assign(cabin, mats["body"])
    glass_f = new_obj("vis_glass_front", box_mesh("gf", W * 0.72, 0.03, glass_h), (0, cab_y + cab_l / 2 + 0.01, glass_z), parent=root)
    assign(glass_f, mats["glass"])
    glass_r = new_obj("vis_glass_rear", box_mesh("gr", W * 0.7, 0.03, glass_h), (0, cab_y - cab_l / 2 - 0.01, glass_z), parent=root)
    assign(glass_r, mats["glass"])
    for sx, name in ((-1, "l"), (1, "r")):
        g = new_obj(f"vis_glass_side_{name}", box_mesh("gs", 0.03, L * 0.36, glass_h), (sx * (W * 0.41 + 0.01), cab_y, glass_z), parent=root)
        assign(g, mats["glass"])
    # generic rectangular lamps
    for sx in (-1, 1):
        lamp = new_obj(f"vis_lamp_f_{sx}", box_mesh("lf", 0.22, 0.06, 0.08), (sx * W * 0.32, L / 2 - 0.03, H * 0.24), parent=root)
        assign(lamp, mats["lamp"])
        rlamp = new_obj(f"vis_lamp_r_{sx}", box_mesh("lr", 0.2, 0.06, 0.08), (sx * W * 0.32, -L / 2 + 0.03, H * 0.26), parent=root)
        assign(rlamp, mats["rear"])
    # bumper slabs
    fb = new_obj("vis_shell_bumper_f", box_mesh("bf", W * 0.9, 0.12, 0.16), (0, L / 2 - 0.06, 0.08), parent=root)
    assign(fb, mats["body"])
    rb = new_obj("vis_shell_bumper_r", box_mesh("br", W * 0.9, 0.12, 0.16), (0, -L / 2 + 0.06, 0.08), parent=root)
    assign(rb, mats["body"])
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
        block = new_obj("vis_block", box_mesh("b", 0.48, 0.48, 0.34), (0, 0, 0), parent=root)
        assign(block, mats["iron"])
        head = new_obj("vis_head", box_mesh("h", 0.48, 0.46, 0.14), (0, 0, 0.24), parent=root)
        assign(head, mats["al2"])
        cover = new_obj("vis_cover", box_mesh("c", 0.4, 0.4, 0.04), (0, 0, 0.34), parent=root)
        assign(cover, mats["black"])
        intake = new_obj("vis_intake", cyl_mesh("i", 0.06, 0.4, 12, "Y"), (0.28, 0, 0.2), parent=root)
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
    mesh = torus_mesh("tire", major, minor, 36, 14)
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
    coil = new_obj("coil", cyl_mesh("coil", 0.045, 0.18, 10, "Z"), (0, 0, -0.12), parent=root)
    cm = mat(f"mat_coil_{sid}", tuple(coil_col), 0.4, 0.2)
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
            "sh_fwd_hatch": (0.62, 0.64, 0.66),
            "sh_rwd_coupe": (0.22, 0.24, 0.28),
            "sh_awd_hatch": (0.48, 0.44, 0.38),
        }
        mats["body"] = mat("mat_body", colors[iid], 0.45, 0.05)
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
        plane = new_obj("vis_wing", box_mesh("w", 1.35, 0.22, 0.04), (0, 0, 0.12), parent=root)
        assign(plane, mats["aero"])
        for sx in (-1, 1):
            end = new_obj(f"vis_end_{sx}", box_mesh("e", 0.04, 0.22, 0.16), (sx * 0.67, 0, 0.12), parent=root)
            assign(end, mats["aero"])
        stalk = new_obj("vis_stalk", box_mesh("st", 0.08, 0.08, 0.16), (0, 0, 0.0), parent=root)
        assign(stalk, mats["aero"])
    elif kind == "steering":
        root = bpy.data.objects.new(iid, None)
        bpy.context.collection.objects.link(root)
        rim = new_obj("vis_steer_ring", torus_mesh("sw", 0.16, 0.016, 24, 8), parent=root)
        assign(rim, mats["black"])
        hub = new_obj("vis_hub", cyl_mesh("sh", 0.035, 0.03, 12, "Z"), parent=root)
        assign(hub, mats["metal"])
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
        "glass": mat("mat_glass", (0.12, 0.16, 0.2), 0.05, 0.0, 0.35),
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
        "body": mat("mat_body", (0.05, 0.16, 0.27), 0.45, 0.05),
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
