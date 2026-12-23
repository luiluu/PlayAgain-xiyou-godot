extends SceneTree
## T612 前置：启封战斗取数入口（只读）。用法见 调怪表.py；必须用临时 HOME 跑，不碰本机存档和设置。
var frames := 0


func _process(_d: float) -> bool:
	frames += 1
	if frames != 2:
		return false
	var here: String = (get_script() as Script).resource_path.get_base_dir()
	var body: GDScript = load(here.path_join("取数_主体.gd"))
	if body == null or not body.can_instantiate():
		quit(1)
		return true
	var a := OS.get_cmdline_user_args()
	body.new().run(a[0], a[1])
	quit(0)
	return true
