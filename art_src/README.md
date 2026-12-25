# 美术与音频工具

最小版本按场景选用工具，不为“三个都要用”而硬做资源。所有资源无标识、无品牌，不外购。

| 资源 | 本版本 | 工具 |
|---|---|---|
| 应用图标 `icon.svg`、槽位/地图/操作图标 | 需要 | **Inkscape** 兼容 SVG（`tools/gen_ui_svg.py` 生成，源文件在 `art_src/ui/`） |
| 中文字体 | 需要 | Noto Sans SC（SIL OFL），见 `assets/fonts/` |
| 车辆与零件外观 | 需要 | **Blender** 程序化实体 PBR，无手绘贴图 |
| 车漆/花纹等绘制贴图 | 不需要 | 以后用 **Krita** |
| 栅格合成、截图修图 | 不需要 | 以后用 **GIMP** |
| 发动机/轮胎/撞击音效 | 不需要（设计 1.4） | 以后用 **jsfxr** 生成，**Audacity** 剪辑 |
| Godot 编辑器 MCP | 不使用 | [Godot MCP Native 1.0.8](https://godotengine.org/asset-library/asset/5125) 面向 Godot **4.6 编辑器**会话；本项目是 **4.8** 无头实现，运行时不需要该插件 |

界面图标由脚本写出 SVG，Godot 直接导入；有 Inkscape 时可另导出 PNG，不是运行所必需。
