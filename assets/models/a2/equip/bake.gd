extends "res://assets/models/a2/build.gd"
# Bake replacement rigid meshes in the A.2 coordinate system.
const DIR = "res://assets/models/a2/equip/"
const METAL = ["AB6940","CE8447","DA9642","B76B35","DCE2EE","E6AE40","C4CADA","E9A82D","F5B237","FFCB45"]
const CLOTH = ["542C26","822524","273047","532923","344058","182237","722529","23314D","282134","7F1828"]
const TRIM = "FFE194"
const RED = "BE162B"
const BLACK = "241D31"
var tier:int
var decorating:=false
var piece_slot:=""
var layers:Dictionary={}
var kit_mode:=true

func tri(a:Vector3,b:Vector3,d:Vector3,color:String)->void:
 if not kit_mode:
  super.tri(a,b,d,color)
  return
 var y:float=(a.y+b.y+d.y)/3
 var slot:=piece_slot
 if not decorating:
  if joint.name.begins_with("Fore"): return
  if joint.name.begins_with("Arm"): slot="arms"
  elif joint.name.begins_with("Leg"): slot="legs" if y<.25 else "bottom"
  elif y>.965: slot="hair" if color==COLORS[0][4] else ("head" if y>1.43 else "face_base")
  elif y>.66: slot="top"
  elif y>.54 or (a.z<-.15 and a.x>.13 and d.x>.13): slot="belt"
  else: slot="bottom"
  if y>.966:
   if color==COLORS[0][0]: color=ivory if tier<4 else CLOTH[tier]
   if color==COLORS[0][4]: color=["41212A","4A2A23","24192B","57322A","371B21","211729","562123","301B38","301721","442129"][tier]
  elif not joint.name.begins_with("Fore"):
   if color==COLORS[0][0]: color=skin if tier==0 and y>.65 else CLOTH[tier]
   if color==COLORS[0][1]: color="46232A" if tier<3 else BLACK
   if color==COLORS[0][2]: color=ivory if tier==0 else METAL[tier]
   if tier==0 and joint.name=="Body" and (a.z<-.18 or b.z<-.18) and y>.67: return
   if tier==0 and joint.name=="Body" and y>.67 and color=="46232A": return
 if not layers.has(slot):
  var layer:=SurfaceTool.new()
  layer.begin(Mesh.PRIMITIVE_TRIANGLES)
  layer.set_material(mat)
  layers[slot]=layer
 st=layers[slot]
 super.tri(a,b,d,color)

