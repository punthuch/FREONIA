## Capsule player: WP-2.2 locomotion + WP-2.8 jab via ActionStateMachine (same as dodge).
## Hitbox enabled only while ASM phase == active for an attack action (ActionDef hitbox).
extends PlayerController

const ACTION_PATH := "res://data/defs/actions/muay_punch_jab.json"

@onready var combat_actor: CombatActor = $CombatActor
@onready var hitbox: HitboxArea = $Hitbox

var _weapon_id: StringName = &"muay"
var _action_id: StringName = &"muay_punch_jab"
var _hitbox_size: Vector3 = Vector3(0.8, 1.0, 1.0)
var _hitbox_offset: Vector3 = Vector3(0.0, 1.0, 0.7)
var _attack_active_ticks: int = -1
var _punching: bool = false


func _ready() -> void:
	super._ready()
	collision_layer = PhysicsLayers.PLAYER_BODY
	collision_mask = PhysicsLayers.WORLD
	_load_action_def()
	_apply_hitbox_shape()
	hitbox.hit_hurtbox.connect(_on_hit_hurtbox)
	hitbox.set_window_active(false)
	if combat_actor != null and not combat_actor.action_phase_changed.is_connected(_on_attack_phase_changed):
		combat_actor.action_phase_changed.connect(_on_attack_phase_changed)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			request_punch()


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if _punching and get_phase() == &"active":
		_attack_active_ticks += 1


## Public entry for play and headless tests (one press → one ASM jab / one active window).
func request_punch() -> bool:
	if combat_actor == null and not _bind_combat_actor():
		return false
	if get_dodge_phase() != &"idle":
		return false
	if get_phase() != &"idle":
		return false
	_attack_active_ticks = -1
	var started: bool = combat_actor.start_action(_action_id)
	if not started:
		return false
	_punching = true
	return true


func get_phase() -> StringName:
	if combat_actor == null:
		return &"idle"
	var phase: StringName = combat_actor.get_action_phase()
	if _punching or (_current_action_is_jab() and phase != &"idle"):
		return phase
	return &"idle"


func get_attack_active_ticks() -> int:
	return _attack_active_ticks


func is_hitbox_monitoring() -> bool:
	return hitbox != null and hitbox.monitoring


func _on_attack_phase_changed(actor_id: StringName, action_id: StringName, phase: StringName) -> void:
	if combat_actor != null and actor_id != combat_actor.actor_id:
		return
	if action_id == _dodge_id:
		# Dodge never opens the strike hitbox.
		return
	if action_id != _action_id:
		# Other non-jab actions: still gate hitbox on active if they carry a hitbox def later.
		pass
	var is_jab := action_id == _action_id
	if is_jab:
		_punching = phase != &"idle"
		if phase == &"active":
			_attack_active_ticks = -1
			hitbox.set_window_active(true)
		else:
			hitbox.set_window_active(false)
		if phase == &"idle":
			_attack_active_ticks = -1


func _current_action_is_jab() -> bool:
	if combat_actor == null:
		return false
	return combat_actor.get_current_action_id() == _action_id


func _on_hit_hurtbox(hurtbox: Area3D) -> void:
	var defender := _find_combat_actor(hurtbox)
	if defender == null:
		return
	# Damage only via CombatResolver through CombatActor — never scene-side formulas.
	combat_actor.resolve_against(defender, _weapon_id)


func _find_combat_actor(from_node: Node) -> CombatActor:
	var n: Node = from_node
	while n != null:
		var actor := n.get_node_or_null("CombatActor") as CombatActor
		if actor != null:
			return actor
		if n is CombatActor:
			return n as CombatActor
		n = n.get_parent()
	return null


func _load_action_def() -> void:
	if not FileAccess.file_exists(ACTION_PATH):
		push_error("Missing action def: " + ACTION_PATH)
		return
	var text := FileAccess.get_file_as_string(ACTION_PATH)
	var data: Variant = JSON.parse_string(text)
	if typeof(data) != TYPE_DICTIONARY:
		push_error("Invalid action JSON: " + ACTION_PATH)
		return
	var d: Dictionary = data
	_action_id = StringName(str(d.get("id", "muay_punch_jab")))
	_weapon_id = StringName(str(d.get("weapon", "muay")))
	var hit: Variant = d.get("hitbox", {})
	if typeof(hit) == TYPE_DICTIONARY:
		var h: Dictionary = hit
		var size_v: Variant = h.get("size", [0.8, 1.0, 1.0])
		var off_v: Variant = h.get("offset", [0.0, 1.0, 0.7])
		if typeof(size_v) == TYPE_ARRAY and size_v.size() >= 3:
			_hitbox_size = Vector3(float(size_v[0]), float(size_v[1]), float(size_v[2]))
		if typeof(off_v) == TYPE_ARRAY and off_v.size() >= 3:
			_hitbox_offset = Vector3(float(off_v[0]), float(off_v[1]), float(off_v[2]))


func _apply_hitbox_shape() -> void:
	hitbox.position = _hitbox_offset
	var shape_node := hitbox.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if shape_node == null:
		return
	var box := BoxShape3D.new()
	box.size = _hitbox_size
	shape_node.shape = box
