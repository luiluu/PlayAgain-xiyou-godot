extends "res://tests/virtual_player/t867_boss_bench.gd"
## 【cc·T915】轮回者·里德（183）首领实战：台子、队友、种子、逐角色记伤害都是 T867 那份，只多三件事——
## 183 当开放、发剑、专属法宝用六道木剑（护甲表外的 8002，T867 按表找不到）。宿傩 172、五条悟 180 照 T867 原样。
## 用法：t915_boss_bench.tscn -- --actors=172,180,183 --floors=28 --seeds=1-10 --out=<jsonl>


func _run() -> void:
	prepare()
	super._run()


static func prepare() -> void:
	XTianqiPlaceholders.unlock_override = {XTianqiReid.ACTOR: true}
	K._own_fabao(0)
	K._own[XTianqiReid.ACTOR] = XTianqiReid.ARMOR


func _equip_actor(s: XState, a: XActor, tpl: String, diff: String, role: String, f: int, lv: int, rng: RandomNumberGenerator, qstream: XRandomStream, preferred_weapon := "") -> Array:
	if int(a.actor_id) == XTianqiReid.ACTOR:
		preferred_weapon = "sword"
	return super(s, a, tpl, diff, role, f, lv, rng, qstream, preferred_weapon)
