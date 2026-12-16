class_name UiStyle
## Shared look helpers (Avery's UI pass): fonts and colours from
## data/ui/ui_style.tres put on HUD labels, panels, keycap badges and 3D sign
## text, icons from assets/ui/icons/, and the key name bound to an input action.
## Shared by the UI and every feature that makes a sign, so it lives in core/.
## Must NOT contain game logic or change game state.

const CONFIG: UiStyleConfig = preload("res://data/ui/ui_style.tres")
const ICON_DIR: String = "res://assets/ui/icons/"


## The style settings (fonts, colours, sizes).
static func config() -> UiStyleConfig:
	return CONFIG


## Styles a HUD label: font (Lilita One if `title`, else Quicksand), size,
## colour and a dark outline so it reads on snow and ice.
static func text(label: Label, size: int, color: Color, title: bool = false, outline: int = 5) -> Label:
	label.add_theme_font_override("font", CONFIG.title_font if title else CONFIG.body_font)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", CONFIG.outline)
	label.add_theme_constant_override("outline_size", outline)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


## A new styled label with `text`.
static func new_label(value: String, size: int, color: Color, title: bool = false) -> Label:
	var label: Label = Label.new()
	label.text = value
	return text(label, size, color, title)


## The rounded, see-through panel the HUD cards and menus use.
static func panel_box(fill: Color = CONFIG.panel, border: Color = CONFIG.panel_border, margin: int = 12) -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(2)
	box.set_corner_radius_all(CONFIG.corner_radius)
	box.set_content_margin_all(margin)
	box.anti_aliasing = true
	return box


## A PanelContainer with the card look, for HUD cards.
static func card(margin: int = 12) -> PanelContainer:
	var panel: PanelContainer = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", panel_box(CONFIG.panel, CONFIG.panel_border, margin))
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return panel


## A cream keycap badge with `key` on it ("E", "B", "Right-click").
static func keycap(key: String, size: int = CONFIG.small_size) -> PanelContainer:
	var cap: PanelContainer = PanelContainer.new()
	var box: StyleBoxFlat = panel_box(CONFIG.keycap, CONFIG.keycap_border, 0)
	box.set_corner_radius_all(6)
	box.border_width_bottom = 4
	box.content_margin_left = 8
	box.content_margin_right = 8
	box.content_margin_top = 1
	box.content_margin_bottom = 3
	cap.add_theme_stylebox_override("panel", box)
	cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var label: Label = Label.new()
	label.text = key
	label.add_theme_font_override("font", CONFIG.bold_font)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", CONFIG.keycap_text)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.custom_minimum_size = Vector2(size * 0.8, 0)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cap.add_child(label)
	return cap


## A row "[key] text" (keycap badge and a label), for hints and prompts.
static func key_row(key: String, value: String, size: int, color: Color) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if key != "":
		row.add_child(keycap(key, maxi(size - 3, 12)))
	if value != "":
		row.add_child(new_label(value, size, color))
	return row


## An icon from assets/ui/icons/ (`name`.png), or null if there is none.
static func icon(name: String) -> Texture2D:
	var path: String = ICON_DIR + name + ".png"
	return load(path) as Texture2D if ResourceLoader.exists(path) else null


## A TextureRect showing icon `name` at `size` px (empty if there is none).
static func icon_rect(name: String, size: int = CONFIG.icon_size) -> TextureRect:
	var rect: TextureRect = TextureRect.new()
	rect.texture = icon(name)
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.custom_minimum_size = Vector2(size, size)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect


## Styles 3D sign text: Lilita One for short titles, Quicksand for longer
## text, coloured `ink` with an `edge` outline.
static func sign_text(label: Label3D, title: bool, ink: Color = CONFIG.cream, edge: Color = CONFIG.outline) -> void:
	label.font = CONFIG.title_font if title else CONFIG.bold_font
	label.modulate = ink
	label.outline_modulate = edge
	label.outline_size = maxi(label.font_size / 6, 4)


