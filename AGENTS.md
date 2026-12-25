# 改装试驾 MVP（实现分支）

给下一个代理。**不要合并。不要发布。不要购买素材。** 仓库、提交信息和截图里不要出现品牌名、车型名或标志。

对用户用**中文**。代码、数据和 UI 字符串已按设计用中文。

## 目标与范围

按 `docs/design.md` 1.3 节实现最小可玩改装/试驾。决策见 `docs/continuation-decisions.md`（与本文冲突时以决策为准；与设计冲突时以设计为准，决策第 9 节偏差除外）。

- 引擎：Godot **4.8.stable** + GDScript + **Jolt** + Compatibility + 物理 **120 Hz** + 插值
- 模型：Blender 5.2.6 LTS → GLB（`+Y` forward，`export_yup=True`）。Godot −Z 向前、+X 右、+Y 上
- 桌面键鼠、中文 UI、真实量级数据、**无商标/车型名**
- 五槽车库、三张图、第三人称与第一人称。零件必须按设计公式改物理
- **不做**决策文档第 10 节：音效、贴图、雨天、手柄、AI 对手、新图新车新零件、Godot MCP、改物理公式或赛道中心线

设计 PR（也不要合并，除非用户要求）：https://github.com/Aneuuu/customcar/pull/1  
实现 PR：https://github.com/Aneuuu/customcar/pull/2  
实现分支：`cursor/car-mod-game-mvp-b0e8`，叠在设计 PR #1 上，base `cursor/car-mod-game-design-989b`。

## 怎么运行

Godot 在 PATH 上（也可 `/tmp/tools/Godot_v4.8-stable_linux.x86_64`）。Blender：`/tmp/tools/blender-5.2.6-linux-x64`。

```bash
cd /agent/repos/customcar
godot --headless --path . --import          # .godot 缺失时先导入
godot --path .                              # 玩
godot --headless --fixed-fps 120 --path . res://tests/acceptance.tscn
# LOOK 必须有显示器，headless 会 SKIP（SKIP 不算通过）
DISPLAY=:1 godot --fixed-fps 120 --path . --resolution 1920x1080 res://tests/acceptance.tscn -- --only LOOK
# A20 需要仓库外词表；没有则只能写未验证
CUSTOMCAR_DENYLIST=/tmp/customcar_denylist.txt \
  godot --headless --fixed-fps 120 --path . res://tests/acceptance.tscn -- --denylist /tmp/customcar_denylist.txt
```

`Makefile`：`import` `accept` `run` `shots` `models` `data`。

操作：车库 LMB 环绕 / 滚轮缩放，`1`–`5` 槽位，安装，`X` 透视。试车：WASD、空格手刹、`C` 相机、`B` A/B、`R` 重置、`T` 辅助、Esc 暂停。混合图 `1`–`3` 区域。

## 最终提交与 S1–S8

代码验收提交：**`e0adafe`**（S8 文档提交在其后，不改游戏）。不要从 main 重做，不要改设计分支覆盖实现。

| 步 | 提交 | 内容 |
|---|---|---|
| 决策 | `b13667e` | `docs/continuation-decisions.md` |
| S1 | `412d124` | 三张图 y=0 碰撞地面、弯道沥青朝上、圆环宽度、出生点 |
| S2 | `01ef352` | 空心座舱、`cam_driver`、方向盘转轴 |
| S3 | `d0276af` | 三张图天空/光照/标线/远景 |
| S4 | `9e3cae2` | A8-load、A18 全部 14 个安装点 |
| S5 | `a5a3d73` | 成绩按配置、暂停、HUD、车库透视与车高 |
| S6 | `118dbca` | A20 整词扫描；词表不进仓库 |
| S7 | `dc0fb84` | 扩大地面、轮胎花纹、弹簧颜色、保存车库机位 |
| S7 补 | `e0adafe` | `TestSession.best_lap` 只读别名，A16 能读圈速 |
| S8 | 本文档 | 干净导入后的实测记录 |

## S8 全量验收（真实跑过）

