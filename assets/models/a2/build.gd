extends SceneTree
# All dimensions in metres. Each rigid part batches its facets into one surface.
const IDS = ["warrior","hunter","sorcerer","sage","artisan","soldier_spear","training_dummy","yard"]
const NAMES = ["WarriorModel","HunterModel","SorcererModel","SageModel","ArtisanModel","SoldierSpearModel","TrainingDummyModel","YardModel"]
const COLORS = [
 ["CF352B","762037","FFD16A","FFF1CC","242034"],
 ["14886A","124548","F4BB4F","C5DF78","252338"],
 ["484AC0","282255","FABF55","67ECEB","191932"],
 ["FFF1CA","B55729","FFBB35","64AD91","573333"],
 ["DB842F","643231","F6BC64","5DCAC6","293443"],
 ["684C70","302C49","DE9958","D73D35","242137"]]
const OUT = "res://assets/models/a2/"
var st: SurfaceTool
var mat := StandardMaterial3D.new()
var count := 0
var root_model: Node3D
var joint: Node3D
var c: Array
var skin := "DD8858"
var ink := "271C2A"
var ivory := "FFF3D8"

func part(label:String, pivot:=Vector3.ZERO) -> void:
 joint=Node3D.new()
 joint.name=label
 root_model.add_child(joint)
 joint.owner=root_model
 joint.position=pivot
 st=SurfaceTool.new()
 st.begin(Mesh.PRIMITIVE_TRIANGLES)
 st.set_material(mat)

func finish() -> void:
 var piece:=MeshInstance3D.new()
 piece.name="Mesh"
 piece.mesh=st.commit()
 joint.add_child(piece)
 piece.owner=root_model

func tri(a:Vector3,b:Vector3,d:Vector3,color:String) -> void:
 var n:=(d-a).cross(b-a)
 if n.length_squared()<1e-16: return
 st.set_normal(n.normalized())
 st.set_color(Color(color))
 for v:Vector3 in [a,b,d]: st.add_vertex(v-joint.position)
 count+=1

# Cross sections [height, radius x, radius z, z offset, x offset].
func form(x:float,z:float,rows:Array,col:Array,sides:=8,angle:=0.0) -> void:
 var prev:Array[Vector3]=[]
 for k in rows.size():
  var row:Array=rows[k]
  var ring:Array[Vector3]=[]
  for i in sides:
   var t:float=TAU*(i+0.5)/sides+angle
   ring.append(Vector3(x+row[1]*sin(t)+(row[4] if row.size()>4 else 0),row[0],z-row[2]*cos(t)+(row[3] if row.size()>3 else 0)))
  var paint:String=col[clampi(k-1,0,col.size()-1)]
  if k>0:
   for i in sides:
    tri(prev[i-1],prev[i],ring[i],paint)
    tri(prev[i-1],ring[i],ring[i-1],paint)
  if k==0 or k==rows.size()-1:
   for i in range(2,sides):
    if k==0: tri(ring[0],ring[i],ring[i-1],paint)
    else: tri(ring[0],ring[i-1],ring[i],paint)
  prev=ring

func band(x:float,y:float,z:float,w:float,h:float,d:float,color:String,n:=8) -> void:
 form(x,z,[[y-h/2,w,d],[y+h/2,w,d]],[color],n)

func gem(x:float,y:float,z:float,w:float,h:float,d:float,color:String,n:=6) -> void:
 form(x,z,[[y-h,0,0],[y,w,d],[y+h,0,0]],[color],n,PI/n)

