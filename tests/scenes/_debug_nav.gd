extends SceneTree
func _initialize() -> void:
  var arena = preload("res://scenes/arena/arena_grey.tscn").instantiate()
  root.add_child(arena)
  await process_frame
  await physics_frame
  await physics_frame
  var player = arena.get_node("Player") as CharacterBody3D
  var click = player.get("click_move")
  click.set("test_disable_input", true)
  player.set("test_move_vector", Vector2.ZERO)
  player.global_position = Vector3(-4, 0.9, 0)
  player.velocity = Vector3.ZERO
  var wall := StaticBody3D.new()
  wall.collision_layer = 1
  wall.position = Vector3(0, 1, 0)
  var shape := CollisionShape3D.new()
  var box := BoxShape3D.new()
  box.size = Vector3(1.5, 2.0, 6.0)
  shape.shape = box
  wall.add_child(shape)
  arena.add_child(wall)
  await process_frame
  ArenaNavBake.ensure_region(arena, arena.get_node_or_null("Floor") as Node3D)
  await physics_frame
  await physics_frame
  click.call("set_ground_destination", Vector3(4, 0.9, 0), false)
  await physics_frame
  await physics_frame
  var agent = player.get_node("NavigationAgent3D") as NavigationAgent3D
  var path = agent.get_current_navigation_path()
  print("path_size=", path.size())
  for i in path.size():
    print("  pt", i, "=", path[i])
  print("next=", agent.get_next_path_position(), " final=", agent.get_final_position())
  for i in 120:
    await physics_frame
    if i % 20 == 0:
      path = agent.get_current_navigation_path()
      print("i=", i, " pos=", player.global_position, " wish=", click.call("get_nav_wish"), " next=", agent.get_next_path_position(), " path0=", (path[0] if path.size()>0 else null), " path1=", (path[1] if path.size()>1 else null))
  quit(0)
