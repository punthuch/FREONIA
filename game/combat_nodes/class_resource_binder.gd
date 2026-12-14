## WP-4.1 scene side: gives an actor one ClassResource (Hunter instinct, Sorcerer mystic, Sage
## essence, Artisan mechanical) and wires it to CombatBus: feeds combat events, combos and
## deaths in, relays resource_changed out, advances it at 60 Hz and reports moving/still.
## Pick the resource with resource_id (data/defs/class_resources/<id>.json); "" = none.
class_name ClassResourceBinder
extends Node

const DIR := "res://data/defs/class_resources"

@export var actor_path: NodePath = NodePath("../CombatActor")
@export var resource_id: String = ""

var resource: ClassResource
var _actor: CombatActor
var _host: Node3D
var _bus: Node


func _ready() -> void:
	_actor = get_node_or_null(actor_path) as CombatActor
	_host = get_parent() as Node3D
	_bus = get_node_or_null("/root/CombatBus")
	if _bus != null:
		_bus.combat_event.connect(_on_combat_event)
		_bus.combo_triggered.connect(_on_combo)
		_bus.actor_died.connect(_on_died)
	if resource_id != "":
		bind(resource_id)


## Replaces the actor's class resource (e.g. on class change). Returns false for an unknown id.
## The old resource's bar is cleared on the HUD by publishing 0/0 for its res.
func bind(id: String) -> bool:
	if _actor == null or _bus == null:
		return false
	if resource != null:
		_bus.resource_changed.emit(_actor.actor_id, resource.res_id, 0, 0)
		resource = null
	resource_id = id
	if id == "":
		return true
	var path := DIR.path_join(id + ".json")
	if not FileAccess.file_exists(path):
		return false
	var row: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	var next := ClassResource.new()
	if not (row is Dictionary) or not next.setup(_actor.actor_id, row):
		return false
	resource = next
	resource.resource_changed.connect(_relay)
	_relay(_actor.actor_id, resource.res_id, resource.current, resource.maximum)
	return true


func _physics_process(delta: float) -> void:
	if resource == null:
		return
	if _host != null and "velocity" in _host:
		var v: Vector3 = _host.get("velocity")
		resource.set_moving(Vector2(v.x, v.z).length() > 0.1)
	resource.advance(delta)


func _relay(actor: StringName, res: StringName, current: int, maximum: int) -> void:
	_bus.resource_changed.emit(actor, res, current, maximum)


func _on_combat_event(event: CombatEvent) -> void:
	if resource != null:
		resource.on_combat_event(event)


func _on_combo(actor: StringName, combo_id: StringName) -> void:
	if resource != null:
		resource.on_combo_triggered(actor, combo_id)


func _on_died(actor: StringName) -> void:
	if resource != null:
		resource.on_actor_died(actor)
