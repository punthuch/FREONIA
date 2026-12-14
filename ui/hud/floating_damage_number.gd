## World-space floating damage readout (WP-2.10). Reads CombatResult only: the amount, quality
## and parried flag pick colour, size and suffix from data/defs/feel/damage_numbers.json.
extends Node3D

const STYLE_PATH := "res://data/defs/feel/damage_numbers.json"
const FALLBACK := {"color": "#ffd933", "size": 48}

static var _styles: Dictionary = {}

@onready var label: Label3D = $Label3D

var _velocity: Vector3 = Vector3(0.0, 1.6, 0.0)
var _life: float = 0.9
var _life_total: float = 0.9


func setup(amount: int, world_pos: Vector3, quality: StringName = &"normal", parried: bool = false) -> void:
	global_position = world_pos + Vector3(0.0, 1.6, 0.0)
	if label == null:
		label = $Label3D
	var rules := styles()
	_life_total = float(rules.get("life_sec", 0.9))
	_life = _life_total
	_velocity = Vector3(0.0, float(rules.get("rise_per_sec", 1.6)), 0.0)
	var style: Dictionary = style_for(quality, parried)
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.text = text_for(amount, style)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = int(style.get("size", 48))
	label.outline_size = 8
	label.modulate = Color.from_string(String(style.get("color", "#ffffff")), Color.WHITE)


## The style row for a result: parried wins over quality; unknown quality falls back to normal.
static func style_for(quality: StringName, parried: bool) -> Dictionary:
	var rules := styles()
	if parried and rules.get("parried") is Dictionary:
		return rules.parried
	var by_quality: Dictionary = rules.get("quality", {})
	if by_quality.has(String(quality)):
		return by_quality[String(quality)]
	return by_quality.get("normal", FALLBACK)


static func text_for(amount: int, style: Dictionary) -> String:
	if style.has("text_key") and amount <= 0:
		return TranslationServer.translate(String(style.text_key))
	return str(amount) + String(style.get("suffix", ""))


static func styles() -> Dictionary:
	if _styles.is_empty() and FileAccess.file_exists(STYLE_PATH):
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(STYLE_PATH))
		if typeof(data) == TYPE_DICTIONARY:
			_styles = data
	return _styles


func _process(delta: float) -> void:
	global_position += _velocity * delta
	_life -= delta
	if label != null:
		label.modulate.a = clampf(_life / _life_total, 0.0, 1.0)
	if _life <= 0.0:
		queue_free()
