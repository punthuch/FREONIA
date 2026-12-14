## WP-V.3: a boss driven by EnemyBrain plus core BossDirector (phases, enrage), with one breakable chain
## per phase (enemy@1 "boss" block, docs/13 WP-V.2). The scene only wires: HP after each hit goes to
## BossDirector.on_health, its actions and telegraph go to EnemyBrain.set_actions, its damage multiplier
## goes onto outgoing hits (CombatActor.context_hook), and while it changes phase the boss neither
## attacks nor loses poise. While the current chain stands, HP cannot drop below the next threshold
## (the last chain: 1 HP). on_defeat "freed": at 0 HP it is freed, never killed (CombatBus.boss_freed).
## Build one with BossController.build(def_path); nothing here computes damage.
class_name BossController
extends EnemyController

const BossChainScript := preload("res://game/enemies/boss_chain.gd")

signal freed(boss_id: StringName)
signal chain_broke(chain_id: StringName)
signal reset_done

var director: BossDirector
var row: Dictionary = {}
var max_hp := 0
var chains: Array = []               # BossChain nodes, in phase order
var is_freed := false
var engaged := false
var spawn_point := Vector3.ZERO
## Distance from spawn_point at which the boss gives up and resets (set by the scene from its data).
var leash_range := 0.0
var _bus: Node


## A ready-to-add boss: body, placeholder mesh, CombatActor, hurtbox, hitbox and its chains.
static func build(def_path: String, body_size := Vector3(1.6, 1.5, 2.6)) -> BossController:
	var b := BossController.new()
	b.name = "Boss"
	b.enemy_def_path = def_path
	b.move_speed = 3.0
	var mesh := MeshInstance3D.new()
	mesh.name = "MeshInstance3D"
	var box := BoxMesh.new()
	box.size = body_size
	mesh.mesh = box
	mesh.position.y = body_size.y * 0.5
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.32, 0.24, 0.2)
	mesh.material_override = mat
	b.add_child(mesh)
	var body := CollisionShape3D.new()
	body.name = "CollisionShape3D"
	var body_shape := BoxShape3D.new()
	body_shape.size = body_size
	body.shape = body_shape
	body.position.y = body_size.y * 0.5
	b.add_child(body)
	var actor := CombatActor.new()
	actor.name = "CombatActor"
	b.add_child(actor)
	var hurt := Area3D.new()
	hurt.name = "Hurtbox"
	var hurt_shape := CollisionShape3D.new()
	hurt_shape.name = "CollisionShape3D"
	var hs := BoxShape3D.new()
	hs.size = body_size + Vector3(0.2, 0.2, 0.2)
	hurt_shape.shape = hs
	hurt_shape.position.y = body_size.y * 0.5
	hurt.add_child(hurt_shape)
	b.add_child(hurt)
	var hit := HitboxArea.new()
	hit.name = "Hitbox"
	hit.enemy_strike = true
	var hit_shape := CollisionShape3D.new()
	hit_shape.name = "CollisionShape3D"
	hit_shape.shape = BoxShape3D.new()
	hit.add_child(hit_shape)
	b.add_child(hit)
	return b


func _ready() -> void:
	super._ready()
	if brain == null:
		return
	_bus = get_node_or_null("/root/CombatBus")
	row = JSON.parse_string(FileAccess.get_file_as_string(enemy_def_path))
	director = BossDirector.new()
	if not director.setup(row, int(_rules.get("action_hz", 60))):
		push_error("BossController: %s" % BossDirector.boss_error(row))
		return
	director.phase_changed.connect(_on_phase_changed)
	director.transition_ended.connect(func(_b: StringName, _p: StringName) -> void: _sync_chains())
	director.enraged.connect(func(_b: StringName) -> void: _push_actions())
	combat_actor.takes_damage = true
	combat_actor.damage_filter = _filter_damage
	combat_actor.context_hook = director.apply_to
	max_hp = int(combat_actor.resources.maximum(&"hp")) * int(row.boss.get("hp_scale", 1))
	_set_max_hp(max_hp)
	if _bus != null:
		_bus.resource_changed.connect(_on_hp_changed)
	spawn_point = global_position
	for c in row.boss.get("chains", []):
		var chain: Node3D = BossChainScript.new()
		chain.name = "Chain_" + String(c.id)
		chain.setup(self, c, maxi(1, roundi(float(c.hp_pct) * max_hp)))
		add_child(chain)
		chain.broken.connect(_on_chain_broken)
		chains.append(chain)
	_place_chains()
	_push_actions()
	_sync_chains()