func hero(id:int) -> void:
 c=COLORS[id]
 var base:String=c[0]
 var dark:String=c[1]
 var gold:String=c[2]
 var pop:String=c[3]
 var hair:String=c[4]
 var flesh:String=[skin,"B96844","DA8862","CE794A","E59561","AF6345"][id]
 part("Body",Vector3(0,.55,0))
 form(0,0,[[.36,.26,.18],[.4,.27,.19],[.58,.205,.165],[.87,.28,.185],[.94,.18,.145],[1.06,.12,.12]],[gold,dark,base,base,flesh])
 form(0,0,[[.54,.232,.18],[.575,.236,.19],[.64,.235,.187],[.66,.23,.182]],[gold,dark,gold])
 gem(0,.6,-.184,.068,.078,.028,gold,4)
 gem(0,.6,-.208,.036,.042,.016,pop,4)
 form(0,-.17,[[.657,.054,.021,0,-.11],[.9,.065,.028,0,.145],[.94,.055,.025,.035,.17]],[dark,gold],4)
 for i in 3: gem(.01+i*.044,.765+i*.043,-.197,.018,.023,.009,gold,4)
 form(.164,-.168,[[.24,.06,.019,-.05,.075],[.28,.061,.019,-.05,.07],[.55,.048,.024]],[gold,base],4)
 # Rounded face, hair cap and two-tone tied cloth
 form(0,0,[[.997,.15,.16,-.045],[1.06,.286,.264,-.035],[1.18,.373,.351],[1.43,.384,.36],[1.56,.304,.28]],[flesh],12)
 form(0,.044,[[1.06,.241,.21,.063],[1.28,.394,.349,.045],[1.455,.42,.419],[1.59,.36,.355],[1.68,.215,.21],[1.71,0,0]],[hair],12)
 form(0,.039,[[1.405,.421,.43],[1.436,.427,.437],[1.497,.43,.439],[1.515,.42,.43]],[gold,base,dark],12)
 for s in [-1,1]:
  gem(s*.36,1.19,0,.071,.102,.065,flesh)
  gem(s*.38,1.109,-.013,.026,.049,.025,gold,4)
  form(s*.332,-.149,[[1.17,0,0],[1.31,.058,.086],[1.44,.069,.108]],[hair],6)
  # eye whites, dark lashes, amber lower iris and catchlight
  var x:float=s*.138
  form(x,-.327,[[1.137,.044,.02],[1.165,.077,.036],[1.268,.078,.035],[1.286,.065,.03]],[ivory,ivory,ink],8)
  form(x,-.358,[[1.143,.028,.016],[1.17,.053,.019],[1.264,.053,.019],[1.278,.044,.015]],["924734",ink,ink],8)
  gem(x+.016,1.244,-.38,.017,.021,.009,"FFFFFF")
  gem(s*.221,1.13,-.296,.044,.017,.016,"C86045")
  form(x,-.35,[[1.313,.008,.01,0,-s*.075],[1.346,.082,.019,0,s*.004],[1.365,.017,.01,0,s*.063]],[ink],4)
  if id in [0,1,4]: gem(s*.081,1.39,-.354,.067,.065,.038,hair,4)
 gem(0,1.094,-.309,.042,.009,.01,ink,4)
 gem(0,1.459,-.404,.053,.06,.018,gold,4)
 gem(0,1.459,-.422,.025,.033,.01,dark,4)
 if id in [2,3]:
  form(0,0,[[.139,.297,.205],[.181,.31,.211],[.216,.302,.206],[.544,.238,.19]],[gold,pop,base],12)
  for s in [-1,1]:
   gem(.128*s,.334,-.183,.049,.109,.021,gold,4)
 if id==1:
  for j in 3:
   gem(0,.657,.316,.114-.028*j,.165-.04*j,.023+j*.008,[gold,dark,pop][j],4)
 if id==4:
  band(0,.743,.215,.251,.308,.091,dark,4)
  band(0,.802,.225,.257,.05,.099,gold,4)
  gem(0,.758,.304,.058,.069,.032,pop,4)
 if id in [0,3]:
  form(0,.115,[[1.61,.099,.105],[1.68,.1,.11],[1.755,.145,.15],[1.8,.08,.083]],[gold,hair,hair])
  if id==3:
   for i in 9: gem(.205*cos(PI*i/8),.925-.183*sin(PI*i/8),-.204,.039,.039,.039,dark)
   gem(0,.693,-.214,.048,.074,.03,pop)
 elif id==1:
  form(0,.05,[[1.453,.46,.47],[1.48,.5,.5],[1.71,.272,.29],[1.8,0,0]],[gold,base,dark],12)
  for i in 3: form(.305,.05,[[1.46,0,0],[1.6,.052,.04,.05,.08],[1.71+i*.06,0,0,.13,.16-i*.07]],[pop],4)
  form(0,.169,[[.31,.34,.065,.113],[.36,.338,.064,.108],[.918,.227,.056]],[gold,base])
 elif id==2:
  form(0,.165,[[.59,.27,.118,.126],[1.18,.39,.237],[1.46,.383,.238]],[hair])
  for s in [-1,1]:
   gem(s*.26,1.634,0,.093,.176,.117,base,4)
   gem(s*.26,1.646,-.1,.047,.104,.04,pop,4)
   gem(s*.374,1.003,-.026,.038,.095,.03,pop,4)
 elif id==4:
  for s in [-1,1]:
   band(s*.16,1.514,-.353,.137,.183,.078,dark)
   band(s*.16,1.516,-.378,.111,.15,.07,gold)
   band(s*.16,1.518,-.393,.093,.119,.068,"2F525D")
   gem(s*.16+.023,1.536,-.464,.04,.026,.01,pop)
  band(0,.45,-.195,.194,.202,.022,dark,4)
  gem(0,.45,-.218,.063,.065,.02,gold,4)
 else:
  form(0,.02,[[1.43,.449,.45],[1.475,.451,.45],[1.681,.305,.31],[1.759,.125,.12],[1.85,0,0]],[gold,dark,base,gold],12)
  gem(0,1.563,-.402,.092,.142,.047,gold,4)
  gem(0,1.563,-.443,.044,.081,.026,pop,4)
 finish()
 for s in [-1,1]:
  var x:float=s*.145
  part("LegL" if s==-1 else "LegR",Vector3(x,.429,0))
  form(x,0,[[0,.109,.15,-.046],[.048,.117,.158,-.045],[.105,.09,.098],[.198,.095,.091],[.344,.105,.106]],[dark,flesh,ivory,flesh])
  form(x,0,[[.251,.132,.136],[.287,.139,.144],[.45,.131,.15]],[gold,base])
  finish()
  x=s*.299
  part("ArmL" if s==-1 else "ArmR",Vector3(x,.859,0))
  form(x,0,[[.565,.084,.085,-.038],[.717,.092,.102],[.752,.113,.117],[.79,.116,.119],[.902,.108,.108],[.931,.05,.059]],[flesh,gold,dark,base,gold])
  var guard:=id==0
  var y:=.83 if guard else .54
  var z:=-.317 if guard else -.197
  if guard:
   gem(x+s*.118,.755,.019,.055,.071,.044,base)
   finish()
   part("ForeL" if s==-1 else "ForeR",Vector3(x,.601,-.06))
   form(x,0,[[.58,.084,.089,-.065],[y-.025,.094,.097,z+.037]],[ivory])
  else: form(x,0,[[.505,.087,.088,-.174],[.63,.09,.09,-.045]],[dark])
  form(x,z,[[y-.072,.085,.086],[y,.116,.113],[y+.091,.103,.099],[y+.117,.055,.06]],[gold,ivory if guard else flesh,ivory if guard else flesh])
  if guard:
   band(x,y+.033,z,.117,.014,.115,"DBC297")
  if id==5 and s==1:
   form(.394,-.198,[[.03,.023,.023],[1.393,.023,.023],[1.493,.04,.04],[1.633,.078,.051],[1.847,0,0]],["603331",gold,pop,"DFE5E6"],6)
  finish()
 if id==0: clips()