## Size (m) the text of `label` takes up, outline included.
static func text_size_3d(label: Label3D) -> Vector2:
	var font: Font = label.font if label.font != null else ThemeDB.fallback_font
	var px: Vector2 = font.get_multiline_string_size(label.text, HORIZONTAL_ALIGNMENT_CENTER, -1.0,
			label.font_size, -1, TextServer.BREAK_MANDATORY)
	px += Vector2.ONE * float(label.outline_size)
	return px * label.pixel_size


## Shrinks `label` until its text fits in `room` (m). Signs on a fixed board
## use this as a last resort after growing the board.
static func shrink_to_fit(label: Label3D, room: Vector2) -> void:
	var size: Vector2 = text_size_3d(label)
	if size.x <= room.x and size.y <= room.y:
		return
	var scale: float = minf(room.x / maxf(size.x, 0.001), room.y / maxf(size.y, 0.001))
	label.pixel_size *= scale


## Grows the box `board` (a BoxMesh) so `label`'s text fits on it with `pad`
## (m) around it, keeping the board's centre (Avery: "if the sign needs to be
## a little bit bigger, that's completely fine"). Returns the board's new size.
static func fit_board(label: Label3D, board: MeshInstance3D, pad: float = 0.06) -> Vector3:
	var mesh: BoxMesh = board.mesh as BoxMesh
	if mesh == null:
		return Vector3.ZERO
	if not board.has_meta(&"own_mesh"):
		mesh = mesh.duplicate() as BoxMesh  # boards may share one mesh resource
		board.mesh = mesh
		board.set_meta(&"own_mesh", true)
	var need: Vector2 = text_size_3d(label) + Vector2.ONE * pad * 2.0
	mesh.size = Vector3(maxf(mesh.size.x, need.x), maxf(mesh.size.y, need.y), mesh.size.z)
	return mesh.size


## Like fit_board() for a heading over body text: grows `board` to fit both
## and stacks them on its front, centred.
static func fit_board_pair(heading: Label3D, body: Label3D, board: MeshInstance3D, pad: float = 0.06) -> void:
	var head: Vector2 = text_size_3d(heading)
	var rest: Vector2 = text_size_3d(body) if body.text != "" else Vector2.ZERO
	var size: Vector3 = (board.mesh as BoxMesh).size if board.mesh is BoxMesh else Vector3.ZERO
	var need: Vector2 = Vector2(maxf(head.x, rest.x), head.y + rest.y) + Vector2.ONE * pad * 2.0
	if board.mesh is BoxMesh:
		if not board.has_meta(&"own_mesh"):
			board.mesh = (board.mesh as BoxMesh).duplicate() as BoxMesh
			board.set_meta(&"own_mesh", true)
		size = Vector3(maxf(size.x, need.x), maxf(size.y, need.y), size.z)
		(board.mesh as BoxMesh).size = size
	var front: float = board.position.z + size.z * 0.5 + 0.03
	var top: float = board.position.y + (head.y + rest.y) * 0.5
	heading.position = Vector3(board.position.x, top - head.y * 0.5, front)
	body.position = Vector3(board.position.x, top - head.y - rest.y * 0.5, front)


## The key bound to input action `action`, for hints ("E", "Tab", "Right-click").
static func key_name(action: StringName) -> String:
	if not InputMap.has_action(action):
		return "?"
	for event: InputEvent in InputMap.action_get_events(action):
		if event is InputEventKey:
			var key: InputEventKey = event as InputEventKey
			var code: Key = key.physical_keycode if key.physical_keycode != KEY_NONE else key.keycode
			match code:
				KEY_QUOTELEFT:
					return "~"
				KEY_ESCAPE:
					return "Esc"
			return OS.get_keycode_string(code)
		if event is InputEventMouseButton:
			match (event as InputEventMouseButton).button_index:
				MOUSE_BUTTON_LEFT:
					return "Left click"
				MOUSE_BUTTON_RIGHT:
					return "Right-click"
				MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
					return "Wheel"
				_:
					return "Mouse"
	return "?"
