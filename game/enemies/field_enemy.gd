## WP-V.4: builds a greybox field enemy (EnemyController + placeholder body) from an enemy@1 file, so a
## scene can spawn any number of them from data. Hits take its HP (CombatActor.takes_damage).
class_name FieldEnemy
extends RefCounted


static func build(def_path: String, tag: String, body_size: Vector3, color: Color, speed: float) -> EnemyController:
	var e := EnemyController.new()
	e.name = "Enemy_" + tag
	e.enemy_def_path = def_path
	e.instance_tag = tag
	e.move_speed = speed
	e.collision_layer = PhysicsLayers.ENEMY_BODY
	var mesh := MeshInstance3D.new()
	mesh.name = "MeshInstance3D"
	var capsule := CapsuleMesh.new()
	capsule.radius = body_size.x * 0.5
	capsule.height = maxf(body_size.y, body_size.x)
	mesh.mesh = capsule
	mesh.position.y = capsule.height * 0.5
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mesh.material_override = mat
	e.add_child(mesh)
	var body := CollisionShape3D.new()
	body.name = "CollisionShape3D"
	var shape := CapsuleShape3D.new()
	shape.radius = body_size.x * 0.5
	shape.height = capsule.height
	body.shape = shape
	body.position.y = capsule.height * 0.5
	e.add_child(body)
	var actor := CombatActor.new()
	actor.name = "CombatActor"
	actor.takes_damage = true
	e.add_child(actor)
	var hurt := Area3D.new()
	hurt.name = "Hurtbox"
	var hurt_shape := CollisionShape3D.new()
	hurt_shape.name = "CollisionShape3D"
	var hs := CapsuleShape3D.new()
	hs.radius = shape.radius + 0.1
	hs.height = shape.height + 0.1
	hurt_shape.shape = hs
	hurt_shape.position.y = body.position.y
	hurt.add_child(hurt_shape)
	e.add_child(hurt)
	var hit := HitboxArea.new()
	hit.name = "Hitbox"
	hit.enemy_strike = true
	var hit_shape := CollisionShape3D.new()
	hit_shape.name = "CollisionShape3D"
	hit_shape.shape = BoxShape3D.new()
	hit.add_child(hit_shape)
	e.add_child(hit)
	return e
