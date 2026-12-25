# 改装试驾

桌面端汽车改装与试驾游戏。最小可玩版本：五个槽位换件、三张测试图、第三人称 / 第一人称驾驶。换件会改变物理。

设计见 `docs/design.md`。仓库内不出现品牌、车型名或标识。

## 运行

需要 [Godot 4.8](https://godotengine.org/)（GL Compatibility + Jolt）。

```bash
godot --path .
```

操作：

- 车库：左键环绕、滚轮缩放、`1`–`5` 选槽、点「安装」、`X` 透视
- 试车：`WASD` 或方向键、`空格` 手刹、`C` 视角、`B` 切换对比配置、`R` 重置、`T` 辅助、`Esc` 暂停
- 混合路面场：`1`–`3` 选区域

界面为简体中文，字体为随仓库附带的 Noto Sans SC（SIL OFL）。

## 生成模型（可选）

运行游戏不需要 Blender。若要重新导出 GLB：

```bash
blender --background --factory-startup --python-exit-code 1 \
        --python art_src/blender/scripts/build_all.py
godot --headless --path . --import
```

## 自动验收

```bash
godot --headless --fixed-fps 120 --path . res://tests/acceptance.tscn
```

无标识扫描（词表不进仓库）：

```bash
python3 art_src/blender/scripts/scan_glb.py --denylist /path/to/denylist.txt
```

## 截图

```bash
godot --path . res://tests/screenshot.tscn
```

图片写到 `user://shots/`。
