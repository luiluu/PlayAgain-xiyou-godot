extends SceneTree
## T612 前置：抽对入口（只读）。用法见 抽对.py；必须用临时 HOME 跑，不碰本机存档和设置。
var frames := 0


func _process(_d: float) -> bool:
	frames += 1
	if frames != 2:
		return false
	var here: String = (get_script() as Script).resource_path.get_base_dir()
	var body: GDScript = load(here.path_join("抽对_主体.gd"))
	if body == null or not body.can_instantiate():
		quit(1)
		return true
	root.add_child(body.new())
	return false
