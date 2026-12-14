## Player/enemy strike volume. At most one register per target per active window.
class_name HitboxArea
extends Area3D

signal hit_hurtbox(hurtbox: Area3D)

## When true, uses ENEMY_HITBOX → PLAYER_HURTBOX (WP-2.9 enemy strikes).
@export var enemy_strike: bool = false

var _window_active: bool = false
var _hits_this_window: Dictionary = {}


func _ready() -> void:
	monitoring = false
	monitorable = false
	if enemy_strike:
		collision_layer = PhysicsLayers.ENEMY_HITBOX
		collision_mask = PhysicsLayers.PLAYER_HURTBOX
	else:
		collision_layer = PhysicsLayers.PLAYER_HITBOX
		collision_mask = PhysicsLayers.ENEMY_HURTBOX
	area_entered.connect(_on_area_entered)


func _physics_process(_delta: float) -> void:
	if _window_active:
		refresh_overlaps()


func set_window_active(active: bool) -> void:
	_window_active = active
	monitoring = active
	if not active:
		_hits_this_window.clear()
		return
	# Catch targets already overlapping when the window opens.
	call_deferred("refresh_overlaps")


func refresh_overlaps() -> void:
	if not _window_active:
		return
	for area in get_overlapping_areas():
		_try_register(area)


func _on_area_entered(area: Area3D) -> void:
	_try_register(area)


func _try_register(area: Area3D) -> void:
	if not _window_active:
		return
	if not area.is_in_group(&"hurtbox"):
		return
	var id := area.get_instance_id()
	if _hits_this_window.has(id):
		return
	_hits_this_window[id] = true
	hit_hurtbox.emit(area)
