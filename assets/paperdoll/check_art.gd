extends SceneTree
func read_png(path:String)->Image:
 if not FileAccess.file_exists(path): return null
 var image:=Image.new()
 if image.load_png_from_buffer(FileAccess.get_file_as_bytes(path))!=OK: return null
 return image

func valid_grip_joint(joint:Variant)->bool:
 if not joint is Dictionary: return false
 var pos:Variant=joint.get("pos")
 if not pos is Array or pos.size()!=2: return false
 for value:Variant in pos:
  if not (value is float or value is int): return false
  if not is_finite(float(value)) or value<0 or value>=512: return false
 return true

func _initialize()->void:
 # Optional smoke check for a new class: -- hunter bow_short
 var args:=OS.get_cmdline_user_args()
 var actor:="warrior" if args.is_empty() else args[0]
 var weapon:="sword_single" if args.is_empty() else args[1] if args.size()==2 else ""
 if not actor.is_valid_identifier() or not weapon.is_valid_identifier() or args.size()>2:
  push_error("Expected a class ID and weapon ID")
  quit(2)
  return
 var tiers:=range(10,101,10) if actor=="warrior" else [10,50,100]
 var errors:=0
 var total:=0
 var grips:=0
 var root_path:="res://assets/paperdoll/"
 for v:String in ["s","se","e","ne","n"]:
  var files:Array[String]=[]
  for part in ["hips","torso","head","chest"]:
   files.append(actor+"/body/%s/%s.png"%[v,part])
  for tier in tiers:
   for slot in ["top","bottom","cape"]:
    var parts:Dictionary={"top":["chest","upper_arm_l","upper_arm_r"],"bottom":["hips","thigh_l","thigh_r","shin_l","shin_r"],"cape":["cape_root","cape_1","cape_2"]}
    for bone in parts[slot]:
     for suffix in ["","_mask"]:
      files.append(actor+"/pieces/"+actor+"_%d/%s/%s/%s%s.png"%[tier,slot,v,bone,suffix])
  var path:=root_path+actor+"/rig/"+v+".json"
  var rig:Variant=JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
  if not (rig is Dictionary and rig.get("bones") is Dictionary and rig.get("view")==v):
   push_error("Invalid rig "+path)
   errors+=1
   continue
  for flip in [false,true]:
   if flip and v in ["s","n"]: continue
   var facing:String={"se":"sw","e":"w","ne":"nw"}[v] if flip else v
   var hand:String="hand_l" if flip else "hand_r"
   var joint:Variant=rig.bones.get(hand)
   if not valid_grip_joint(joint):
    push_error("Invalid joint "+hand+" in "+path)
    errors+=1
    continue
   var xy:Array=joint.pos
   grips+=1
   var carried:=read_png(root_path+"weapons/"+weapon+"/"+facing+".png")
   if carried==null or carried.get_size()!=Vector2i(512,512) or carried.get_pixel(int(xy[0]),int(xy[1])).a<0.5:
    push_error("missing grip "+facing)
    errors+=1
  for file in files:
   var img:=read_png(root_path+file)
   if not img or img.get_size()!=Vector2i(512,512) or not img.get_used_rect().has_area():
    push_error(file)
    errors+=1
   total+=1
 print("Art checks: ",total," layers and ",grips," grips, failures: ",errors)
 quit(int(errors>0))

