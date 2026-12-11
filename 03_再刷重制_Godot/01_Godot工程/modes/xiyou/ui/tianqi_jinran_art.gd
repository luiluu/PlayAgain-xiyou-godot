class_name XTianqiJinranArt
extends RefCounted

const ROOT := "res://content/tianqi/jinran/"
static var _textures: Dictionary = {}


static func texture(file: String) -> Texture2D:
	if not _textures.has(file):
		var path := ROOT + file + ".png"
		if ResourceLoader.exists(path):
			_textures[file] = load(path)
	return _textures.get(file)


static func tier(t: int) -> Texture2D:
	return texture("tier_%d" % clampi(t, 1, XTianqiJinran.MAX_TIER))


static func overlay(item: Dictionary, s: XState) -> Texture2D:
	if not XTianqiJinran.is_benming(s, item):
		return null
	return tier(int(XTianqiJinran.state_of(item).tier))