在 **`e0adafe`** 上删除 `.godot`、`--import`，然后：

1. **无头全量**（`--denylist /tmp/customcar_denylist.txt`）：**75 通过，0 失败，LOOK SKIP，退出码 0**
2. **有显示器 LOOK-only**（`DISPLAY=:1`，1920×1080）：**15 通过，0 失败，退出码 0**

跳过不算通过。LOOK 无头会 SKIP，所以 LOOK 以有显示器那次为准。

有显示器一次跑完全套时，A16 曾因缺少 `best_lap` 报脚本错（0.00/0.00）；STEER 与 FLOW-abs 在未聚焦窗口下 dx=0 / grav100=false。修好别名后，无头复跑 A16/STEER/FLOW 均通过。不以那次失败的有显示器全量当作最终结果。

### A1–A20 / STEER / MAP / CAM / VIEW / LOOK / FLOW

| 项 | 结果 | 实测 |
|---|---|---|
| A1a/A1b | 通过 | 数据有效；official 缺 src 会报 |
| A2 | 通过 | 前驱 1330 / 0.5970；后驱 1285 / 0.5300；四驱 1475 / 0.5900 |
| A3 | 通过 | Fz≈mg，v&lt;0.002 |
| A4 | 通过 | 后驱 6.300（want 6.170）；四驱 5.017（4.890）；前驱 8.942（8.780） |
| A5 | 通过 | stock=9.517 turbo=6.833 |
| A6 | 通过 | as=40.0 su=35.7 ss=31.2 |
| A7 | 通过 | stock=1.48° track=0.66° |
| A8-mass | 通过 | d=36.00 |
| A8-formula | 通过 | F=992.1 |
| A8-load | 通过 | dF=994.2 N，前轴占比 0.420，va=159.48 vz=159.49 km/h |
| A9 | 通过 | 后驱 asp=35.7 grav=74.2 |
| A10 | 通过 | allseason=66.6 semislick=83.6 |
| A11 | 通过 | rwd vmax=224.5；awd 229.5 |
| A12 | 通过 | on=35.7 off=40.3 locked=true |
| A13 | 通过 | back_speed=-7.35 rear_slower=true |
| A14 | 通过 | dt60=dt120=6.650 |
| A15 | 通过 | err=0 L=1508.135 |
| A16 | 通过 | **stock=75.29 s full=69.08 s**（与基线 99c4670 相同，快 8.2%） |
| A17 | 通过 | 40 km/h stock=2.26 track=1.52；74 km/h stock=2.26 track=4.02 |
| A18 | 通过 | 26 GLB；14 安装点最大误差 0.00 mm；转向倾角 −22°；对照 10 mm 失败；后驱外壳 H −0.5% L +0.1% |
| A19 | 通过 | 往返与坏档修复 |
| A20 | 通过 | **临时词表，216 条，零命中**。正式词表仍待所有者运行。词表在 `/tmp/customcar_denylist.txt`，未进仓库 |
| STEER-right/left | 通过 | dx=+6.37 / −6.37（无头） |
| STEER-visual | 通过 | 右转标记 x 增大，左转减小 |
| MAP-road | 通过 | tris=2020 wind+nrm |
| MAP-flat | 通过 | n=484 miss=0 worst=0 |
| MAP-ring | 通过 | miss=0 |
| MAP-bump | 通过 | lo=-0.040 hi=+0.040 |
| MAP-spawn | 通过 | 六个出生点四轮在预期路面，2 s 后 v&lt;0.05 |
| CAM-pos / CAM-roll | 通过 | 三平台 d=0、err=0° |
| CAM-keep | 通过 | 第一人称在 B/R/换图后仍为 driver |
| VIEW-road | 通过 | 正前 6.30–6.65 m，+40° 7.72–8.15 m |
| VIEW-clear | 通过 | 近点 0.36–0.48 m |
| VIEW-hood | 通过 | 9 组发动机–机盖间隙 ≥ 7.5 cm |
| LOOK-* | 通过 | 有显示器 15/15：直线天空梯度 104、标线对比 190；弯道草地 G=116；三图天空差 107/79/141；第一人称机盖 max 178/214/227 |
| FLOW-best/reload/ab/pause/abs | 通过 | −1 可被 36 覆盖；A/B 不串成绩；暂停 dt=0；asp20=false grav100=true |

