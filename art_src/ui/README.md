# UI 矢量源文件

最小版本的界面图标用 **Inkscape** 兼容的 SVG 绘制（无标识、无品牌）。Godot 4 直接导入 SVG。总表见 `art_src/README.md`。

若本机有 Inkscape，可用：

```bash
inkscape art_src/ui/slot_engine.svg --export-type=png --export-filename=assets/ui/slot_engine.png
```

本仓库默认让 Godot 栅格化 SVG，不必预导出 PNG。
