extends SceneTree
const Art=preload("res://assets/models/a2/build.gd")
const TH=["นักรบ","นายพราน","หมออาคม","นักพรต","นายช่าง"]
var view:=SubViewport.new()
var font:=SystemFont.new()
var camera:=Camera3D.new()
var stage:=Node3D.new()
var ui:=CanvasLayer.new()
var env:=Environment.new()

func _initialize()->void:
 render.call_deferred()

func label(s:String,x:int,y:int,size:int,color:String)->void:
 var l:=Label.new()
 l.text=s
 l.add_theme_font_override("font",font)
 l.add_theme_font_size_override("font_size",size)
 l.modulate=Color(color)
 l.position=Vector2(x,y)
 ui.add_child(l)

func rect(x:int,y:int,w:int,h:int,color:String)->void:
 var r:=ColorRect.new()
 r.color=Color(color)
 r.position=Vector2(x,y)
 r.size=Vector2(w,h)
 ui.add_child(r)

func place(id:int,p:Vector3,angle:float)->Node3D:
 var obj:Node3D=load(Art.OUT+Art.IDS[id]+".tscn").instantiate()
 stage.add_child(obj)
 obj.position=p
 obj.rotation.y=angle
 return obj

func save(file:String)->void:
 await process_frame
 await RenderingServer.frame_post_draw
 var img:=view.get_texture().get_image()
 if img.save_png("res://assets/concept/"+file+".png")!=OK: quit(1)
 img.resize(800,500,Image.INTERPOLATE_LANCZOS)
 img.save_png("user://"+file+".png")
 print(file," ",OS.get_user_data_dir())
 for child in stage.get_children()+ui.get_children(): child.free()

func render()->void:
 view.size=Vector2i(1600,1000)
 view.msaa_3d=Viewport.MSAA_4X
 view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
 root.add_child(view)
 view.add_child(stage)
 view.add_child(ui)
 view.add_child(camera)
 font.font_names=PackedStringArray(["Tahoma"])
 font.font_weight=700
 env.background_mode=Environment.BG_COLOR
 env.background_color=Color("F6EDDC")
 env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
 env.ambient_light_color=Color("FFEEE3")
 env.ambient_light_energy=.43
 camera.environment=env
 camera.projection=Camera3D.PROJECTION_ORTHOGONAL
 camera.size=3.15
 camera.position=Vector3(0,.905,6)
 for i in 2:
  var light:=DirectionalLight3D.new()
  view.add_child(light)
  light.rotation_degrees=Vector3(-42,32 if i==0 else -145,0)
  light.light_energy=.42 if i==0 else .24
  light.shadow_enabled=i==0
  light.directional_shadow_max_distance=38
  light.light_color=Color("FFEBDC" if i==0 else "FFE59B")
 for id in 5:
  var accent:String=Art.COLORS[id][1]
  rect(0,0,1600,10,accent)
  label("F R E O N I A     /     CHARACTER DESIGN                                      A.2    •    0"+str(id+1)+"   /   05",64,40,21,accent)
  label(TH[id],60,72,64,"282335")
  label(Art.IDS[id].to_upper(),1110,90,43,accent)
  rect(65,175,1470,2,"CFBFA8")
  for j in 4:
   var x:float=(j-1.5)*1.21
   place(id,Vector3(x,0,0),[PI,PI/2,0.,PI+.71][j])
   label(["01    FRONT","02    SIDE","03    BACK","04    THREE-QUARTER"][j],131+j*384,810,18,accent)
   if j<3: rect(415+384*j,225,1,523,"E2D5BE")
  rect(65,785,1470,2,accent)
  label("MATERIALS",65,917,21,accent)
  for k in 5:
   var col:String=Art.COLORS[id][k]
   rect(265+k*256,906,98,53,col)
   label("#"+col,380+k*256,919,18,"352E40")
  await save(Art.IDS[id])
 camera.size=2.95
 for i in 4:
  var fighter:=place(0,Vector3((i-1.5)*1.14,0,0),PI*.59)
  var clip:String=["idle","windup","active","recovery"][i]
  var player:=fighter.get_node("AnimationPlayer") as AnimationPlayer
  player.play(clip)
  player.seek(player.current_animation_length*(.5 if i==3 else .95),true)
  player.pause()
  label(clip.to_upper(),118+i*389,861,26,"762037")
 label("F R E O N I A    /    WARRIOR     +     PUNCH",62,55,27,"762037")
 await save("punch")
 for i in 2:
  place(7,Vector3.ZERO,0)
  place(0,Vector3(-1.16,0,0),PI+.42)
  place(6,Vector3(0,0,-.41),PI+.35)
  place(5,Vector3(1.13,0,0),PI-.48)
  camera.size=3.02 if i==0 else 23.5
  camera.position=Vector3(.14,2.27,6) if i==0 else Vector3(10,23,17)
  camera.look_at(Vector3(0,.93,0) if i==0 else Vector3.ZERO)
  await save("preview_close" if i==0 else "preview_iso")
 quit()

