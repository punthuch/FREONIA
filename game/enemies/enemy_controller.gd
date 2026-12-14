## WP-2.9 SCENE half: CharacterBody3D enemy driven by core EnemyBrain (no core/ edits).
## Feeds perception each physics tick; faces / chases / starts actions; hitbox on ASM active;
## simple telegraph mesh flash via telegraph_started.
class_name EnemyController
extends CharacterBody3D

const EnemyBrainScript := preload("res://core/ai/enemy_brain.gd")
const AttributeRules := preload("res://core/attributes/attribute_rules.gd")
const COMBAT_RULES_PATH := "res://data/defs/rules/combat_rules.json"

@export var enemy_def_path: String = "res://data/defs/enemies/training_dummy.json"
@export var move_speed: float = 3.5
@export var turn_rate: float = 720.0
@export var target_group: StringName = &"player_target"
## Seed for this enemy's brain RNG (WP-2.8.1 rule). 0 = derive from enemy_id and node name, so
## each enemy gets its own stream. Tests may pin a non-zero seed.
@export var rng_seed: int = 0
@export var test_disable_ai: bool = false
## WP-V.4: when set, the CombatActor id becomes "<enemy id>_<tag>" so several of one kind can share a
## scene (actor_died, floaters and paper-doll lookup all key on the actor id; a trailing _N is stripped).
@export var instance_tag: String = ""

@onready var combat_actor: CombatActor = $CombatActor
@onready var hitbox: HitboxArea = $Hitbox
@onready var hurtbox: Area3D = $Hurtbox
@onready var mesh: MeshInstance3D = $MeshInstance3D

var brain: RefCounted
var enemy_id: StringName = &""
var weapon_id: StringName = &"muay"
var _rules: Dictionary = {}
var _action_hitboxes: Dictionary = {}
var _current_action: StringName = &""
var _facing: Vector3 = Vector3(0.0, 0.0, -1.0)
var _telegraphing: bool = false
var _base_mesh_color: Color = Color(0.75, 0.35, 0.3, 1.0)
var _target: Node3D
var _last_state: StringName = &"idle"
var _brain_seed: int = 0


func _ready() -> void:
	collision_layer = PhysicsLayers.ENEMY_BODY
	collision_mask = PhysicsLayers.WORLD
	add_to_group(&"lock_on_target")
	add_to_group(&"enemy")
	_setup_hurtbox()
	_setup_hitbox()
	if not _load_and_bind_enemy():
		push_error("EnemyController: failed to bind %s" % enemy_def_path)
		return
	if combat_actor != null and not combat_actor.action_phase_changed.is_connected(_on_action_phase_changed):
		combat_actor.action_phase_changed.connect(_on_action_phase_changed)
	if mesh != null and mesh.get_active_material(0) is StandardMaterial3D:
		_base_mesh_color = (mesh.get_active_material(0) as StandardMaterial3D).albedo_color


func _physics_process(delta: float) -> void:
	if combat_actor != null:
		combat_actor.tick_actions(delta)
	_sync_hitbox_from_asm()
	if test_disable_ai or brain == null or combat_actor == null:
		velocity.x = 0.0
		velocity.z = 0.0
		move_and_slide()
		return

	_target = _resolve_target()
	var alive := _is_self_alive()
	var target_alive := _target != null and is_instance_valid(_target) and _is_target_alive(_target)
	var distance := INF
	if target_alive:
		var a := global_position
		var b := _target.global_position
		a.y = 0.0
		b.y = 0.0
		distance = a.distance_to(b)
	var fsm_idle := combat_actor.get_action_phase() == &"idle"
	var staggered := combat_actor.is_in_break()
	var decision: Dictionary = brain.call(
		"update", delta, alive, target_alive, distance, fsm_idle, staggered
	) as Dictionary
	_apply_decision(decision, delta)
	move_and_slide()


## The seed the brain RNG was given (seeded once in _ready).
func get_brain_seed() -> int:
	return _brain_seed


func get_brain_state() -> StringName:
	if brain == null:
		return &"idle"
	return brain.state as StringName


func get_phase() -> StringName:
	if combat_actor == null:
		return &"idle"
	return combat_actor.get_action_phase()


func is_telegraphing() -> bool:
	return _telegraphing or get_brain_state() == &"telegraph"


func get_current_action_id() -> StringName:
	if combat_actor == null:
		return &""
	return combat_actor.get_current_action_id()