A4–A7、A10、A16、A17：本轮未改物理公式。A16 与基线 75.29 / 69.08 **完全相同**。

### M1–M10（真实窗口操作）

证据在 `/opt/cursor/artifacts/s7/`（录屏）和 `/opt/cursor/artifacts/m9/`（静帧），不进仓库。

| 项 | 结果 | 说明 |
|---|---|---|
| M1 | 通过 | 环绕 360°、滚轮近/远、五槽位切机位；在左右 UI 上拖动相机不动。最远时相机会穿出车库墙（未当失败） |
| M2 | 通过 | 5×3 全部安装，卡片参数和差值会变。花纹：全季节密、夏季少、半热熔几乎光面。弹簧：灰 / 黄 / 红。车高差约 4 cm，并排能看出 |
| M3 | 通过 | 修地面后复验：三张图可区分；出铺装高速行驶 Fz 仍为数千牛，不再掉进虚空。第一次实操曾掉出地图，已修 |
| M4 | 通过 | 三台车弯道行驶、左右转、急刹、按 C；`cam_driver` 可见仪表台、方向盘、A 柱。软件渲染不据此判抖动 |
| M5 | 通过 | 三张图 HUD、F3、辅助关、中文无缺字 |
| M6 | 通过 | A/B 不同轮胎，直线 0–100 与刹车，两列成绩都在 |
| M7 | 通过 | 回车库机位与离开前一致；换胎后最佳为未测试，跑完有新成绩；换回原胎旧成绩仍在 |
| M8 | 通过 | 关进程再开，A/B 配置、最佳、视角模式一致 |
| M9 | 通过 | 9 个主模型 × 前/后/侧/顶/3/4，平直切面、无格栅标志 |
| M10 | **未验证** | 按决策不在云端做，留给真实桌面 1920×1080 ≥60 fps |

## 实现要点

- 转向：`steer>0` 为右转。`TrackGeometry.sample_at().right` 实际指向行驶方向**左侧**，不要翻转
- Godot 正面为顺时针：`(b−a)×(c−a)` 的 y 应 &lt; 0
- 每张图一个 y=0 碰撞地面；颠簸带 x∈[30,40]、z∈[−120,0] 留空。直线/弯道另有无限平面兜底，避免高速开出边界掉下去
- 第一人称：`cam_driver` × 车身插值变换，再加 **−4°** 俯角。`MODE_DRIVER`（存档 `"driver"`，旧 `MODE_HOOD` 别名仍可用）
- 天空：`ProceduralSkyMaterial`，`TONE_MAPPER_LINEAR`。LOOK 必须有显示器
- 成绩：A 永远当前、B 永远对比；最佳按地图+完整配置；&lt;0 视为空，旧存档 −1 可被新值覆盖
- 暂停：`get_tree().paused`，DriveWorld ALWAYS，子节点 PAUSABLE
- A20：拉丁整词、中文子串；命中只打位置+词表行号；退出码 0/1/2。对照试验在 `/tmp`，不提交

## 偏差（保留）

- 驾驶员质量在中轴
- A16 从 s=25 m 静止起步计时，不是飞行圈；A 与 B 起点相同，差值仍有效
- 远景和标线由代码生成，不计入 26 个 GLB
- 无音效、无手绘贴图
- 车库最远环绕会穿墙；轻量化车身外形变化很小（主要是内板）
- 遥测把草地标成 `dirt`（碰撞是同一 y=0 地面，类型由 `get_surface_at` 决定）

## 环境

- `godot --version` → 4.8.stable
- 不要打开 Godot 的 Blender 导入（`filesystem/import/blender/enabled=false`）；GLB 已预导出
- Godot MCP Native **未使用**，也不要接入
