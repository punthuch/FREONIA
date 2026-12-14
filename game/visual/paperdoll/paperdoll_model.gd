## WP-A.2s: a paper-doll "model" for ActorVisual. The 2D doll (PaperDoll2D) draws into a transparent
## SubViewport; a Sprite3D shows it standing on the actor's feet (256 px = 1 m). The sprite turns to face the
## camera around a pivot at the feet (parallel to the screen), so the feet stay planted and the steep
## isometric camera does not squash the drawing. Each frame the drawn
## view is picked from the actor's facing relative to the camera (8 directions, 5 drawn views mirrored).
## An AnimationPlayer with the clip names ActorVisual expects drives the doll's `clip` and `pose`.
## The wardrobe API lives on the child EquipmentVisuals (PaperDollEquipmentVisuals).
class_name PaperDollModel
extends Node3D

const CLIPS := {"idle": [2.0, true], "walk": [0.8, true], "run": [0.5, true], "windup": [0.3, false],
	"active": [0.3, false], "recovery": [0.3, false], "dodge": [0.5, false], "hit": [0.35, false],
	"talk": [1.2, true], "fall": [0.8, false], "wai_khru": [3.0, false]}

@export var art_root := "res://assets/paperdoll/warrior"
@export var weapons_root := "res://assets/paperdoll/weapons"

var doll: PaperDoll2D
var viewport: SubViewport
var sprite: Sprite3D
var pivot: Node3D
var shadow: MeshInstance3D
var _body: CharacterBody3D
## Current direction sector 0..7 (-1 before the first frame); kept with hysteresis at the edges.
var sector := -1
## Test hook: overrides the camera yaw in degrees (null = the active Camera3D).
var camera_yaw_override: Variant = null


func _init() -> void:
	viewport = SubViewport.new()
	viewport.name = "SubViewport"
	viewport.size = Vector2i(PaperDoll2D.CANVAS, PaperDoll2D.CANVAS)
	viewport.transparent_bg = true
	viewport.disable_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	doll = PaperDoll2D.new()
	doll.name = "Doll"
	viewport.add_child(doll)
	pivot = Node3D.new()
	pivot.name = "Pivot"
	add_child(pivot)
	sprite = Sprite3D.new()
	sprite.name = "Sprite"
	sprite.pixel_size = 1.0 / 256.0
	sprite.shaded = false
	sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	# Feet are at pixel (256, 480): the texture centre sits 224 px above them.
	sprite.position = Vector3(0, (480.0 - 256.0) / 256.0, 0)
	pivot.add_child(sprite)
	shadow = _make_shadow()
	add_child(shadow)
	var player := AnimationPlayer.new()
	player.name = "AnimationPlayer"
	var lib := AnimationLibrary.new()
	for clip_name in CLIPS:
		var a := Animation.new()
		a.length = CLIPS[clip_name][0]
		a.loop_mode = Animation.LOOP_LINEAR if CLIPS[clip_name][1] else Animation.LOOP_NONE
		var c := a.add_track(Animation.TYPE_VALUE)
		a.track_set_path(c, "SubViewport/Doll:clip")
		a.value_track_set_update_mode(c, Animation.UPDATE_DISCRETE)
		a.track_insert_key(c, 0.0, StringName(clip_name))
		var p := a.add_track(Animation.TYPE_VALUE)
		a.track_set_path(p, "SubViewport/Doll:pose")
		a.track_insert_key(p, 0.0, 0.0)
		a.track_insert_key(p, a.length, 1.0)
		lib.add_animation(clip_name, a)
	player.add_animation_library("", lib)
	add_child(player)
	var ev := PaperDollEquipmentVisuals.new()
	ev.name = "EquipmentVisuals"
	add_child(ev)


func _enter_tree() -> void:
	doll.art_root = art_root
	doll.weapons_root = weapons_root


func _ready() -> void:
	sprite.texture = viewport.get_texture()
	# Each character's rig says where its feet are on the 512 canvas (WP-A.2g).
	var feet := doll.feet()
	sprite.position = Vector3((PaperDoll2D.CANVAS / 2.0 - feet.x) / 256.0, (feet.y - PaperDoll2D.CANVAS / 2.0) / 256.0, 0)
	var n: Node = get_parent()
	while n != null and not n is CharacterBody3D:
		n = n.get_parent()
	_body = n as CharacterBody3D


func _process(_delta: float) -> void:
	var cam_yaw: float
	var cam := get_viewport().get_camera_3d() if get_viewport() != null else null
	if cam != null:
		pivot.global_basis = cam.global_basis.orthonormalized()
	if camera_yaw_override != null:
		cam_yaw = float(camera_yaw_override)
	elif cam != null:
		cam_yaw = yaw_of(cam.global_basis)
	else:
		return
	sector = PaperDoll2D.sector_for(yaw_of(global_basis) - cam_yaw, sector)
	var pick := PaperDoll2D.view_of_sector(sector)
	pick = [doll.drawn_view(pick[0]), pick[1]]
	if pick[0] != doll.view or pick[1] != doll.mirrored:
		doll.set_view(pick[0], pick[1])
	if _body != null:
		doll.speed = Vector2(_body.velocity.x, _body.velocity.z).length()


## Soft elliptical blob shadow on the ground under the feet (draft size 0.7 × 0.4 m).
static func _make_shadow() -> MeshInstance3D:
	var grad := Gradient.new()
	grad.set_color(0, Color(0, 0, 0, 0.45))
	grad.set_color(1, Color(0, 0, 0, 0))
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 64
	tex.height = 64
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_texture = tex
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var plane := PlaneMesh.new()
	plane.size = Vector2(0.7, 0.4)
	var m := MeshInstance3D.new()
	m.name = "Shadow"
	m.mesh = plane
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.position = Vector3(0, 0.01, 0)
	return m


## Yaw in degrees of a basis' forward (-Z), Godot convention (rotation.y).
static func yaw_of(b: Basis) -> float:
	var f := -b.z
	return rad_to_deg(atan2(-f.x, -f.z))


## Telegraph flash (enemies): tints the billboard.
func set_highlight(on: bool) -> void:
	sprite.modulate = Color(1.0, 0.85, 0.4) if on else Color.WHITE