func _physics_process(delta: float) -> void:
	if director == null or is_freed:
		if combat_actor != null:
			combat_actor.tick_actions(delta)
		velocity = Vector3.ZERO
		move_and_slide()
		return
	var target := _resolve_target()
	var target_alive := target != null and is_instance_valid(target) and _is_target_alive(target)
	var dist := INF
	if target_alive:
		dist = Vector2(target.global_position.x - global_position.x, target.global_position.z - global_position.z).length()
	if target_alive and dist <= float(row.get("ai", {}).get("aggro_range", 12.0)):
		engaged = true
	if engaged and (not target_alive or (leash_range > 0.0 and _flat(target.global_position - spawn_point) > leash_range)):
		reset_fight()
		return
	director.advance(delta, engaged and target_alive)
	combat_actor.poise_immune = director.transitioning()
	if director.transitioning():
		_set_telegraph_visual(false)
		combat_actor.tick_actions(delta)
		velocity = Vector3.ZERO
		move_and_slide()
		return
	super._physics_process(delta)


func _flat(v: Vector3) -> float:
	return Vector2(v.x, v.z).length()


func hp() -> int:
	return int(combat_actor.resources.current(&"hp")) if combat_actor != null and combat_actor.resources != null else 0


func label_key() -> String:
	return String(row.get("label_key", ""))


## Thresholds (fractions of max HP) where each later phase starts, for the HUD ticks.
func phase_thresholds() -> Array:
	var out := []
	for i in range(1, row.boss.phases.size()):
		out.append(float(row.boss.phases[i].hp_at_or_below))
	return out


## The lowest HP the boss may reach right now: while a chain stands, the threshold of the phase after it.
func hp_floor() -> int:
	var phases: Array = row.boss.phases
	for c in chains:
		if c.is_broken:
			continue
		var at := -1
		for i in phases.size():
			if phases[i].id == String(c.phase_id):
				at = i
		if at < 0:
			continue
		if at + 1 < phases.size():
			# One HP above the next threshold, so the next phase cannot start while this chain stands.
			return maxi(1, floori(float(phases[at + 1].hp_at_or_below) * max_hp) + 1)
		return 1
	return 0


func _filter_damage(amount: int) -> int:
	if is_freed:
		return 0
	var now := hp()
	var allowed := maxi(0, now - hp_floor())
	var take := mini(amount, allowed)
	if now - take <= 0 and row.boss.get("on_defeat", "") == "freed":
		take = now - 1
		_free.call_deferred()
	return take


func _set_max_hp(value: int) -> void:
	var r: RefCounted = combat_actor.resources
	r.update_maxima({"max_hp": value, "max_mp": r.maximum(&"mp"), "max_stamina": r.maximum(&"sta")})
	r.heal(value - r.current(&"hp"))


func _on_hp_changed(actor_id: StringName, res: StringName, current: int, _maximum: int) -> void:
	if actor_id != combat_actor.actor_id or res != &"hp" or director == null or is_freed:
		return
	director.on_health(current, max_hp)


func _on_phase_changed(_boss: StringName, _phase: StringName, _index: int) -> void:
	_push_actions()
	_sync_chains()


func _push_actions() -> void:
	if director != null and brain != null:
		brain.set_actions(director.actions(), director.telegraph())