func _apply_decision(decision: Dictionary, delta: float) -> void:
	var state: StringName = decision.get("state", &"idle") as StringName
	if state != _last_state:
		_last_state = state
		if state != &"telegraph":
			_set_telegraph_visual(false)
	if bool(decision.get("face", false)) and _target != null:
		_face_toward(_target.global_position, delta)
	var start_action: StringName = decision.get("start_action", &"") as StringName
	if start_action != &"":
		_current_action = start_action
		_apply_hitbox_for_action(start_action)
		combat_actor.start_action(start_action)
	if bool(decision.get("chase", false)) and _target != null:
		var to: Vector3 = _target.global_position - global_position
		to.y = 0.0
		if to.length_squared() > 0.0001:
			velocity.x = to.normalized().x * move_speed
			velocity.z = to.normalized().z * move_speed
		else:
			velocity.x = 0.0
			velocity.z = 0.0
	else:
		velocity.x = 0.0
		velocity.z = 0.0
	velocity.y = 0.0


func _face_toward(world_point: Vector3, delta: float) -> void:
	var desired := world_point - global_position
	desired.y = 0.0
	if desired.length_squared() < 0.0001:
		return
	desired = desired.normalized()
	var max_deg := turn_rate * delta
	var angle := rad_to_deg(acos(clampf(_facing.dot(desired), -1.0, 1.0)))
	if angle <= max_deg or angle < 0.01:
		_facing = desired
	else:
		var t := clampf(max_deg / angle, 0.0, 1.0)
		_facing = _facing.slerp(desired, t).normalized()
	if mesh != null and _facing.length_squared() > 0.0001:
		var look := mesh.global_position + _facing
		if absf(_facing.dot(Vector3.UP)) < 0.99:
			mesh.look_at(look, Vector3.UP)


func _load_and_bind_enemy() -> bool:
	if not FileAccess.file_exists(enemy_def_path):
		return false
	var row: Variant = JSON.parse_string(FileAccess.get_file_as_string(enemy_def_path))
	if typeof(row) != TYPE_DICTIONARY:
		return false
	var def: Dictionary = row
	if not EnemyBrainScript.valid_def(def):
		return false
	var rules_raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(COMBAT_RULES_PATH))
	if typeof(rules_raw) != TYPE_DICTIONARY:
		return false
	_rules = rules_raw
	enemy_id = StringName(str(def.get("id", "")))
	weapon_id = StringName(str(def.get("weapon", "muay")))
	if combat_actor == null:
		return false
	combat_actor.actor_id = enemy_id if instance_tag == "" else StringName("%s_%s" % [enemy_id, instance_tag])
	_apply_enemy_attributes(def)
	if not combat_actor.rebuild_action_systems():
		return false
	_cache_action_hitboxes(def)
	var rng := RandomNumberGenerator.new()
	_brain_seed = rng_seed if rng_seed != 0 else int(hash("%s:%s:brain" % [enemy_id, name]))
	rng.seed = _brain_seed
	brain = EnemyBrainScript.new()
	if not bool(brain.call("setup", def, _rules, rng)):
		return false
	if brain.has_signal("telegraph_started") and not brain.is_connected("telegraph_started", _on_telegraph_started):
		brain.connect("telegraph_started", _on_telegraph_started)
	if brain.has_signal("state_changed") and not brain.is_connected("state_changed", _on_brain_state_changed):
		brain.connect("state_changed", _on_brain_state_changed)
	return true


func _apply_enemy_attributes(def: Dictionary) -> void:
	if combat_actor.attributes == null:
		return
	var level: int = int(def.get("level", 1))
	combat_actor.attributes.set_level(maxi(1, level))
	var attrs: Variant = def.get("attributes", {})
	if typeof(attrs) != TYPE_DICTIONARY:
		return
	var mods: Dictionary = {}
	for id in AttributeRules.IDS:
		if not attrs.has(id):
			continue
		var target: int = int(attrs[id])
		mods[id] = target - AttributeRules.BASE
	if not mods.is_empty():
		combat_actor.attributes.set_modifier("enemy_def", mods)


func _cache_action_hitboxes(def: Dictionary) -> void:
	_action_hitboxes.clear()
	var actions: Array = def.get("actions", [])
	for aid in actions:
		var path := "res://data/defs/actions/%s.json" % str(aid)
		if not FileAccess.file_exists(path):
			continue
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if typeof(data) != TYPE_DICTIONARY:
			continue
		var hit: Variant = (data as Dictionary).get("hitbox", {})
		if typeof(hit) != TYPE_DICTIONARY:
			continue
		_action_hitboxes[StringName(str(aid))] = hit


