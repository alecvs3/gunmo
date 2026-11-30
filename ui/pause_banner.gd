class_name PauseBanner
extends Label
## "Paused by the host", mid-screen, while the host has paused the match. The game menu says
## so itself, so the banner hides while that is open.

const FONT_SIZE: int = 32
const OUTLINE: int = 8


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_theme_font_size_override("font_size", FONT_SIZE)
	add_theme_color_override("font_outline_color", Color.BLACK)
	add_theme_constant_override("outline_size", OUTLINE)
	text = GameMenu.title_text(true, false)
	hide()


func _process(_delta: float) -> void:
	visible = NetworkManager.pause.is_paused() and not GameMenu.is_open(get_tree())