## Only the current phase's chain can be hit (and not during a phase change).
func _sync_chains() -> void:
	for c in chains:
		c.set_active(not is_freed and not c.is_broken and c.phase_id == director.phase_id() and not director.transitioning())


func _place_chains() -> void:
	var spots := [Vector3(-0.55, 1.6, 1.1), Vector3(0.55, 1.6, 1.1), Vector3(0, 1.2, 0.9)]
	for i in chains.size():
		chains[i].position = spots[i % spots.size()]


func _on_chain_broken(chain_id: StringName) -> void:
	_sync_chains()
	var result := CombatResult.new()
	result.hit = true
	result.poise_damage = maxi(1, combat_actor.get_poise_maximum())
	if combat_actor.poise != null:
		combat_actor.poise.apply(result)
	chain_broke.emit(chain_id)
	if _bus != null:
		_bus.chain_broken.emit(enemy_id, chain_id)


func _free() -> void:
	if is_freed:
		return
	is_freed = true
	_sync_chains()
	combat_actor.takes_damage = false
	hitbox.set_window_active(false)
	hurtbox.set_deferred("monitorable", false)
	_set_telegraph_visual(false)
	freed.emit(enemy_id)
	if _bus != null:
		_bus.boss_freed.emit(enemy_id)
	# Placeholder calm-down until art: the body lowers its head and its colour softens.
	var t := create_tween().set_parallel()
	t.tween_property(mesh, "rotation_degrees:x", 12.0, 1.2)
	var mat := mesh.material_override as StandardMaterial3D
	if mat != null:
		t.tween_property(mat, "albedo_color", Color(0.55, 0.45, 0.35), 1.5)


## Leash or a fresh attempt: full HP, chains back, first phase, back at the spawn point.
func reset_fight() -> void:
	engaged = false
	is_freed = false
	director.reset()
	var r: RefCounted = combat_actor.resources
	if r.dead:
		r.revive(1.0)
	r.heal(max_hp - r.current(&"hp"))
	for c in chains:
		c.restore()
	global_position = spawn_point
	velocity = Vector3.ZERO
	_push_actions()
	_sync_chains()
	reset_done.emit()


## Telegraph: a ground decal the size of the coming attack's hitbox, for the telegraph time. A charge
## shows a long lane in front of the boss.
func _on_telegraph_started(action_id: StringName, ticks: int) -> void:
	super._on_telegraph_started(action_id, ticks)
	var hit: Dictionary = _action_hitboxes.get(action_id, {})
	var size_v: Array = hit.get("size", [1.5, 1, 1.5])
	var off_v: Array = hit.get("offset", [0, 0, 1])
	var size := Vector2(float(size_v[0]), float(size_v[2]))
	var forward := float(off_v[2])
	var tags: Array = _action_tags(action_id)
	if tags.has("charge"):
		forward += size.y * 2.0
		size.y *= 5.0
	var decal := MeshInstance3D.new()
	decal.name = "Telegraph_" + String(action_id)
	decal.add_to_group(&"boss_telegraph")
	var plane := PlaneMesh.new()
	plane.size = size
	decal.mesh = plane
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.85, 0.12, 0.1, 0.45)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	decal.material_override = mat
	get_parent().add_child(decal)
	var dir := Vector3(_facing.x, 0, _facing.z).normalized() if _facing.length_squared() > 0.0001 else Vector3(0, 0, -1)
	decal.global_position = Vector3(global_position.x, global_position.y + 0.04, global_position.z) + dir * forward
	decal.look_at(decal.global_position + dir, Vector3.UP)
	get_tree().create_timer(float(ticks) / float(_rules.get("action_hz", 60)), false).timeout.connect(decal.queue_free)


func _action_tags(action_id: StringName) -> Array:
	var path := "res://data/defs/actions/%s.json" % action_id
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
	return data.get("tags", []) if data is Dictionary else []
