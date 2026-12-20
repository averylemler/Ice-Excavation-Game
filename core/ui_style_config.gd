class_name UiStyleConfig
extends Resource
## The game's look in one place (Avery's UI pass): the two fonts, the text
## colours (white, cream, ice blue, soft green), panel colours, HUD text sizes
## and how world signs look and when they show. Edit data/ui/ui_style.tres;
## after changing fonts or panel colours run tools/make_ui_theme.gd so the
## menu theme (data/ui/ui_theme.tres) follows.
## Must NOT contain logic.

@export_group("Fonts")
## Titles, big numbers and short signs (Lilita One).
@export var title_font: Font = null
## Everything else: menus, hints, prompts, long signs (Quicksand, semi-bold).
@export var body_font: Font = null
## Quicksand in bold, for keycaps and highlighted words.
@export var bold_font: Font = null

@export_group("Colours")
@export var white: Color = Color(0.93, 0.96, 1.0)
@export var cream: Color = Color(1.0, 0.94, 0.75)
@export var ice_blue: Color = Color(0.67, 0.9, 1.0)
@export var green: Color = Color(0.78, 1.0, 0.78)
## Warnings (low condition, unpaid bears).
@export var warning: Color = Color(1.0, 0.55, 0.45)
## Greyed-out text (locked items).
@export var muted: Color = Color(0.7, 0.76, 0.84, 0.7)
## Dark outline around HUD text.
@export var outline: Color = Color(0.04, 0.08, 0.13)
## Panel fill and border (stats card, menus, hints).
@export var panel: Color = Color(0.07, 0.14, 0.22, 0.86)
@export var panel_border: Color = Color(0.67, 0.9, 1.0, 0.35)
## Keycap badge fill, border and letter.
@export var keycap: Color = Color(1.0, 0.94, 0.75)
@export var keycap_border: Color = Color(0.55, 0.45, 0.3)
@export var keycap_text: Color = Color(0.14, 0.12, 0.1)

@export_group("HUD sizes")
@export var money_size: int = 34
@export var text_size: int = 18
@export var small_size: int = 15
@export var prompt_size: int = 20
@export var message_size: int = 22
@export var banner_size: int = 48
@export var corner_radius: int = 12
## Icon size in the stats card and hints (px).
@export var icon_size: int = 26
## Tool bar slot size (px) for the held tool and the others.
@export var slot_size: int = 64

@export_group("Pack full warning")
## How long the pack full warning flashes (s) when a tool hits ice with a
## full pack, and how many times it blinks in that time.
@export var pack_warning_seconds: float = 1.6
@export var pack_warning_blinks: int = 4
## Text size of the warning.
@export var pack_warning_size: int = 28

@export_group("World signs")
## Floating signs over bears, robots and machines show within this distance (m)
## and fade out over the last `sign_fade` metres.
@export var sign_show_distance: float = 12.0
@export var sign_fade: float = 3.0
## Text size and scale of floating signs.
@export var sign_font_size: int = 40
@export var sign_pixel_size: float = 0.004
## Space around the text on a sign's backing (m).
@export var sign_padding: float = 0.07
## Backing of floating signs.
@export var sign_backing: Color = Color(0.07, 0.14, 0.22, 0.78)
@export var sign_border: Color = Color(0.67, 0.9, 1.0, 0.6)
