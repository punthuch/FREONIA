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
 env.ambient_light_energy=.33
 camera.environment=env
 camera.projection=Camera3D.PROJECTION_ORTHOGONAL
 camera.size=3.15
 camera.position=Vector3(0,.905,6)
 for i in 2:
  var light:=DirectionalLight3D.new()
  view.add_child(light)
  light.rotation_degrees=Vector3(-42,32 if i==0 else -145,0)
  light.light_energy=.25 if i==0 else .18
  light.shadow_enabled=i==0
  light.directional_shadow_max_distance=38
  light.light_color=Color("FFEBDC" if i==0 else "FFE59B")
 camera.size=5.3
 camera.position=Vector3(0,.94,7)
 for j in 10:
  var hero:=place(0,Vector3((j%5-2)*1.64,1.16 if j<5 else -1.18,0),PI+.24)
  var eq:=hero.get_node("EquipmentVisuals")
  eq.set_outfit(eq.list_outfits()[j])
  eq.set_weapon(eq.list_weapons()[j%5])
  label("%02d"%((j+1)*10),153+(j%5)*314,459 if j<5 else 906,24,"762037")
 label("F R E O N I A     /     WARRIOR     +     WARDROBE",48,26,24,"762037")
 rect(48,508,1504,2,"CFBFA8")
 await save("equipment_a2b")
 quit()