func clips() -> void:
 var player:=AnimationPlayer.new()
 player.name="AnimationPlayer"
 root_model.add_child(player)
 player.owner=root_model
 var lib:=AnimationLibrary.new()
 player.add_animation_library("",lib)
 # Pose channels: hip lift, lean, twist, left/right shoulder, stride, fist reach, sidestep
 var rest:=[0,0,0,0,0,0,0,0]
 var coil:=[-.05,-.09,-.45,.19,-.15,0,.075,0]
 var strike:=[-.018,-.18,.42,.13,-.12,0,-.325,0]
 var data:={
  "idle":[1.6,rest,[.018,0,.045,.054,.06,0,0,0],rest],
  "walk":[.88,[0,0,0,.36,-.36,-.44,0,0],[.026,0,0,0,0,0,0,0],[0,0,0,-.36,.36,.44,0,0],[.026,0,0,0,0,0,0,0],[0,0,0,.36,-.36,-.44,0,0]],
  "run":[.56,[.04,-.27,0,.68,-.68,-.86,0,0],[0,-.2,0,0,0,0,0,0],[.04,-.27,0,-.68,.68,.86,0,0],[0,-.2,0,0,0,0,0,0],[.04,-.27,0,.68,-.68,-.86,0,0]],
  "windup":[.16,rest,coil],"active":[.09,coil,strike,strike],"recovery":[.24,strike,rest],
  "dodge":[.38,rest,[-.155,-.44,.24,.42,.35,.24,0,.18],rest],
  "hit":[.32,rest,[-.06,.37,-.21,-.52,-.42,0,0,0],[-.08,-.21,0,.1,.1,0,0,0],rest]}
 for key:String in data:
  var frames:Array=data[key]
  var anim:=Animation.new()
  anim.length=frames[0]
  if key in ["idle","walk","run"]: anim.loop_mode=Animation.LOOP_LINEAR
  for label:String in ["Body","ArmL","ArmR","LegL","LegR","ForeL","ForeR"]:
   var pos:=anim.add_track(Animation.TYPE_POSITION_3D)
   var rot:=anim.add_track(Animation.TYPE_ROTATION_3D)
   anim.track_set_path(pos,NodePath(label))
   anim.track_set_path(rot,NodePath(label))
   var origin:Vector3=root_model.get_node(label).position
   for i in range(1,frames.size()):
    var f:Array=frames[i]
    var time:=anim.length*(i-1)/(frames.size()-2)
    var p:=origin
    var tilt:=Vector3.ZERO
    if label.begins_with("Leg"):
     tilt.x=f[5] if label=="LegL" else -f[5]
     p.y+=maxf(0,f[0]-.02)
    else:
     tilt=Vector3(f[1],f[2],0)
     p=Basis.from_euler(tilt)*(origin-Vector3.UP*.55)+Vector3(f[7],.55+f[0],0)
     if label.begins_with("Arm") or label.begins_with("Fore"):
      var right:=label.ends_with("R")
      var shoulder:=Vector3(origin.x,.859,0)
      var bend:float=f[4]-f[6]*4.85 if right else f[3]
      var upper:=Basis.from_euler(tilt)*Basis(Vector3.RIGHT,bend)
      p=Basis.from_euler(tilt)*(shoulder-Vector3.UP*.55)+Vector3(f[7],.55+f[0],0)+upper*(origin-shoulder)
      if label.begins_with("Fore") and right: upper=upper*Basis(Vector3.RIGHT,f[6]*6.6)
      tilt=upper.get_euler()
    anim.position_track_insert_key(pos,time,p)
    anim.rotation_track_insert_key(rot,time,Quaternion.from_euler(tilt))
  lib.add_animation(key,anim)