func _apply_hitbox_for_action(action_id: StringName) -> void:
	if hitbox == null:
		return
	var hit: Variant = _action_hitboxes.get(action_id, {})
	if typeof(hit) != TYPE_DICTIONARY:
		return
	var h: Dictionary = hit
	var size_v: Variant = h.get("size", [0.8, 1.0, 1.0])
	var off_v: Variant = h.get("offset", [0.0, 1.0, 0.7])
	var size := Vector3(0.8, 1.0, 1.0)
	var offset := Vector3(0.0, 1.0, 0.7)
	if typeof(size_v) == TYPE_ARRAY and size_v.size() >= 3:
		size = Vector3(float(size_v[0]), float(size_v[1]), float(size_v[2]))
	if typeof(off_v) == TYPE_ARRAY and off_v.size() >= 3:
		offset = Vector3(float(off_v[0]), float(off_v[1]), float(off_v[2]))
	hitbox.position = offset
	var shape_node := hitbox.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if shape_node == null:
		return
	var box := BoxShape3D.new()
	box.size = size
	shape_node.shape = box


func _setup_hurtbox() -> void:
	if hurtbox == null:
		return
	hurtbox.add_to_group(&"hurtbox")
	hurtbox.monitoring = false
	hurtbox.monitorable = true
	hurtbox.collision_layer = PhysicsLayers.ENEMY_HURTBOX
	hurtbox.collision_mask = 0


func _setup_hitbox() -> void:
	if hitbox == null:
		return
	hitbox.enemy_strike = true
	hitbox.collision_layer = PhysicsLayers.ENEMY_HITBOX
	hitbox.collision_mask = PhysicsLayers.PLAYER_HURTBOX
	hitbox.set_window_active(false)
	if not hitbox.hit_hurtbox.is_connected(_on_hit_hurtbox):
		hitbox.hit_hurtbox.connect(_on_hit_hurtbox)


func _on_telegraph_started(_action_id: StringName, _ticks: int) -> void:
	_telegraphing = true
	_set_telegraph_visual(true)


func _on_brain_state_changed(state: StringName) -> void:
	if state != &"telegraph":
		_telegraphing = false
		_set_telegraph_visual(false)


func _set_telegraph_visual(on: bool) -> void:
	if mesh == null:
		return
	# WP-A.3: the art model (ActorVisual) under the facing mesh gets the same flash.
	var visual := mesh.get_node_or_null("Visual")
	if visual != null and visual.has_method("set_highlight"):
		visual.set_highlight(on)
	var mat := mesh.get_active_material(0)
	if not (mat is StandardMaterial3D):
		mat = StandardMaterial3D.new()
		mesh.material_override = mat
	var sm := mat as StandardMaterial3D
	if on:
		sm.albedo_color = Color(1.0, 0.85, 0.2, 1.0)
		sm.emission_enabled = true
		sm.emission = Color(1.0, 0.7, 0.1, 1.0)
		sm.emission_energy_multiplier = 1.4
	else:
		sm.albedo_color = _base_mesh_color
		sm.emission_enabled = false
		sm.emission_energy_multiplier = 1.0


func _on_action_phase_changed(actor_id: StringName, action_id: StringName, phase: StringName) -> void:
	if combat_actor != null and actor_id != combat_actor.actor_id:
		return
	if phase == &"active":
		_current_action = action_id
		_apply_hitbox_for_action(action_id)
	hitbox.set_window_active(phase == &"active")
	if phase == &"idle":
		_telegraphing = false
		_set_telegraph_visual(false)


func _sync_hitbox_from_asm() -> void:
	if combat_actor == null or hitbox == null:
		return
	var phase: StringName = combat_actor.get_action_phase()
	var want := phase == &"active"
	if hitbox.monitoring != want:
		hitbox.set_window_active(want)


func _on_hit_hurtbox(area: Area3D) -> void:
	var defender := _find_combat_actor(area)
	if defender == null or combat_actor == null:
		return
	combat_actor.resolve_against(defender, weapon_id)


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


func _resolve_target() -> Node3D:
	var nodes := get_tree().get_nodes_in_group(target_group)
	for n in nodes:
		if n is Node3D and is_instance_valid(n):
			return n as Node3D
	# Fallback: arena Player node.
	var arena := get_parent()
	if arena != null:
		var p := arena.get_node_or_null("Player") as Node3D
		if p != null:
			return p
	return null


func _is_self_alive() -> bool:
	if combat_actor == null or combat_actor.resources == null:
		return true
	return int(combat_actor.resources.current(&"hp")) > 0


func _is_target_alive(target: Node3D) -> bool:
	var actor := target.get_node_or_null("CombatActor") as CombatActor
	if actor == null or actor.resources == null:
		return true
	return int(actor.resources.current(&"hp")) > 0
