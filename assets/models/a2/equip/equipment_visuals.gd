class_name EquipmentVisuals
extends Node
## Visual layer only. Keep the original animated pivots and swap mesh resources.
signal visuals_changed(slot: StringName, id: StringName)
const PATH := "res://data/defs/visual/equipment_visuals.json"
const PARTS := ["Body","ArmL","ArmR","LegL","LegR"]
var _catalog:Dictionary={}
const SLOTS:Array[StringName]=[&"hair",&"head",&"top",&"arms",&"belt",&"bottom",&"legs",&"cape",&"effect"]
var _pieces:Dictionary={}
var _kits:Dictionary={}
var _layers:Dictionary={}
var _weapon:StringName
var _prop:Node3D

func _ready()->void:
 var parsed:Variant=JSON.parse_string(FileAccess.get_file_as_string(PATH))
 if not parsed is Dictionary or parsed.get("schema")!="equipvis@1":
  push_error("Missing equipment visuals")
  return
 _catalog=parsed
 for id in list_outfits():
  var rig:=_instance("outfits",id)
  if not rig: return
  var kit:Dictionary={}
  for pivot in rig.get_children():
   for layer in pivot.get_children():
    var key:=StringName(layer.name)
    if not kit.has(key): kit[key]={}
    kit[key][pivot.name]=layer.mesh
  _kits[id]=kit
  rig.free()
 for part:String in PARTS:
  get_parent().get_node(part+"/Mesh").visible=false
 _apply(&"face_base",_catalog.default_outfit)
 set_outfit(_catalog.default_outfit)
 set_weapon(_catalog.default_weapon)

func list_outfits()->Array[StringName]:
 return _ids("outfits")

func list_weapons()->Array[StringName]:
 return _ids("weapons")

func _ids(group:String)->Array[StringName]:
 var result:Array[StringName]=[]
 for key:String in _catalog.get(group,{}):
  result.append(StringName(key))
 return result

func get_outfit()->StringName:
 var look:=get_piece(SLOTS[0])
 for slot in SLOTS:
  if look!=get_piece(slot): return &""
 return look

func get_weapon()->StringName:
 return _weapon

func _instance(group:String,id:StringName)->Node3D:
 var entry:Dictionary=_catalog.get(group,{}).get(String(id),{})
 if entry.is_empty(): return null
 var scene:=load(entry.scene) as PackedScene
 return scene.instantiate() as Node3D if scene else null

func list_slots()->Array[StringName]:
 return SLOTS.duplicate()

func get_piece(slot:StringName)->StringName:
 return _pieces.get(slot,&"")

func _apply(slot:StringName,look:StringName)->void:
 var kit:Dictionary=_kits[look if look!=&"" else StringName(_catalog.default_outfit)]
 var meshes:Dictionary=kit.get(slot,{})
 if look==&"" and slot in [&"cape",&"effect"]: meshes={}
 if not _layers.has(slot): _layers[slot]={}
 var nodes:Dictionary=_layers[slot]
 for part:String in PARTS:
  if meshes.has(part):
   if not nodes.has(part):
    var node:=MeshInstance3D.new()
    node.name="Wear_"+slot
    get_parent().get_node(part).add_child(node)
    nodes[part]=node
   nodes[part].mesh=meshes[part]
   nodes[part].visible=true
  elif nodes.has(part):
   nodes[part].visible=false
   nodes[part].mesh=null

func set_piece(slot:StringName,tier_id:StringName)->bool:
 if not SLOTS.has(slot) or (tier_id!=&"" and not _kits.has(tier_id)): return false
 if _pieces.get(slot)==tier_id: return true
 _apply(slot,tier_id)
 _pieces[slot]=tier_id
 visuals_changed.emit(slot,tier_id)
 return true

func set_outfit(outfit_id:StringName)->bool:
 if outfit_id!=&"" and not _kits.has(outfit_id): return false
 var changed:=false
 for slot in SLOTS:
  if _pieces.get(slot)!=outfit_id:
   _apply(slot,outfit_id)
   _pieces[slot]=outfit_id
   changed=true
 if changed: visuals_changed.emit(&"outfit",outfit_id)
 return true

func set_weapon(weapon_id:StringName)->bool:
 if weapon_id==_weapon: return true
 if weapon_id==&"":
  if _prop: _prop.free()
  _prop=null
  _weapon=weapon_id
  visuals_changed.emit(&"weapon",weapon_id)
  return true
 var item:=_instance("weapons",weapon_id)
 if not item: return false
 var socket:String=_catalog.weapons[String(weapon_id)].socket
 var anchor:=get_parent().get_node_or_null(_catalog.sockets[socket]) as Node3D
 if not anchor:
  item.free()
  return false
 if _prop: _prop.free()
 anchor.add_child(item)
 _prop=item
 _weapon=weapon_id
 visuals_changed.emit(&"weapon",weapon_id)
 return true

