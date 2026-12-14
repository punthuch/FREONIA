extends SceneTree
const Rig=preload("res://assets/models/a2/warrior.tscn")
var events:Array=[]
var errors:=0

func _initialize()->void:
 run.call_deferred()

func expect(value:bool,reason:String)->void:
 if not value:
  push_error(reason)
  errors+=1

func run()->void:
 var hero:=Rig.instantiate()
 root.add_child(hero)
 var eq:=hero.get_node("EquipmentVisuals")
 var player:=hero.get_node("AnimationPlayer") as AnimationPlayer
 var hand:=hero.get_node("ForeR/hand_r")
 var other:=Rig.instantiate()
 root.add_child(other)
 eq.visuals_changed.connect(func(slot,id):events.append([slot,id]))
 expect(eq.list_outfits().size()==10 and eq.list_weapons().size()==5,"catalog")
 var pairs:=0
 for outfit:StringName in eq.list_outfits():
  var old:StringName=eq.get_weapon()
  expect(eq.set_outfit(outfit) and eq.get_weapon()==old,"outfit swap")
  for weapon:StringName in eq.list_weapons():
   expect(eq.set_weapon(weapon) and eq.get_outfit()==outfit,"weapon swap")
   var n:=events.size()
   var prop:=hand.get_child(0)
   var skin:Mesh=hero.get_node("Body/Mesh").mesh
   for invalid:StringName in [&"bogus",&"../warrior"]:
    expect(not eq.set_weapon(invalid) and not eq.set_outfit(invalid),"bad id")
   expect(eq.set_outfit(outfit) and eq.set_weapon(weapon) and events.size()==n,"idempotence")
   expect(eq.get_outfit()==outfit and eq.get_weapon()==weapon and hand.get_child_count()==1 and prop==hand.get_child(0) and skin==hero.get_node("Body/Mesh").mesh,"atomic swap")
   var count:=0
   for mesh in hero.find_children("*","MeshInstance3D",true,false):
    if not mesh.visible: continue
    count+=mesh.mesh.surface_get_array_len(0)/3
   expect(count<=3000,"budget")
   for key in ["idle","walk","run","windup","active","recovery","hit","dodge"]:
    player.play(key)
    player.seek(player.current_animation_length*.65,true)
    expect(prop.global_transform.is_finite() and prop.global_transform==hand.global_transform,"anchor")
   pairs+=1
 expect(events.size()==58 and events[0]==[&"weapon",&"hand_wraps_reinforced"] and events[4]==[&"outfit",&"warrior_20"],"signals")
 expect(other.get_node("EquipmentVisuals").get_outfit()==&"warrior_10" and other.get_node("EquipmentVisuals").get_weapon()==&"hand_wraps_basic","isolated")
 for slot in eq.list_slots():
  var current:Dictionary={}
  for key in eq.list_slots(): current[key]=eq.get_piece(key)
  for tier in eq.list_outfits()+[&""]:
   expect(eq.set_piece(slot,tier) and eq.get_piece(slot)==tier,"piece")
   expect(not eq.set_piece(slot,&"bogus") and not eq.set_piece(&"bogus",tier),"unknown")
   for key in current:
    if key!=slot: expect(current[key]==eq.get_piece(key),"independent")
   expect(eq.get_weapon()==&"ngao","weapon persisted")
 var upper:=0
 for slot in eq.list_slots()+[&"face_base"]:
  var maximum:=0
  for kit:Dictionary in eq._kits.values():
   var triangles:=0
   for mesh:Mesh in kit.get(slot,{}).values(): triangles+=mesh.surface_get_array_len(0)/3
   maximum=maxi(maximum,triangles)
  upper+=maximum
 for side in ["ForeR","ForeL"]: upper+=hero.get_node(side+"/Mesh").mesh.surface_get_array_len(0)/3
 var peak:=0
 for id in eq.list_weapons():
  eq.set_weapon(id)
  var tris:=0
  for mesh in hand.find_children("*","MeshInstance3D",true,false): tris+=mesh.mesh.surface_get_array_len(0)/3
  peak=maxi(peak,tris)
 print("Maximum mixed triangles: ",upper+peak)
 expect(upper+peak<=3000,"mixed budget")
 expect(eq.set_weapon(&"") and hand.get_child_count()==0,"empty hands")
 hero.free()
 other.free()
 print("WP-A.2b pairs: ",pairs,", failures: ",errors)
 quit(int(errors>0))

