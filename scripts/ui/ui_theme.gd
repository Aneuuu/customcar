class_name UiTheme
extends RefCounted

static var _font: FontFile
static var _theme: Theme


static func font() -> FontFile:
	if _font == null:
		_font = load("res://assets/fonts/NotoSansSC-Regular.otf")
	return _font


static func theme() -> Theme:
	if _theme != null:
		return _theme
	var t := Theme.new()
	t.default_font = font()
	t.default_font_size = 18
	t.set_color("font_color", "Label", Color(0.92, 0.93, 0.95))
	t.set_color("font_color", "Button", Color(0.95, 0.96, 0.97))
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.12, 0.14, 0.17, 0.94)
	sb.corner_radius_top_left = 8
	sb.corner_radius_top_right = 8
	sb.corner_radius_bottom_left = 8
	sb.corner_radius_bottom_right = 8
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	t.set_stylebox("panel", "Panel", sb)
	var btn := sb.duplicate() as StyleBoxFlat
	btn.bg_color = Color(0.22, 0.38, 0.48, 1)
	t.set_stylebox("normal", "Button", btn)
	var btn_h := btn.duplicate() as StyleBoxFlat
	btn_h.bg_color = Color(0.28, 0.5, 0.62, 1)
	t.set_stylebox("hover", "Button", btn_h)
	_theme = t
	return t


static func label(text: String, size: int = 18, color: Color = Color.WHITE) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font())
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


static func button(text: String, size: int = 18) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_override("font", font())
	b.add_theme_font_size_override("font_size", size)
	b.custom_minimum_size = Vector2(88, 36)
	return b


static func panel() -> PanelContainer:
	var p := PanelContainer.new()
	p.theme = theme()
	return p


static func texture(path: String) -> Texture2D:
	if path.is_empty() or not ResourceLoader.exists(path):
		return null
	return load(path) as Texture2D


static func icon_rect(path: String, size: float = 48.0) -> TextureRect:
	var t := TextureRect.new()
	t.texture = texture(path)
	t.custom_minimum_size = Vector2(size, size)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


static func with_icon(b: Button, path: String, width: int = 28) -> Button:
	var tex := texture(path)
	if tex:
		b.icon = tex
		b.expand_icon = true
		b.add_theme_constant_override("icon_max_width", width)
	return b
