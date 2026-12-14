extends SceneTree
func read_png(path:String)->Image:
 var image:=Image.new()
 if image.load_png_from_buffer(FileAccess.get_file_as_bytes(path))!=OK: return null
 return image

func _initialize()->void:
 var errors:=0
 var total:=0
 var root_path:="res://assets/paperdoll/"
 for v:String in ["s","se","e","ne","n"]:
  var files:Array[String]=[]
  for part in ["hips","torso","head","chest"]:
   files.append("warrior/body/%s/%s.png"%[v,part])
  for tier in range(10,101,10):
   for slot in ["top","bottom","cape"]:
    var parts:Dictionary={"top":["chest","upper_arm_l","upper_arm_r"],"bottom":["hips","thigh_l","thigh_r","shin_l","shin_r"],"cape":["cape_root","cape_1","cape_2"]}
    for bone in parts[slot]:
     for suffix in ["","_mask"]:
      files.append("warrior/pieces/warrior_%d/%s/%s/%s%s.png"%[tier,slot,v,bone,suffix])
  var rig:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(root_path+"warrior/rig/"+v+".json"))
  for flip in [false,true]:
   if flip and v in ["s","n"]: continue
   var facing:String={"se":"sw","e":"w","ne":"nw"}[v] if flip else v
   var hand:String="hand_l" if flip else "hand_r"
   var xy:Array=rig.bones[hand].pos
   var sword:=read_png(root_path+"weapons/sword_single/"+facing+".png")
   if sword==null or sword.get_pixel(xy[0],xy[1]).a<0.5:
    push_error("missing grip "+facing)
    errors+=1
  for file in files:
   var img:=read_png(root_path+file)
   if not img or img.get_size()!=Vector2i(512,512) or not img.get_used_rect().has_area():
    push_error(file)
    errors+=1
   total+=1
 print("Art checks: ",total," layers and 8 grips, failures: ",errors)
 quit(int(errors>0))

