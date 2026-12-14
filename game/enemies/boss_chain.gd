## WP-V.3: one breakable chain on a boss. Its own CombatActor (actor id "<boss>:<chain>") and hurtbox, so a
## player's hit on it resolves against the chain, not the body. HP = hp_pct x boss max HP; takes damage
## only while its phase is current (BossController.set_active). Emits `broken` once at 0 HP.
class_name BossChain
extends Node3D

signal broken(chain_id: StringName)

var chain_id: StringName = &""
var phase_id: StringName = &""
var label_key := ""
var max_hp := 1
var is_broken := false
var active := false
var actor: CombatActor
var hurtbox: Area3D
var _mesh: MeshInstance3D
var _boss_id: StringName = &""


func setup(boss: Node, row: Dictionary, hp: int) -> void:
	chain_id = StringName(row.id)
	phase_id = StringName(row.phase)
	label_key = String(row.get("label_key", ""))
	max_hp = hp
	_boss_id = StringName(boss.get("enemy_id"))
	actor = CombatActor.new()
	actor.name = "CombatActor"
	actor.actor_id = StringName("%s:%s" % [_boss_id, chain_id])
	actor.takes_damage = true
	add_child(actor)
	hurtbox = Area3D.new()
	hurtbox.name = "Hurtbox"
	hurtbox.collision_layer = 0
	hurtbox.collision_mask = 0
	hurtbox.monitoring = false
	hurtbox.monitorable = false
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.7, 0.7, 0.7)
	shape.shape = box
	hurtbox.add_child(shape)
	add_child(hurtbox)
	_mesh = MeshInstance3D.new()
	_mesh.name = "Mesh"
	var torus := TorusMesh.new()
	torus.inner_radius = 0.16
	torus.outer_radius = 0.3
	_mesh.mesh = torus
	_mesh.rotation_degrees.x = 90.0
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.45, 0.4, 0.5)
	mat.metallic = 0.6
	_mesh.material_override = mat
	add_child(_mesh)


func _ready() -> void:
	actor.ensure_action_systems()
	var r: RefCounted = actor.resources
	r.update_maxima({"max_hp": max_hp, "max_mp": r.maximum(&"mp"), "max_stamina": r.maximum(&"sta")})
	r.heal(max_hp - r.current(&"hp"))
	var bus := get_node_or_null("/root/CombatBus")
	if bus != null:
		bus.actor_died.connect(_on_died)


func hp() -> int:
	return int(actor.resources.current(&"hp")) if actor != null and actor.resources != null else 0


## Hittable or not. Inactive chains are dim and ignore hits.
func set_active(on: bool) -> void:
	active = on and not is_broken
	actor.takes_damage = active
	hurtbox.set_deferred("monitorable", active)
	hurtbox.collision_layer = PhysicsLayers.ENEMY_HURTBOX if active else 0
	if active:
		hurtbox.add_to_group(&"hurtbox")
	elif hurtbox.is_in_group(&"hurtbox"):
		hurtbox.remove_from_group(&"hurtbox")
	var mat := _mesh.material_override as StandardMaterial3D
	mat.emission_enabled = active
	mat.emission = Color(0.6, 0.3, 0.9)
	_mesh.visible = not is_broken


func restore() -> void:
	is_broken = false
	var r: RefCounted = actor.resources
	if r.dead:
		r.revive(1.0)
	r.heal(max_hp - r.current(&"hp"))
	_mesh.visible = true


func _on_died(id: StringName) -> void:
	if id != actor.actor_id or is_broken:
		return
	is_broken = true
	set_active(false)
	broken.emit(chain_id)
