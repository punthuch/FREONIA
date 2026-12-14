extends "res://assets/paperdoll/check_art.gd"

func _initialize()->void:
 var invalid:Array=[null,1,{},{"pos":null},{"pos":"xy"},{"pos":[]},{"pos":[1]},
  {"pos":[1,2,3]},{"pos":["1",2]},{"pos":[0,false]},{"pos":[null,1]},
  {"pos":[-0.1,2]},{"pos":[1,-1]},{"pos":[512,1]},{"pos":[1,512]},
  {"pos":[NAN,1]},{"pos":[1,INF]}]
 var valid:Array=[{"pos":[0,0]},{"pos":[511,511]},JSON.parse_string('{"pos":[2.5,511.9]}')]
 var failures:=0
 for joint:Variant in invalid+valid:
  if valid_grip_joint(joint)!=valid.has(joint):
   push_error("Unexpected grip validation for "+str(joint))
   failures+=1
 print("Grip cases: ",invalid.size()+valid.size(),", failures: ",failures)
 quit(int(failures>0))
