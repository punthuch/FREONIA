## Capsule player: WP-2.2 locomotion (PlayerController) + WP-1.5 jab from action def (LMB).
## TODO(WP-2.8): move jab onto the same ActionStateMachine as dodge (CombatActor.action_machine).
extends PlayerController

const ACTION_PATH := "res://data/defs/actions/muay_punch_jab.json"

@onready var combat_actor: CombatActor = $CombatActor
@onready var hitbox: HitboxArea = $Hitbox

var _windup: float = 0.10
var _active: float = 0.08
var _recovery: float = 0.22
var _weapon_id: StringName = &"muay"
var _action_id: StringName = &"muay_punch_jab"
var _hitbox_size: Vector3 = Vector3(0.8, 1.0, 1.0)
var _hitbox_offset: Vector3 = Vector3(0.0, 1.0, 0.7)

var _phase: StringName = &"idle"
var _phase_left: float = 0.0


func _ready() -> void:
	super._ready()
	collision_layer = PhysicsLayers.PLAYER_BODY
	collision_mask = PhysicsLayers.WORLD
	_load_action_def()
	_apply_hitbox_shape()
	hitbox.hit_hurtbox.connect(_on_hit_hurtbox)
	hitbox.set_window_active(false)


func _unhandled_input(event: InputEvent) -> void:
	# WP-1.5 handoff: one punch on LMB. Full InputMap routing is WP-2.1+.
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			request_punch()


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	# TODO(WP-2.8): jab phases via ActionStateMachine instead of this scene timer.
	if _phase == &"idle":
		return
	_phase_left -= delta
	if _phase_left > 0.0:
		return
	match _phase:
		&"windup":
			_enter_phase(&"active", _active)
			hitbox.set_window_active(true)
		&"active":
			hitbox.set_window_active(false)
			_enter_phase(&"recovery", _recovery)
		&"recovery":
			_enter_phase(&"idle", 0.0)
		_:
			_enter_phase(&"idle", 0.0)


## Public entry for play and headless tests (one press → one active window).
func request_punch() -> bool:
	if _phase != &"idle":
		return false
	if get_dodge_phase() != &"idle":
		return false
	_enter_phase(&"windup", _windup)
	return true


func get_phase() -> StringName:
	return _phase


func _enter_phase(phase: StringName, duration: float) -> void:
	_phase = phase
	_phase_left = duration
	_emit_phase()


func _emit_phase() -> void:
	var bus := combat_actor.find_combat_bus()
	if bus != null and bus.has_signal("action_phase_changed"):
		bus.action_phase_changed.emit(combat_actor.actor_id, _action_id, _phase)


func _on_hit_hurtbox(hurtbox: Area3D) -> void:
	var defender := _find_combat_actor(hurtbox)
	if defender == null:
		return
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
	_windup = float(d.get("windup", 0.10))
	_active = float(d.get("active", 0.08))
	_recovery = float(d.get("recovery", 0.22))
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
