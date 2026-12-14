## Greybox NPC (WP-3.9): a body the player can walk up to and talk to. QuestDirector finds it
## through the `npc` group and reads npc_id; the dialogue comes from the quest step data.
class_name Npc
extends StaticBody3D

@export var npc_id: StringName = &"npc_teacher_warrior"


func _ready() -> void:
	add_to_group(&"npc")
	add_to_group(&"nav_obstacle")
