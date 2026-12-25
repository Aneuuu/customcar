#!/usr/bin/env python3
"""Write data/*.json from the design document. Run from repo root."""

from __future__ import annotations

import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
DATA = ROOT / "data"


def qv(v, q: str, src=None, **extra):
    d = {"v": v, "q": q, "src": src}
    d.update(extra)
    return d


def dump(path: Path, obj) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(obj, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


def part(
    pid: str,
    slot: str,
    tier: int,
    display_name: str,
    model,
    spec: dict,
    *,
    mount: str = "",
    fits=None,
    requires=None,
    conflicts=None,
    effects=None,
):
    return {
        "schema_version": 1,
        "id": pid,
        "slot": slot,
        "tier": tier,
        "display_name": display_name,
        "model": model,
        "mount": mount,
        "fits": ["*"] if fits is None else fits,
        "requires": [] if requires is None else requires,
        "conflicts": [] if conflicts is None else conflicts,
        "spec": spec,
        "effects": [] if effects is None else effects,
    }


def xyz(x: float, y: float, z: float) -> dict:
    return {"x": round(float(x), 6), "y": round(float(y), 6), "z": round(float(z), 6)}


def make_visual_mounts(spec: dict, cam: tuple, steer: tuple, tail_z: float) -> dict:
    # Godot metres: +X right, +Y up, +Z rear. Written by this generator; Blender and A18 read it.
    length = spec["length_m"]["v"]
    wb = spec["wheelbase_m"]["v"]
    tf = spec["track_front_m"]["v"]
    tr = spec["track_rear_m"]["v"]
    el = spec["engine_local"]
    return {
        "mount_hub_fl": xyz(-tf / 2.0, 0.0, -wb / 2.0),
        "mount_hub_fr": xyz(tf / 2.0, 0.0, -wb / 2.0),
        "mount_hub_rl": xyz(-tr / 2.0, 0.0, wb / 2.0),
        "mount_hub_rr": xyz(tr / 2.0, 0.0, wb / 2.0),
        "mount_strut_fl": xyz(-tf / 2.0, 0.30, -wb / 2.0),
        "mount_strut_fr": xyz(tf / 2.0, 0.30, -wb / 2.0),
        "mount_strut_rl": xyz(-tr / 2.0, 0.30, wb / 2.0),
        "mount_strut_rr": xyz(tr / 2.0, 0.30, wb / 2.0),
        "mount_engine": xyz(el["x"], el["y"], el["z"]),
        "mount_shell": xyz(0.0, 0.0, 0.0),
        "mount_aero_front": xyz(0.0, -0.12, -(length / 2.0 - 0.08)),
        "mount_aero_rear": xyz(0.0, tail_z, length / 2.0 - 0.12),
        "mount_steering": xyz(steer[0], steer[1], steer[2]),
        "cam_driver": xyz(cam[0], cam[1], cam[2]),
    }


def main() -> None:
    dump(
        DATA / "constants.json",
        {
            "schema_version": 1,
            "air_density": qv(1.225, "tuned"),
            "gravity": qv(9.81, "tuned"),
            "driver_mass_kg": qv(75.0, "tuned"),
            "driver_half_mass_kg": qv(37.5, "tuned"),
            "rim_mass_kg": qv(9.0, "unverified"),
            "strut_height_m": qv(0.30, "tuned"),
            "bump_stop_n_m": qv(150000.0, "tuned"),
            "load_sensitivity_ref_n": qv(3500.0, "tuned"),
            "drivetrain_efficiency": qv(0.90, "unverified"),
            "shift_time_s": qv(0.25, "tuned"),
            "wheel_inertia_factor": qv(0.75, "unverified"),
            "brake_torque_front_nm": qv(2600.0, "tuned"),
            "brake_torque_rear_nm": qv(1300.0, "tuned"),
            "handbrake_torque_nm": qv(2500.0, "tuned"),
            "frontal_area_factor": qv(0.85, "unverified"),
            "collision_clearance_m": qv(0.12, "tuned"),
        },
    )

    dump(
        DATA / "slots.json",
        {
            "schema_version": 1,
            "slots": [
                {
                    "id": "platform",
                    "index": 1,
                    "name": "底盘平台",
                    "mount": "",
                    "enabled": True,
                    "camera": {"yaw_deg": 35, "pitch_deg": 18, "distance": 6.2, "target_y": 0.45},
                },
                {
                    "id": "engine",
                    "index": 2,
                    "name": "发动机",
                    "mount": "mount_engine",
                    "enabled": True,
                    "camera": {"yaw_deg": 20, "pitch_deg": 12, "distance": 3.4, "target_y": 0.55, "target_z": -1.1},
                },
                {
                    "id": "tires",
                    "index": 3,
                    "name": "轮胎",
                    "mount": "mount_hub_fl",
                    "enabled": True,
                    "camera": {"yaw_deg": -80, "pitch_deg": 16, "distance": 2.2, "target_x": -0.85, "target_y": 0.12, "target_z": -1.25},
                },
                {
                    "id": "suspension",
                    "index": 4,
                    "name": "悬挂",
                    "mount": "mount_strut_fl",
                    "enabled": True,
                    "camera": {"yaw_deg": -55, "pitch_deg": 18, "distance": 2.45, "target_x": -0.85, "target_y": 0.22, "target_z": -1.2},
                },
                {
                    "id": "body",
                    "index": 5,
                    "name": "车身",
                    "mount": "mount_shell",
                    "enabled": True,
                    "camera": {"yaw_deg": -40, "pitch_deg": 22, "distance": 6.5, "target_y": 0.5},
                },
            ],
        },
    )

    dump(
        DATA / "surfaces.json",
        {
            "schema_version": 1,
            "surfaces": {
                "asphalt": {"kp": 0.10, "ap": 0.14, "C": 1.35, "rr_mult": 1.0, "q": "tuned"},
                "gravel": {"kp": 0.22, "ap": 0.25, "C": 1.15, "rr_mult": 2.5, "q": "tuned"},
                "dirt": {"kp": 0.20, "ap": 0.22, "C": 1.20, "rr_mult": 4.0, "q": "tuned"},
            },
        },
    )

    dump(
        DATA / "maps.json",
        {
            "schema_version": 1,
            "maps": [
                {
                    "id": "map_straight",
                    "display_name": "直线加速场",
                    "scene": "res://scenes/maps/map_straight.tscn",
                    "look": "黄昏机场",
                    "length_m": 3500,
                    "width_m": 16,
                    "timing_m": 3000,
                    "quarter_m": 402.34,
                    "spawn": {"x": 0, "y": 0, "z": 0, "yaw_deg": 0},
                },
                {
                    "id": "map_corner",
                    "display_name": "弯道测试场",
                    "scene": "res://scenes/maps/map_corner.tscn",
                    "look": "白天丘陵",
                    "width_m": 12,
                    "centerline_m": 1508,
                    "spawn": {"x": 0, "y": 0, "z": 0, "yaw_deg": 0},
                },
                {
                    "id": "map_mixed",
                    "display_name": "混合路面场",
                    "scene": "res://scenes/maps/map_mixed.tscn",
                    "look": "采石场",
                    "spawn": {"x": -7, "y": 0, "z": 6, "yaw_deg": 0},
                    "zones": [
                        {"id": 1, "name": "对比直道", "spawn": {"x": -7, "z": 6}, "spawn_b": {"x": 7, "z": 6}},
                        {"id": 2, "name": "定圆", "spawn": {"x": -40, "z": -520}},
                        {"id": 3, "name": "颠簸道", "spawn": {"x": 35, "z": 90}},
                    ],
                },
            ],
        },
    )

    dump(
        DATA / "ui_strings.json",
        {
            "app_title": "改装试驾",
            "about_title": "关于本游戏",
            "about_body": "第一版是有物理依据的近似：尺寸、质量、功率、扭矩、齿比尽量用真实公开规格，受力用国际单位和公开公式计算。轮胎、悬挂几何和空气动力做了简化；没有可靠来源的数值在界面标为“估计”。这不是 1:1 仿真。",
            "slot_platform": "底盘平台",
            "slot_engine": "发动机",
            "slot_tires": "轮胎",
            "slot_suspension": "悬挂",
            "slot_body": "车身",
            "install": "安装",
            "preview": "预览",
            "select_map": "选择地图试车",
            "restore_stock": "恢复原厂",
            "set_compare": "设为对比",
            "stage": "阶段",
            "stage_0": "原厂",
            "stage_1": "街道",
            "stage_2": "赛道日",
            "stage_3": "赛车",
            "curb_mass": "整备质量",
            "mass_with_driver": "含驾驶员质量",
            "power": "功率",
            "torque": "扭矩",
            "front_rear": "前/后",
            "pwr_weight": "功重比",
            "grip": "抓地系数",
            "downforce": "下压力",
            "delta_vs_compare": "与对比配置差值",
            "estimate": "估计",
            "cross_engine": "跨平台换装：适配件质量未计入",
            "map_select_title": "选择测试图",
            "start_drive": "开始试车",
            "back_garage": "返回车库",
            "continue": "继续",
            "change_map": "换地图",
            "pause": "暂停",
            "results": "成绩对比",
            "untested": "未测试",
            "current_build": "当前配置",
            "compare_build": "对比配置",
            "delta": "差值",
            "delta_ab": "差值 A − B",
            "config_a": "配置 A",
            "config_b": "配置 B",
            "config_a_current": "配置 A（当前）",
            "config_b_compare": "配置 B（对比）",
            "this_run": "本次",
            "best_run": "最佳",
            "time_0_100_asphalt": "沥青 0–100 km/h",
            "time_0_100_gravel": "碎石 0–100 km/h",
            "brake_100_0_asphalt": "沥青 100–0 km/h",
            "brake_100_0_gravel": "碎石 100–0 km/h",
            "assist_off": "辅助关",
            "abs": "ABS",
            "tcs": "TCS",
            "off_track": "出界",
            "invalid": "本趟作废",
            "reset_hint": "按 R 重置",
            "rollover_hint": "车辆翻覆。按 R 重置",
            "data_error": "数据校验失败，禁止试车",
            "speed": "车速",
            "gear": "挡位",
            "map": "地图",
            "build": "配置",
            "best": "最佳",
            "lap": "圈速",
            "time_0_100": "0–100 km/h",
            "time_0_60": "0–60 mph",
            "time_quarter": "0–402.34 m",
            "trap_speed": "末速",
            "vmax": "最高车速",
            "brake_100_0": "100–0 km/h",
            "lat_g": "最高侧向加速度",
            "hud_rpm": "转速",
            "camera_chase": "第三人称",
            "camera_hood": "第一人称",
            "ok": "确定",
            "mass_kg": "kg",
            "power_kw": "kW",
            "torque_nm": "N·m",
            "unit_kmh": "km/h",
            "unit_s": "s",
            "unit_m": "m",
            "unit_g": "g",
            "build_summary": "配置摘要",
            "quality_official": "官方",
            "quality_third_party": "第三方",
            "quality_derived": "换算",
            "quality_unverified": "估计",
            "quality_tuned": "标定",
        },
    )

    platforms = [
        part(
            "pf_fwd_hatch",
            "platform",
            0,
            "前驱两厢 2.0",
            "res://assets/models/platform/pf_fwd_hatch.glb",
            {
                "mass_curb_kg": qv(1330, "official", "SRC-F-OFF"),
                "front_axle_share": qv(0.597, "official", "SRC-F-OFF"),
                "wheelbase_m": qv(2.736, "official", "SRC-F-OFF"),
                "track_front_m": qv(1.537, "official", "SRC-F-OFF"),
                "track_rear_m": qv(1.565, "official", "SRC-F-OFF"),
                "length_m": qv(4.547, "official", "SRC-F-OFF"),
                "width_m": qv(1.801, "official", "SRC-F-OFF"),
                "height_m": qv(1.415, "official", "SRC-F-OFF"),
                "cd": qv(0.30, "third_party", "SRC-F-AERO"),
                "frontal_area_m2": qv(2.17, "derived", "SRC-F-OFF"),
                "brake_disc_front_mm": qv(282, "official", "SRC-F-OFF"),
                "brake_disc_rear_mm": qv(259, "official", "SRC-F-OFF"),
                "turn_radius_m": qv(5.81, "derived", "SRC-F-OFF"),
                "steer_max_deg": qv(32.2, "derived", "SRC-F-OFF"),
                "drive_front": qv(1.0, "official", "SRC-F-OFF"),
                "drive_rear": qv(0.0, "official", "SRC-F-OFF"),
                "com_height_m": qv(0.53, "unverified"),
                "arb_front_n_m": qv(14000.0, "tuned"),
                "arb_rear_n_m": qv(12000.0, "tuned"),
                "shell_model": "res://assets/models/shell/sh_fwd_hatch.glb",
                "engine_local": {"x": 0.0, "y": 0.18, "z": -1.28},
                "stock": {
                    "engine": "en_na20",
                    "tires": "ti_allseason",
                    "suspension": "su_stock",
                    "body": "bo_stock",
                },
            },
        ),
        part(
            "pf_rwd_coupe",
            "platform",
            0,
            "后驱双门 2.4",
            "res://assets/models/platform/pf_rwd_coupe.glb",
            {
                "mass_curb_kg": qv(1285, "official", "SRC-R-OFF"),
                "front_axle_share": qv(0.53, "official", "SRC-R-OFF"),
                "wheelbase_m": qv(2.575, "official", "SRC-R-OFF"),
                "track_front_m": qv(1.520, "official", "SRC-R-OFF"),
                "track_rear_m": qv(1.550, "official", "SRC-R-OFF"),
                "length_m": qv(4.265, "official", "SRC-R-OFF"),
                "width_m": qv(1.775, "official", "SRC-R-OFF"),
                "height_m": qv(1.310, "official", "SRC-R-OFF"),
                "cd": qv(0.276, "official", "SRC-R-OFF"),
                "frontal_area_m2": qv(1.98, "derived", "SRC-R-OFF"),
                "brake_disc_front_mm": qv(294, "official", "SRC-R-OFF"),
                "brake_disc_rear_mm": qv(290, "official", "SRC-R-OFF"),
                "turn_radius_m": qv(5.4, "official", "SRC-R-OFF"),
                "steer_max_deg": qv(32.9, "derived", "SRC-R-OFF"),
                "drive_front": qv(0.0, "official", "SRC-R-OFF"),
                "drive_rear": qv(1.0, "official", "SRC-R-OFF"),
                "com_height_m": qv(0.46, "unverified"),
                "arb_front_n_m": qv(16000.0, "tuned"),
                "arb_rear_n_m": qv(7000.0, "tuned"),
                "shell_model": "res://assets/models/shell/sh_rwd_coupe.glb",
                "engine_local": {"x": 0.0, "y": 0.16, "z": -1.15},
                "stock": {
                    "engine": "en_na24",
                    "tires": "ti_summer",
                    "suspension": "su_stock",
                    "body": "bo_stock",
                },
            },
        ),
        part(
            "pf_awd_hatch",
            "platform",
            0,
            "四驱两厢 1.6T",
            "res://assets/models/platform/pf_awd_hatch.glb",
            {
                "mass_curb_kg": qv(1475, "official", "SRC-A-OFF"),
                "front_axle_share": qv(0.59, "unverified"),
                "wheelbase_m": qv(2.639, "official", "SRC-A-OFF"),
                "track_front_m": qv(1.590, "official", "SRC-A-OFF"),
                "track_rear_m": qv(1.590, "official", "SRC-A-OFF"),
                "length_m": qv(4.409, "official", "SRC-A-OFF"),
                "width_m": qv(1.849, "official", "SRC-A-OFF"),
                "height_m": qv(1.453, "official", "SRC-A-OFF"),
                "cd": qv(0.35, "official", "SRC-A-OFF"),
                "frontal_area_m2": qv(2.28, "derived", "SRC-A-OFF"),
                "brake_disc_front_mm": qv(356, "official", "SRC-A-OFF"),
                "brake_disc_rear_mm": qv(297, "official", "SRC-A-OFF"),
                "turn_radius_m": qv(5.50, "derived", "SRC-A-OFF"),
                "steer_max_deg": qv(33.2, "derived", "SRC-A-OFF"),
                "drive_front": qv(0.60, "official", "SRC-A-OFF"),
                "drive_rear": qv(0.40, "official", "SRC-A-OFF"),
                "com_height_m": qv(0.53, "unverified"),
                "arb_front_n_m": qv(16000.0, "tuned"),
                "arb_rear_n_m": qv(12000.0, "tuned"),
                "shell_model": "res://assets/models/shell/sh_awd_hatch.glb",
                "engine_local": {"x": 0.0, "y": 0.18, "z": -1.22},
                "stock": {
                    "engine": "en_t16",
                    "tires": "ti_summer",
                    "suspension": "su_stock",
                    "body": "bo_stock",
                },
            },
        ),
    ]
    cabin = {
        "pf_fwd_hatch": {"cam": (-0.36, 0.86, 0.05), "steer": (-0.36, 0.53, -0.45), "tail_z": 0.62},
        "pf_rwd_coupe": {"cam": (-0.36, 0.77, 0.10), "steer": (-0.36, 0.44, -0.40), "tail_z": 0.56},
        "pf_awd_hatch": {"cam": (-0.36, 0.89, 0.05), "steer": (-0.36, 0.56, -0.45), "tail_z": 0.64},
    }
    for p in platforms:
        cab = cabin[p["id"]]
        p["spec"]["visual_mounts"] = make_visual_mounts(p["spec"], cab["cam"], cab["steer"], cab["tail_z"])
        dump(DATA / "parts" / "platform" / f"{p['id']}.json", p)

    engines = [
        part(
            "en_na20",
            "engine",
            0,
            "2.0 升自然吸气发动机",
            "res://assets/models/engine/en_na20.glb",
            {
                "mass_kg": qv(150, "unverified"),
                "peak_power_kw": qv(117.8, "official", "SRC-F-OFF", at_rpm=6500),
                "peak_torque_nm": qv(187.1, "official", "SRC-F-OFF", at_rpm=4200),
                "torque_curve": qv(
                    [
                        [800, 120],
                        [1500, 150],
                        [2500, 170],
                        [3500, 183],
                        [4200, 187.1],
                        [5000, 185],
                        [5800, 180],
                        [6500, 173.1],
                        [6800, 165],
                    ],
                    "unverified",
                ),
                "redline_rpm": qv(6800, "official", "SRC-F-OFF"),
                "inertia_kg_m2": qv(0.14, "unverified"),
                "idle_rpm": qv(750, "tuned"),
                "launch_rpm": qv(2800, "tuned"),
                "drag_a_nm": qv(14.0, "tuned"),
                "drag_b_nm_per_rpm": qv(0.004, "tuned"),
                "speed_limit_kmh": qv(0.0, "unverified"),
                "transmission_ref": "tr_na20_6",
            },
            mount="mount_engine",
        ),
        part(
            "en_na24",
            "engine",
            0,
            "2.4 升自然吸气发动机",
            "res://assets/models/engine/en_na24.glb",
            {
                "mass_kg": qv(195, "unverified"),
                "peak_power_kw": qv(170.0, "official", "SRC-R-OFF", at_rpm=7000),
                "peak_torque_nm": qv(249.5, "official", "SRC-R-OFF", at_rpm=3700),
                "torque_curve": qv(
                    [
                        [800, 150],
                        [1500, 195],
                        [2500, 230],
                        [3200, 247],
                        [3700, 249.5],
                        [4500, 242],
                        [5500, 243],
                        [6300, 240],
                        [7000, 231.9],
                        [7500, 215],
                    ],
                    "unverified",
                ),
                "redline_rpm": qv(7500, "third_party", "SRC-R-TEST"),
                "inertia_kg_m2": qv(0.16, "unverified"),
                "idle_rpm": qv(750, "tuned"),
                "launch_rpm": qv(4000, "tuned"),
                "drag_a_nm": qv(16.0, "tuned"),
                "drag_b_nm_per_rpm": qv(0.005, "tuned"),
                "speed_limit_kmh": qv(225.0, "official", "SRC-R-OFF"),
                "transmission_ref": "tr_na24_6",
            },
            mount="mount_engine",
        ),
        part(
            "en_t16",
            "engine",
            0,
            "1.6 升涡轮发动机",
            "res://assets/models/engine/en_t16.glb",
            {
                "mass_kg": qv(175, "unverified"),
                "peak_power_kw": qv(223.7, "official", "SRC-A-OFF", at_rpm=6500),
                "peak_torque_nm": qv(370.1, "official", "SRC-A-OFF", at_rpm=3000),
                "torque_curve": qv(
                    [
                        [800, 110],
                        [1500, 190],
                        [2200, 290],
                        [3000, 370.1],
                        [5500, 370.1],
                        [6000, 350],
                        [6500, 328.6],
                        [7200, 285],
                    ],
                    "unverified",
                ),
                "redline_rpm": qv(7200, "official", "SRC-A-OFF"),
                "inertia_kg_m2": qv(0.15, "unverified"),
                "idle_rpm": qv(850, "tuned"),
                "launch_rpm": qv(3800, "tuned"),
                "drag_a_nm": qv(14.0, "tuned"),
                "drag_b_nm_per_rpm": qv(0.005, "tuned"),
                "speed_limit_kmh": qv(230.0, "official", "SRC-A-OFF"),
                "transmission_ref": "tr_t16_6",
            },
            mount="mount_engine",
        ),
    ]
    for e in engines:
        dump(DATA / "parts" / "engine" / f"{e['id']}.json", e)

    dump(
        DATA / "transmissions" / "tr_na20_6.json",
        {
            "schema_version": 1,
            "id": "tr_na20_6",
            "gears": qv([3.643, 2.080, 1.361, 1.024, 0.830, 0.686], "official", "SRC-F-OFF"),
            "reverse": qv(3.673, "official", "SRC-F-OFF"),
            "final_drive": qv([4.105, 4.105, 4.105, 4.105, 4.105, 4.105], "official", "SRC-F-OFF"),
            "final_drive_reverse": qv(4.105, "official", "SRC-F-OFF"),
        },
    )
    dump(
        DATA / "transmissions" / "tr_na24_6.json",
        {
            "schema_version": 1,
            "id": "tr_na24_6",
            "gears": qv([3.626, 2.189, 1.541, 1.213, 1.000, 0.767], "official", "SRC-R-OFF"),
            "reverse": qv(3.438, "official", "SRC-R-OFF"),
            "final_drive": qv([4.100, 4.100, 4.100, 4.100, 4.100, 4.100], "official", "SRC-R-OFF"),
            "final_drive_reverse": qv(4.100, "official", "SRC-R-OFF"),
        },
    )
    dump(
        DATA / "transmissions" / "tr_t16_6.json",
        {
            "schema_version": 1,
            "id": "tr_t16_6",
            "gears": qv([3.538, 2.238, 1.535, 1.162, 1.081, 0.902], "official", "SRC-A-OFF"),
            "reverse": qv(3.831, "official", "SRC-A-OFF"),
            "final_drive": qv([4.058, 4.058, 4.058, 4.058, 3.450, 3.450], "official", "SRC-A-OFF"),
            "final_drive_reverse": qv(3.450, "official", "SRC-A-OFF"),
        },
    )

    def tire(pid, name, tier, mu_a, mu_g, mu_d, crr, mass_q, mass_src, models, sizes):
        return part(
            pid,
            "tires",
            tier,
            name,
            models["default"],
            {
                "mass_kg": qv(10.4 if pid != "ti_semislick" else 10.9, mass_q, mass_src),
                "mu_asphalt": qv(mu_a, "tuned"),
                "mu_gravel": qv(mu_g, "tuned"),
                "mu_dirt": qv(mu_d, "tuned"),
                "rolling_resistance": qv(crr, "tuned"),
                "models_by_platform": models,
                "size_by_platform": sizes,
                "rim_model": "res://assets/models/rims/rim_18.glb",
            },
            mount="mount_hub_fl",
        )

    sizes_235 = {
        "pf_fwd_hatch": "235/40R18",
        "pf_rwd_coupe": "235/40R18",
        "pf_awd_hatch": "235/40R18",
    }
    sizes_mixed = {
        "pf_fwd_hatch": "235/40R18",
        "pf_rwd_coupe": "215/40R18",
        "pf_awd_hatch": "235/40R18",
    }
    tires = [
        tire(
            "ti_allseason",
            "全季街胎",
            0,
            0.98,
            0.58,
            0.52,
            0.009,
            "third_party",
            "SRC-T-MASS",
            {
                "default": "res://assets/models/tires/ti_allseason_w235.glb",
                "pf_fwd_hatch": "res://assets/models/tires/ti_allseason_w235.glb",
                "pf_rwd_coupe": "res://assets/models/tires/ti_allseason_w215.glb",
                "pf_awd_hatch": "res://assets/models/tires/ti_allseason_w235.glb",
            },
            sizes_mixed,
        ),
        tire(
            "ti_summer",
            "高性能夏季胎",
            1,
            1.10,
            0.52,
            0.45,
            0.010,
            "unverified",
            None,
            {
                "default": "res://assets/models/tires/ti_summer_w235.glb",
                "pf_fwd_hatch": "res://assets/models/tires/ti_summer_w235.glb",
                "pf_rwd_coupe": "res://assets/models/tires/ti_summer_w215.glb",
                "pf_awd_hatch": "res://assets/models/tires/ti_summer_w235.glb",
            },
            sizes_mixed,
        ),
        tire(
            "ti_semislick",
            "200 磨耗级半热熔",
            2,
            1.28,
            0.46,
            0.38,
            0.012,
            "third_party",
            "SRC-T-MASS",
            {
                "default": "res://assets/models/tires/ti_semislick_w235.glb",
                "pf_fwd_hatch": "res://assets/models/tires/ti_semislick_w235.glb",
                "pf_rwd_coupe": "res://assets/models/tires/ti_semislick_w235.glb",
                "pf_awd_hatch": "res://assets/models/tires/ti_semislick_w235.glb",
            },
            sizes_235,
        ),
    ]
    # allseason mass 10.4 is for 235; keep as design. summer 10.4 unverified. semislick 10.9.
    for t in tires:
        dump(DATA / "parts" / "tires" / f"{t['id']}.json", t)

    k_table = {
        "su_stock": {
            "pf_fwd_hatch": [29.4, 21.0],
            "pf_rwd_coupe": [25.2, 23.7],
            "pf_awd_hatch": [32.2, 23.7],
        },
        "su_street": {
            "pf_fwd_hatch": [57.2, 32.4],
            "pf_rwd_coupe": [49.0, 36.5],
            "pf_awd_hatch": [62.7, 36.6],
        },
        "su_track": {
            "pf_fwd_hatch": [102.7, 49.8],
            "pf_rwd_coupe": [88.1, 56.1],
            "pf_awd_hatch": [112.6, 56.2],
        },
    }
    susps = [
        (
            "su_stock",
            "原厂悬挂",
            0,
            0.25,
            0.40,
            0.0,
            0.080,
            "res://assets/models/suspension/su_stock.glb",
        ),
        (
            "su_street",
            "街道绞牙",
            1,
            0.45,
            0.48,
            0.027,
            0.065,
            "res://assets/models/suspension/su_street.glb",
        ),
        (
            "su_track",
            "赛道绞牙",
            2,
            0.50,
            0.65,
            0.040,
            0.055,
            "res://assets/models/suspension/su_track.glb",
        ),
    ]
    for sid, name, tier, zc, zr, drop, travel, model in susps:
        spec = {
            "mass_delta_kg": qv(0.0, "unverified"),
            "zeta_bump": qv(zc, "unverified"),
            "zeta_rebound": qv(zr, "unverified"),
            "drop_m": qv(drop, "derived" if sid == "su_street" else ("tuned" if drop == 0 else "unverified"), "SRC-R-SPRING" if sid == "su_street" else None),
            "travel_remain_m": qv(travel, "unverified"),
            "k_wheel_kn_m": {},
        }
        for pf, kr in k_table[sid].items():
            spec["k_wheel_kn_m"][pf] = {
                "front": qv(kr[0], "derived", "SRC-R-SPRING"),
                "rear": qv(kr[1], "derived", "SRC-R-SPRING"),
            }
        dump(
            DATA / "parts" / "suspension" / f"{sid}.json",
            part(sid, "suspension", tier, name, model, spec, mount="mount_strut_fl"),
        )

    dump(
        DATA / "parts" / "body" / "bo_stock.json",
        part(
            "bo_stock",
            "body",
            0,
            "原厂车身",
            "res://assets/models/body/bo_light_panel.glb",
            {
                "mass_delta_kg": qv(0.0, "official", "SRC-R-OFF"),
                "show_rear_seats": True,
                "show_light_panel": False,
                "show_aero": False,
            },
            mount="mount_shell",
        ),
    )
    dump(
        DATA / "parts" / "body" / "bo_light.json",
        part(
            "bo_light",
            "body",
            1,
            "街道轻量化",
            "res://assets/models/body/bo_light_panel.glb",
            {
                "mass_delta_kg": qv(-36.0, "third_party", "SRC-R-WEIGHT"),
                "show_rear_seats": False,
                "show_light_panel": True,
                "show_aero": False,
            },
            mount="mount_shell",
            effects=[{"target": "mass.delta_kg", "op": "add", "v": -36.0, "q": "third_party", "src": "SRC-R-WEIGHT"}],
        ),
    )
    dump(
        DATA / "parts" / "body" / "bo_aero.json",
        part(
            "bo_aero",
            "body",
            2,
            "赛道空力套件",
            "res://assets/models/body/bo_light_panel.glb",
            {
                "mass_delta_kg": qv(-24.0, "unverified"),
                "show_rear_seats": False,
                "show_light_panel": True,
                "show_aero": True,
                "splitter_model": "res://assets/models/aero/aero_splitter.glb",
                "wing_model": "res://assets/models/aero/aero_wing.glb",
            },
            mount="mount_shell",
            effects=[
                {"target": "mass.delta_kg", "op": "add", "v": -24.0, "q": "unverified", "src": None},
                {"target": "aero.cd_a_m2", "op": "add", "v": 0.11, "q": "derived", "src": "SRC-R-AERO"},
                {"target": "aero.cl_a_m2", "op": "add", "v": 0.82, "q": "derived", "src": "SRC-R-AERO"},
                {"target": "aero.cl_front_share", "op": "set", "v": 0.42, "q": "derived", "src": "SRC-R-AERO"},
            ],
        ),
    )

    dump(
        ROOT / "art_src" / "blender" / "manifest.json",
        {
            "schema_version": 1,
            "models": [
                {"id": "pf_fwd_hatch", "kind": "platform", "mode": "generated", "out": "assets/models/platform/pf_fwd_hatch.glb"},
                {"id": "pf_rwd_coupe", "kind": "platform", "mode": "generated", "out": "assets/models/platform/pf_rwd_coupe.glb"},
                {"id": "pf_awd_hatch", "kind": "platform", "mode": "generated", "out": "assets/models/platform/pf_awd_hatch.glb"},
                {"id": "sh_fwd_hatch", "kind": "shell", "mode": "generated", "out": "assets/models/shell/sh_fwd_hatch.glb", "platform": "pf_fwd_hatch"},
                {"id": "sh_rwd_coupe", "kind": "shell", "mode": "generated", "out": "assets/models/shell/sh_rwd_coupe.glb", "platform": "pf_rwd_coupe"},
                {"id": "sh_awd_hatch", "kind": "shell", "mode": "generated", "out": "assets/models/shell/sh_awd_hatch.glb", "platform": "pf_awd_hatch"},
                {"id": "en_na20", "kind": "engine", "mode": "generated", "out": "assets/models/engine/en_na20.glb"},
                {"id": "en_na24", "kind": "engine", "mode": "generated", "out": "assets/models/engine/en_na24.glb"},
                {"id": "en_t16", "kind": "engine", "mode": "generated", "out": "assets/models/engine/en_t16.glb"},
                {"id": "ti_allseason_w235", "kind": "tire", "mode": "generated", "out": "assets/models/tires/ti_allseason_w235.glb", "width_mm": 235, "pattern": "allseason"},
                {"id": "ti_allseason_w215", "kind": "tire", "mode": "generated", "out": "assets/models/tires/ti_allseason_w215.glb", "width_mm": 215, "pattern": "allseason"},
                {"id": "ti_summer_w235", "kind": "tire", "mode": "generated", "out": "assets/models/tires/ti_summer_w235.glb", "width_mm": 235, "pattern": "summer"},
                {"id": "ti_summer_w215", "kind": "tire", "mode": "generated", "out": "assets/models/tires/ti_summer_w215.glb", "width_mm": 215, "pattern": "summer"},
                {"id": "ti_semislick_w235", "kind": "tire", "mode": "generated", "out": "assets/models/tires/ti_semislick_w235.glb", "width_mm": 235, "pattern": "semislick"},
                {"id": "rim_18", "kind": "rim", "mode": "generated", "out": "assets/models/rims/rim_18.glb"},
                {"id": "su_stock", "kind": "suspension", "mode": "generated", "out": "assets/models/suspension/su_stock.glb", "coil": [0.42, 0.42, 0.44]},
                {"id": "su_street", "kind": "suspension", "mode": "generated", "out": "assets/models/suspension/su_street.glb", "coil": [0.85, 0.75, 0.12]},
                {"id": "su_track", "kind": "suspension", "mode": "generated", "out": "assets/models/suspension/su_track.glb", "coil": [0.78, 0.12, 0.12]},
                {"id": "bo_light_panel", "kind": "panel", "mode": "generated", "out": "assets/models/body/bo_light_panel.glb"},
                {"id": "aero_splitter", "kind": "splitter", "mode": "generated", "out": "assets/models/aero/aero_splitter.glb"},
                {"id": "aero_wing", "kind": "wing", "mode": "generated", "out": "assets/models/aero/aero_wing.glb"},
                {"id": "steering_plain", "kind": "steering", "mode": "generated", "out": "assets/models/steering/steering_plain.glb"},
                {"id": "garage_room", "kind": "garage", "mode": "generated", "out": "assets/models/props/garage_room.glb"},
                {"id": "cone", "kind": "cone", "mode": "generated", "out": "assets/models/props/cone.glb"},
                {"id": "barrier", "kind": "barrier", "mode": "generated", "out": "assets/models/props/barrier.glb"},
                {"id": "distance_board", "kind": "board", "mode": "generated", "out": "assets/models/props/distance_board.glb"},
            ],
        },
    )

    print("wrote data files")


if __name__ == "__main__":
    main()