func dummy() -> void:
 part("Straw")
 for i in 2:
  band(0,.063,0,.735 if i==0 else .13,.126,.13 if i==0 else .565,"61382C",4)
 band(0,.694,0,.119,1.29,.119,"874634")
 band(0,1.014,0,.735,.162,.124,"894535",4)
 for s in [-1,1]:
  for j in 3: band(s*(.461-.046*j),1.014,0,.029,.19,.149,"E3AD5E",4)
 form(0,0,[[.366,.308,.26],[.57,.257,.237],[1.121,.31,.274],[1.215,.206,.2]],["BA7237","DDA34D","FFE28A"],12)
 form(0,0,[[1.213,.182,.173],[1.317,.321,.304],[1.612,.317,.29],[1.74,.19,.18]],["B57337","F7C76F","E7A049"],12)
 for y in [.571,.64,1.12,1.19]: band(0,y,0,.31,.048,.279,"703C2C",12)
 band(0,1.551,0,.333,.098,.315,"C52F28",12)
 for s in [-1,1]:
  for a in [-1,1]: form(s*.12,-.291,[[1.334,.023,.016,0,-a*.05],[1.456,.023,.016,0,a*.05]],[ink],4)
 for i in 4:
  var r:=.214-i*.048
  gem(0,.879,-.27-i*.022,r,r,.036,"B82726" if i%2==0 else ivory,12)
 for i in 25:
  var t:=TAU*i/25
  gem(.274*sin(t),.483,.245*cos(t),.031,.157,.031,"EFB854" if i%2 else "CB8138",4)
 finish()