func finish()->void:
 decorating=true
 var m:String=METAL[tier]
 if joint.name=="Body":
  piece_slot="hair"
  # Ribbon tails and tied waist.
  for s in [-1,1]:
   form(.28,.19,[[1.167,0,0,.215,.218+s*.07],[1.28,.049,.034,.137,.185+s*.06],[1.462,.056,.028]],[ivory if tier<7 else RED],4)
  piece_slot="belt"
  band(0,.59,0,.253,.075,.207,RED)
  gem(0,.59,-.215,.071,.074,.033,TRIM if tier>0 else ivory,4)
  if tier>0: gem(0,.59,-.24,.037,.045,.022,RED,4)
  if tier>0: gem(.143,.57,-.168,.038,.066,.042,m,4)
  piece_slot="bottom"
  if tier>=2:
   form(0,-.204,[[.203,0,0],[.283,.129,.026],[.543,.087,.026]],[m,CLOTH[tier]],4)
   gem(0,.394,-.231,.051,.111,.011,m,4)
  piece_slot="top"
  if tier>=4:
   for j in 3:
    band(0,.68+j*.064,0,.256+j*.012,.054,.193+j*.006,BLACK if tier>=7 else m)
   gem(0,.811,-.217,.111,.137,.032,TRIM,4)
   gem(0,.811,-.25,.06,.082,.017,RED,4)
  piece_slot="head"
  if tier>0:
   gem(.304,1.483,-.292,.084,.094,.052,m,4)
   gem(.304,1.483,-.337,.041,.052,.019,RED,4)
  if tier==5:
   form(0,0,[[1.425,.505,.507],[1.461,.52,.52],[1.697,.268,.267],[1.75,.083,.083]],[TRIM,BLACK,m],12)
  elif tier>=7:
   for s in [-1,1]:
    form(s*.136,-.367,[[1.43,.074,.028],[1.516,.082,.041,0,s*.034],[1.632+tier*.007,0,0,.094,s*.186]],[m,TRIM],4)
   gem(0,1.51,-.409,.091,.144,.03,TRIM,4)
   gem(0,1.51,-.441,.047,.086,.017,RED,4)
  piece_slot="cape"
  if tier in [1,2,3,4,5]:
   form(0,.163,[[.72-.059*tier,.24,.041,.162],[.761-.059*tier,.242,.041,.152],[.893,.196,.045]],[m,CLOTH[tier]],6)
  if tier>=6:
   for s in [-1,1]:
    var low:=.475-(tier-6)*.105
    form(s*.12,.164,[[low,0,0,.33,s*.33],[low+.113,.208,.041,.289,s*.214],[.706,.186,.054,.091,s*.061],[.912,.131,.042]],[TRIM,RED,"8C1528"],6)
    gem(s*.306,low+.226,.488,.047,.116,.031,TRIM,4)
  piece_slot="effect"
  if tier>0:
   for s in [-1,1]:
    for j in range(1+tier/3):
     gem(s*(.43+.035*j),.4+.27*j,.08,.018+tier*.002,.048+tier*.004,.021,m,4)
  piece_slot="head"
  if tier==9:
   for s in [-1,1]:
    gem(s*.38,1.423,0,.078,.185,.092,m,4)
    gem(s*.38,1.423,-.087,.042,.096,.033,RED,4)
 elif joint.name.begins_with("Arm") and tier>=3:
  piece_slot="arms"
  var x:=joint.position.x
  form(x,0,[[.762,.146,.139],[.792,.151,.148],[.919,.155,.152],[.968,.063,.079]],[TRIM,m,BLACK],6)
  if tier>=6: gem(x*1.35,.921,-.013,.086,.13,.091,m,4)
 elif joint.name.begins_with("Leg") and tier>=1:
  piece_slot="legs"
  var x:=joint.position.x
  form(x,0,[[.004,.123,.163,-.043],[.052,.126,.171,-.043],[.121,.102,.111],[.212,.113,.114],[.236,.119,.116]],[BLACK,CLOTH[tier],BLACK,m],8)
  if tier>=3: gem(x,.189,-.115,.077,.102,.041,m,4)
 for slot:String in layers:
  var node:=MeshInstance3D.new()
  node.name=slot
  node.mesh=layers[slot].commit()
  joint.add_child(node)
  node.owner=root_model
 layers.clear()
 decorating=false

func clips()->void:
 pass

func bake(id:String)->void:
 var package:=PackedScene.new()
 if package.pack(root_model)!=OK or ResourceSaver.save(package,DIR+id+".tscn")!=OK:
  push_error(id)
 print(id," ",count)
 root_model.free()

func _initialize()->void:
 mat.vertex_color_use_as_albedo=true
 mat.vertex_color_is_srgb=true
 mat.diffuse_mode=BaseMaterial3D.DIFFUSE_TOON
 mat.specular_mode=BaseMaterial3D.SPECULAR_DISABLED
 for i in 10:
  tier=i
  count=0
  root_model=Node3D.new()
  root_model.name="Outfit"
  hero(0)
  for pivot in root_model.get_children():
   if pivot.name.begins_with("Fore"): pivot.free()

  bake("warrior_"+str((tier+1)*10))
 kit_mode=false
 decorating=true
 for id:String in ["hand_wraps_basic","hand_wraps_reinforced","staff","sword_single","ngao"]:
  count=0
  root_model=Node3D.new()
  root_model.name="HandProp"
  if id!="hand_wraps_basic":
   part("Ornament")
   if id=="hand_wraps_reinforced":
    band(0,0,0,.121,.127,.121,BLACK)
    for y in [-.063,.063]: band(0,y,0,.127,.026,.127,TRIM)
    gem(0,0,-.122,.056,.064,.018,RED,4)
   else:
    var long_prop:=id=="ngao"
    var bottom:float=-.63 if long_prop else -.185
    var top:float=.71 if long_prop else (.19 if id=="sword_single" else .68)
    band(0,(bottom+top)/2,0,.032,top-bottom,.032,"633024")
    for y in [bottom,top,-.126,.126]: band(0,y,0,.04,.042,.04,TRIM)
    if id=="staff":
     gem(0,.767,0,.068,.111,.068,"B46D39")
    else:
     band(0,top,0,.14,.038,.055,TRIM)
     form(0,0,[[top,.056,.031],[top+.39,.093,.035,0,.05],[top+.614,0,0,0,.158]],["93AABD","E4F5FF"],4)
     gem(0,top,-.049,.042,.076,.025,RED,4)
   super.finish()
   root_model.get_child(0).get_child(0).name="PropMesh"
  bake(id)
 quit()

