extends SceneTree
const Art=preload("res://assets/models/a2/build.gd")
var failures:int=0

func check(ok:bool,what:String)->void:
 if not ok:
  push_error(what)
  failures+=1

func _initialize()->void:
 for id in Art.IDS.size():
  var file:String=Art.OUT+Art.IDS[id]+".tscn"
  var packed:=load(file) as PackedScene
  if not packed:
   check(false,file)
   continue
  var model:=packed.instantiate() as Node3D
  check(model.name==Art.NAMES[id],file+" root")
  var total:int=0
  var bounds:=AABB()
  for part in model.find_children("*","MeshInstance3D"):
   total+=part.mesh.surface_get_array_len(0)/3
   var box:AABB=part.get_parent().transform*part.get_aabb()
   bounds=bounds.merge(box) if bounds.has_volume() else box
  check(total>0 and total<=3000,file+" triangle budget")
  check(is_equal_approx(bounds.end.y,[1.8,1.83,1.81,1.8,1.71,1.85,1.74,2.03][id]),file+" height "+str(bounds.end.y))
  if id==7: check(absf(bounds.size.x-20)<.001 and absf(bounds.size.z-20)<.001,"yard")
  else: check(absf(bounds.position.y)<.001,file+" pivot")
  if id==0:
   var player:=model.get_node("AnimationPlayer") as AnimationPlayer
   for key in ["idle","walk","run","windup","active","recovery","dodge","hit"]:
    var clip:=player.get_animation(key)
    check(clip!=null and clip.get_track_count()==14,key)
    for i in clip.get_track_count():
     check(model.has_node(clip.track_get_path(i)),key+" path")
   var seq:=["idle","windup","active","recovery","idle"]
   for k in 4:
    var a:=player.get_animation(seq[k])
    var b:=player.get_animation(seq[k+1])
    for i in a.get_track_count():
     check(a.track_get_key_value(i,a.track_get_key_count(i)-1).is_equal_approx(b.track_get_key_value(i,0)),seq[k]+" transition")
  model.free()
 print("WP-A.2 failures: ",failures)
 quit(int(failures>0))