func yard() -> void:
 part("Court")
 band(0,-.1,0,14.142136,.2,14.142136,"B7754A",4)
 for s in [-1,1]:
  for u in [-1,1]:
   var x:float=s*9.5
   var z:float=u*9.5
   form(x,z,[[0,.266,.266],[.31,.265,.265],[.38,.179,.179],[1.71,.179,.179],[1.76,.222,.222],[1.88,.222,.222],[2.03,0,0]],["653833","E4AE52","874131","FCCE64","6F3028","CF4A28"])
   for i in 3:
    var color:String=["199488","F6BB34","CF3023"][i]
    band(x,1.15+i*.13,z,.193,.129,.193,color)
    form(x,z-u*.191,[[.56+i*.093,.05,.026,0,s*(i-1)*.213],[.89,.063,.035,0,s*(i-1)*.134],[1.22,.065,.03]],[color],4)
   for j in 11:
    gem(x+.211*cos(j*PI/10),1.55-.242*sin(j*PI/10),z-u*.204,.052,.064,.049,ivory if j%5 else "FF9323",4)
 finish()
 # Tileable fine earth grain over the vertex colour.
 var ground:=joint.get_child(0) as MeshInstance3D
 var dirt:=ShaderMaterial.new()
 dirt.shader=Shader.new()
 dirt.shader.code="""shader_type spatial;
render_mode diffuse_toon,specular_disabled;
varying vec3 local;
void vertex(){local=VERTEX;}
float grain(vec2 p){vec3 q=fract(vec3(p.xyx)*.1031);q+=dot(q,q.yzx+33.33);return fract((q.x+q.y)*q.z);}
float noise2(vec2 p){vec2 i=floor(p),f=smoothstep(vec2(0.),vec2(1.),fract(p));return mix(mix(grain(i),grain(i+vec2(1,0)),f.x),mix(grain(i+vec2(0,1)),grain(i+1.),f.x),f.y);}
void fragment(){
 ALBEDO=COLOR.rgb;

 if(local.y<=0.0001){
 vec2 p=local.xz;
 float n=noise2(p*2.)*.25+noise2(p*15.)*.12+noise2(p*98.)*.08;
 float r=length(p)+.02*n;
 float line=min(abs(r-6.8),abs(r-1.8));
 ALBEDO*=.72+n;
 ALBEDO=mix(ALBEDO,vec3(.98,.69,.39),(.9-n)*(1.-smoothstep(.02,.047,line)));
 }
}"""
 ground.material_override=dirt

func _initialize() -> void:
 mat.vertex_color_use_as_albedo=true
 mat.vertex_color_is_srgb=true
 mat.diffuse_mode=BaseMaterial3D.DIFFUSE_TOON
 mat.specular_mode=BaseMaterial3D.SPECULAR_DISABLED
 for id in IDS.size():
  count=0
  root_model=Node3D.new()
  root_model.name=NAMES[id]
  if id<6: hero(id)
  elif id==6: dummy()
  else: yard()
  print(IDS[id]," triangles ",count)
  var packed:=PackedScene.new()
  if packed.pack(root_model)!=OK or ResourceSaver.save(packed,OUT+IDS[id]+".tscn")!=OK:
   quit(1)
   return
  root_model.free()
 quit()

