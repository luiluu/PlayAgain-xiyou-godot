extends Node
## 自动更新第①批：版本清单验签与判断（XUpdateCheck）、读清单（XUpdateClient，用假的 fetcher，不联网）、检查更新页（XUpdatePage）。
## 只写 user://_test_update_check/，跑完删掉。

const DIR := "user://_test_update_check"
var results: Array = []
var _served := {}   # url → 字节
var _asked: Array = []

func _ready() -> void:
	if has_meta("runner"):
		_run.call_deferred()
		return
	var runner := Node.new()
	runner.set_script(get_script())
	runner.set_meta("runner", true)
	get_tree().root.add_child.call_deferred(runner)

func _check(name: String, ok: bool) -> void:
	results.append({"name": name, "passed": ok})
	if not ok:
		print("FAIL " + name)

func _send(action: String) -> void:
	var e := InputEventAction.new()
	e.action = action
	e.pressed = true
	Input.parse_input_event(e)
	var up := InputEventAction.new()
	up.action = action
	up.pressed = false
	Input.parse_input_event(up)


func _frames(n: int) -> void:
	for i in range(n):
		await get_tree().process_frame

func _fake_fetch(url: String) -> PackedByteArray:
	_asked.append(url)
	await get_tree().process_frame
	return _served.get(url, PackedByteArray())

func _manifest(code: int, base: int, patch_code := 0, extra := {}) -> Dictionary:
	var d := {"schema": 1, "latest": {"version": "0.%d" % code, "code": code, "date": "2026-11-20", "notes": ["修了一处", "加了一处"]},
		"bases": {}, "min_base": 0, "revoked": []}
	if patch_code > 0:
		d["bases"][str(base)] = {"patch": {"code": patch_code, "size": 2500000, "sha256": "ab".repeat(32), "urls": ["https://example.invalid/p.pck"]}}
	d.merge(extra, true)
	return d

func _sign(key: CryptoKey, raw: PackedByteArray) -> PackedByteArray:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(raw)
	return Crypto.new().sign(HashingContext.HASH_SHA256, ctx.finish(), key)

func _cleanup(path := DIR) -> void:
	var da := DirAccess.open(path)
	if da:
		for n in da.get_files():
			da.remove(n)
		for sub in da.get_directories():  # 存档包测试建了 saves/、out/
			_cleanup(path.path_join(sub))
		DirAccess.remove_absolute(path)

func _run() -> void:
	# 出整包后 build_info 的 releaseVersion 有值（v0.01），检查更新页会把版本号显示成 0.01.N；这里只测按编号的写法，
	# 先占住 release_base，免得 XUpdateClient.init_versions 读进 build_info（发行版本名另有一段专门测）
	XUpdateCheck.release_name = ""
	XUpdateCheck.release_base = 1
	_cleanup()
	var C := XUpdateCheck
	# 版本号按段比
	_check("0.62.12 < 0.62.13", C.compare_versions("0.62.12", "0.62.13") == -1)
	_check("0.62.13 < 0.63.0", C.compare_versions("0.62.13", "0.63.0") == -1)
	_check("0.9 < 0.10（不是按字符串比）", C.compare_versions("0.9", "0.10") == -1)
	_check("0.453 < 0.1000", C.compare_versions("0.453", "0.1000") == -1)
	_check("v0.54 < v0.54.01", C.compare_versions("v0.54", "v0.54.01") == -1)
	_check("相同", C.compare_versions("0.470", "0.470") == 0 and C.compare_versions("0.470", "0.470.0") == 0)
	_check("较新", C.compare_versions("0.471", "0.470") == 1)

	# 发行版本名（Kyo 11-11 整包 v0.01）：版本号只给人看，新旧比开发编号
	var rn := C.release_name
	var rb := C.release_base
	C.release_name = "0.01"
	C.release_base = 470
	_check("整包显示 0.01", C.version_of(470) == "0.01")
	_check("补丁显示 0.01.<多几号>", C.version_of(475) == "0.01.05")
	_check("比整包旧的号照旧 0.<号>", C.version_of(462) == "0.462")
	var m_patch_empty := _manifest(475, 470, 475)
	m_patch_empty["latest"]["version"] = ""
	var rv := C.evaluate(m_patch_empty, 470, 470)
	_check("0.01 整包遇到清单未填 latest.version 的 475 补丁：回落 version_of 显示 0.01.05", rv["state"] == C.PATCH and rv["version"] == "0.01.05" and rv["current"] == "0.01")
	var m_full := _manifest(892, 889, 892, {"min_base": 889})
	m_full["latest"]["version"] = "0.04.03"
	C.release_base = 477
	rv = C.evaluate(m_full, 477, 477)
	_check("T500 换整包（FULL）直接读清单 latest.version，不按旧底包算成 0.01.415", rv["state"] == C.FULL and rv["version"] == "0.04.03" and rv["current"] == "0.01")
	C.release_base = 470
	rv = C.evaluate(_manifest(470, 470), 470, 470)
	_check("同号是最新", rv["state"] == C.LATEST)
	rv = C.evaluate(_manifest(462, 462), 470, 470)
	_check("清单号更小不提示（不按 0.462 > 0.01 判反）", rv["state"] == C.LATEST)
	C.release_name = "0.04.05"
	C.release_base = 894
	_check("T517 方案 A：三段发行名整包显示 0.04.05", C.version_of(894) == "0.04.05")
	_check("T517 方案 A：三段发行名后续补丁末段累加 0.04.06/0.04.07", C.version_of(895) == "0.04.06" and C.version_of(896) == "0.04.07")
	var m_895 := _manifest(895, 894, 895)
	m_895["latest"]["version"] = ""
	rv = C.evaluate(m_895, 894, 894)
	_check("T517 方案 A：清单未填 version 时 0.04.05 整包遇到 895 补丁回落 0.04.06", rv["state"] == C.PATCH and rv["version"] == "0.04.06" and rv["current"] == "0.04.05")
	# T763：①无 releaseBase 的旧 build_info：894→0.04、899→0.04.10（按 0.04.05 底包 894）与改前逐字节一致
	DirAccess.make_dir_recursive_absolute(DIR)
	var bi_tmp := DIR.path_join("build_info_test.json")
	var _write_bi := func(obj: Dictionary) -> void:
		var f := FileAccess.open(bi_tmp, FileAccess.WRITE)
		f.store_string(JSON.stringify(obj))
		f.close()
	_write_bi.call({"developmentVersion": "dev.894", "releaseVersion": "0.04"})
	_check("T763 ①无 releaseBase 旧 build_info 返回 0（回落 base_code）", XUpdateClient.release_base_from_build_info(894, bi_tmp) == 0)
	C.release_name = "0.04"
	C.release_base = 894
	_check("T763 ①旧 894 整包显示 0.04", C.version_of(894) == "0.04")
	C.release_name = "0.04.05"
	C.release_base = 894
	_check("T763 ①旧 899 补丁显示 0.04.10", C.version_of(899) == "0.04.10")
	# T763：②releaseVersion 0.05.01＋releaseBase 900：900→0.05.01、901→0.05.02；比 releaseBase 小的 899→0.899（绝非 0.05.xx）
	_write_bi.call({"developmentVersion": "dev.900", "releaseVersion": "0.05.01", "releaseBase": 900})
	var rb_900 := XUpdateClient.release_base_from_build_info(900, bi_tmp)
	_check("T763 ②读取合法 releaseBase=900", rb_900 == 900)
	C.release_name = "0.05.01"
	C.release_base = rb_900
	_check("T763 ②900→0.05.01、901→0.05.02", C.version_of(900) == "0.05.01" and C.version_of(901) == "0.05.02")
	_check("T763 ②releaseBase=900 生效时旧号 899→0.899（不按新起算点算成 0.05.xx）", C.version_of(899) == "0.899")
	_check("T763 撤回退回目标文案：跨大版本旧补丁显示上一版本、同线显示版本号、底包显示安装包自带版本",
		XUpdatePage._rollback_target_text(899) == "上一版本"
		and XUpdatePage._rollback_target_text(900) == "0.05.01"
		and XUpdatePage._rollback_target_text(0) == "安装包自带版本")
	# T763：③清单带 latest.version 时 PATCH 分支用它显示（如老端 0.04.10 收 900 显示 0.05.01）
	C.release_name = "0.04.05"
	C.release_base = 894
	var m_900 := _manifest(900, 894, 900)
	m_900["latest"]["version"] = "0.05.01"
	rv = C.evaluate(m_900, 894, 899)
	_check("T763 ③清单带 latest.version 时 PATCH 弹窗用清单版本 0.05.01（不按旧底包算成 0.04.11）",
		rv["state"] == C.PATCH and rv["version"] == "0.05.01" and rv["current"] == "0.04.10")
	# T763：④字段缺失、类型不对（字符串、布尔、小数、负数、0、大于 code、null、对象）都安全回落 0，不崩
	_check("T763 ④parse_release_base 拒绝各类非法值",
		XUpdateClient.parse_release_base(null, 900) == 0
		and XUpdateClient.parse_release_base("900", 900) == 0
		and XUpdateClient.parse_release_base(true, 900) == 0
		and XUpdateClient.parse_release_base(-1, 900) == 0
		and XUpdateClient.parse_release_base(0, 900) == 0
		and XUpdateClient.parse_release_base(900.5, 900) == 0
		and XUpdateClient.parse_release_base(901, 900) == 0
		and XUpdateClient.parse_release_base({"a": 1}, 900) == 0
		and XUpdateClient.parse_release_base([900], 900) == 0
		and XUpdateClient.parse_release_base(900.0, 900) == 900
		and XUpdateClient.parse_release_base(900, 901) == 900)
	for bad_val in ["900", -5, 0, 901, 900.25, true, null]:
		_write_bi.call({"developmentVersion": "dev.900", "releaseVersion": "0.05.01", "releaseBase": bad_val})
		_check("T763 ④build_info 非法 releaseBase=%s 安全回落 0" % str(bad_val),
			XUpdateClient.release_base_from_build_info(900, bi_tmp) == 0)
	C.release_name = rn
	C.release_base = rb

	# 验签：真公钥验 openssl 用真私钥签的样例
	var raw := FileAccess.get_file_as_bytes("res://tests/fixtures/update_channel_sample.json")
	var sig := FileAccess.get_file_as_bytes("res://tests/fixtures/update_channel_sample.sig")
	_check("样例清单用内嵌公钥验签通过", C.verify(raw, sig))
	var bad := raw.duplicate()
	bad[bad.size() - 3] = bad[bad.size() - 3] ^ 1
	_check("清单改 1 个字节验签不过", not C.verify(bad, sig))
	var bad_sig := sig.duplicate()
	bad_sig[10] = bad_sig[10] ^ 1
	_check("签名改 1 个字节验签不过", not C.verify(raw, bad_sig))
	_check("没有签名验签不过", not C.verify(raw, PackedByteArray()))
	_check("公钥坏了验签不过", not C.verify(raw, sig, "不是公钥"))

	# 测试自己的密钥：别人的签名不认
	var crypto := Crypto.new()
	var key := crypto.generate_rsa(2048)
	var pub := key.save_to_string(true)
	_check("别的密钥签的不认", not C.verify(raw, _sign(key, raw)))

	# 解析
	_check("不是 JSON 解析为空", C.parse("{坏的").is_empty())
	_check("schema 不对解析为空", C.parse(JSON.stringify(_manifest(470, 453, 0, {"schema": 2}))).is_empty())
	_check("没有 latest 解析为空", C.parse('{"schema":1}').is_empty())
	_check("latest 没有 code 解析为空", C.parse('{"schema":1,"latest":{"version":"0.470"}}').is_empty())

	# 判断
	var r := C.evaluate({}, 453, 453)
	_check("读不到", r["state"] == C.BAD and r["current"] == "0.453")
	r = C.evaluate(_manifest(453, 453), 453, 453)
	_check("相同＝已是最新", r["state"] == C.LATEST and r["version"] == "0.453")
	r = C.evaluate(_manifest(450, 453), 453, 453)
	_check("清单比本机旧＝已是最新", r["state"] == C.LATEST)
	r = C.evaluate(_manifest(470, 453, 470), 453, 453)
	_check("较新且有本底包的补丁＝补丁", r["state"] == C.PATCH and r["patch"]["code"] == 470 and r["patch"]["size"] == 2500000 and r["notes"].size() == 2 and r["date"] == "2026-11-20")
	r = C.evaluate(_manifest(470, 400, 470), 453, 453)
	_check("较新但没有本底包的补丁＝整包", r["state"] == C.FULL and r["patch"].is_empty())
	r = C.evaluate(_manifest(470, 453, 470, {"min_base": 460}), 453, 453)
	_check("底包太旧＝整包", r["state"] == C.FULL)
	r = C.evaluate(_manifest(470, 453, 470), 453, 470)
	_check("已装这个补丁＝已是最新", r["state"] == C.LATEST)
	r = C.evaluate(_manifest(480, 453, 470), 453, 470)
	_check("补丁已装到头、最新版更高＝整包", r["state"] == C.FULL)
	var m := _manifest(470, 453, 470)
	m["bases"]["453"]["patch"]["urls"] = ["http://example.invalid/p.pck"]
	_check("补丁地址不是 https＝不当补丁", C.evaluate(m, 453, 453)["state"] == C.FULL)
	m = _manifest(470, 453, 470)
	m["bases"]["453"]["patch"]["sha256"] = "xyz"
	_check("补丁 SHA 格式坏＝不当补丁", C.evaluate(m, 453, 453)["state"] == C.FULL)
	r = C.evaluate(_manifest(470, 453, 470, {"revoked": [468]}), 453, 468)
	_check("现在运行的补丁被撤回", r["revoked"] == true and r["state"] == C.PATCH)
	r = C.evaluate(_manifest(470, 453, 470, {"revoked": [453]}), 453, 453)
	_check("底包自己不算被撤回", r["revoked"] == false)

	# 多源取最高
	var a := JSON.stringify(_manifest(460, 453)).to_utf8_buffer()
	var b := JSON.stringify(_manifest(470, 453, 470)).to_utf8_buffer()
	var c := JSON.stringify(_manifest(999, 453)).to_utf8_buffer()
	var best := C.pick_best([{"json": a, "sig": _sign(key, a)}, {"json": c, "sig": _sign(key, a)}, {"json": b, "sig": _sign(key, b)}], pub)
	_check("多个源取验签通过里版本最高的（签名不对的更高版本不算）", not best.is_empty() and best["latest"]["code"] == 470)
	_check("都验不过＝空", C.pick_best([{"json": c, "sig": _sign(key, a)}, "乱的", {}], pub).is_empty())
	# T763：pick_best 先比 int(code)，再比显示串（防 0.899/899 盖过 0.05.01/900）
	var m_a := _manifest(899, 894, 899)
	m_a["latest"]["version"] = "0.04.10"
	var m_b := _manifest(900, 894, 900)
	m_b["latest"]["version"] = "0.05.01"
	var ba := JSON.stringify(m_a).to_utf8_buffer()
	var bb := JSON.stringify(m_b).to_utf8_buffer()
	var best_ab := C.pick_best([{"json": ba, "sig": _sign(key, ba)}, {"json": bb, "sig": _sign(key, bb)}], pub)
	_check("T763 pick_best：A 源 0.04.10/899 与 B 源 0.05.01/900 选 B", not best_ab.is_empty() and best_ab["latest"]["code"] == 900 and best_ab["latest"]["version"] == "0.05.01")
	var m_old_fmt := _manifest(899, 894, 899)
	m_old_fmt["latest"]["version"] = "0.899"
	var b_old := JSON.stringify(m_old_fmt).to_utf8_buffer()
	var best_code_first := C.pick_best([{"json": b_old, "sig": _sign(key, b_old)}, {"json": bb, "sig": _sign(key, bb)}], pub)
	_check("T763 pick_best：A 源 0.899/899 与 B 源 0.05.01/900 按 code 仍选 B", not best_code_first.is_empty() and best_code_first["latest"]["code"] == 900)

	# 客户端：假 fetcher
	DirAccess.make_dir_recursive_absolute(DIR)
	var saved := {"urls": XUpdateClient.channel_urls, "key": XUpdateClient.public_key, "stamp": XUpdateClient.stamp_path}
	XUpdateClient.channel_urls = PackedStringArray(["https://a.invalid/godot/channel.json", C.GH_PROXY + "https://raw.githubusercontent.com/b/godot/channel.json", "https://c.invalid/godot/channel.json"])
	XUpdateClient.public_key = pub
	XUpdateClient.stamp_path = DIR.path_join("check.json")
	var client := XUpdateClient.instance(get_tree())
	_check("单例挂在根节点下", client.get_parent() == get_tree().root and XUpdateClient.instance(get_tree()) == client)
	client.fetcher = _fake_fetch
	var base := XUpdateClient.base_code()
	var cur := XUpdateClient.current_code()
	_check("测试里没装补丁，底包号＝运行号", base > 0 and base == cur)
	_check("没查过没有红点", not client.has_update())
	# T153：按顺序第一份能用的就用（a＝Gitee、b＝gh-proxy、c＝其后的镜像）
	var mb := JSON.stringify(_manifest(cur + 1, base)).to_utf8_buffer()
	var mc := JSON.stringify(_manifest(cur + 5, base, cur + 5)).to_utf8_buffer()
	var ua := "https://a.invalid/godot/channel"
	var ub := C.GH_PROXY + "https://raw.githubusercontent.com/b/godot/channel"  # b＝gh-proxy 那一格（签名地址照样是同目录 .sig）
	var uc := "https://c.invalid/godot/channel"
	# ① Gitee 正常：只问 Gitee，后面两个源一次都不请求（哪怕后面版本更高）
	_served = {ua + ".json": mb, ua + ".sig": _sign(key, mb), ub + ".json": mc, ub + ".sig": _sign(key, mc), uc + ".json": mc, uc + ".sig": _sign(key, mc)}
	_asked.clear()
	r = await client.check()
	_check("Gitee 正常：直接用 Gitee 的清单", r["state"] == C.FULL and r["code"] == cur + 1)
	_check("Gitee 正常：不再请求后面的镜像", _asked == [ua + ".json", ua + ".sig"])
	# ② Gitee 签名坏：退到下一个，用到就停
	_served = {ua + ".json": mc, ua + ".sig": _sign(key, mb), ub + ".json": mb, ub + ".sig": _sign(key, mb), uc + ".json": mc, uc + ".sig": _sign(key, mc)}
	_asked.clear()
	r = await client.check()
	_check("Gitee 签名坏：不信 Gitee 的高版本，退到下一个镜像", r["state"] == C.FULL and r["code"] == cur + 1)
	_check("Gitee 签名坏：问到下一个能用的就停", _asked == [ua + ".json", ua + ".sig", ub + ".json", ub + ".sig"])
	# ②b Gitee 内容坏（验签过但格式不对）也算不能用
	var junk := "{\"schema\": 1}".to_utf8_buffer()
	_served = {ua + ".json": junk, ua + ".sig": _sign(key, junk), ub + ".json": mb, ub + ".sig": _sign(key, mb)}
	r = await client.check()
	_check("Gitee 清单格式坏：退到下一个", r["state"] == C.FULL and r["code"] == cur + 1)
	# ②c Gitee 挂、gh-proxy 通：用 gh-proxy，不再问后面
	_served = {ub + ".json": mc, ub + ".sig": _sign(key, mc), uc + ".json": mb, uc + ".sig": _sign(key, mb)}
	_asked.clear()
	r = await client.check()
	_check("Gitee 挂、gh-proxy 通：用 gh-proxy 的清单", r["state"] == C.PATCH and r["code"] == cur + 5 and _asked == [ua + ".json", ub + ".json", ub + ".sig"])
	# ③ 前两个都挂：读第三个
	_served = {uc + ".json": mc, uc + ".sig": _sign(key, mc)}
	_asked.clear()
	r = await client.check()
	_check("前两个都读不到：用第三个", r["state"] == C.PATCH and r["code"] == cur + 5)
	_check("读不到清单的源不问签名", _asked == [ua + ".json", ub + ".json", uc + ".json", uc + ".sig"])
	# 补丁地址：Gitee → gh-proxy → jsDelivr → GitHub raw → 其它（不管清单里怎么排），同类照原顺序
	var mixed := _manifest(cur + 5, base, cur + 5)
	var gp := C.GH_PROXY + "https://raw.githubusercontent.com/x.pck"
	mixed["bases"][str(base)]["patch"]["urls"] = ["https://other.example/x.pck", "https://cdn.jsdelivr.net/x.pck", "https://raw.githubusercontent.com/x.pck", gp, "https://fastly.jsdelivr.net/x.pck", "https://gitee.com/k/raw/c/x.pck"]
	var pu := C.evaluate(mixed, base, cur)
	_check("补丁地址 Gitee、gh-proxy、jsDelivr、GitHub raw、其它的顺序", pu["state"] == C.PATCH and pu["patch"]["urls"] == ["https://gitee.com/k/raw/c/x.pck", gp, "https://cdn.jsdelivr.net/x.pck", "https://fastly.jsdelivr.net/x.pck", "https://raw.githubusercontent.com/x.pck", "https://other.example/x.pck"])
	_check("清单本身的地址顺序不被改动", mixed["bases"][str(base)]["patch"]["urls"][0] == "https://other.example/x.pck")
	_check("Gitee 子域名、主机名大小写都认", C.url_rank("https://Gitee.com/2") == 0 and C.url_rank("https://x.gitee.com/3") == 0 and C.url_rank("https://gitee.com.evil.io/4") == 4)
	_check("正式清单源顺序：Gitee、gh-proxy、jsDelivr、GitHub raw", saved["urls"].size() == 4 and C.url_rank(saved["urls"][0]) == 0 and saved["urls"][1] == C.GH_PROXY + "https://raw.githubusercontent.com/luiluu/zaishuayiba-updates/main/godot2/channel.json" and C.url_rank(saved["urls"][2]) == 2 and C.url_rank(saved["urls"][3]) == 3)
	_check("查到新版后有红点", client.has_update())
	_check("查到结果就记时间", FileAccess.file_exists(XUpdateClient.stamp_path))
	_check("一天内不到期、满一天到期、时钟回拨算到期", not XUpdateClient.due(1000, 1000 + 86399) and XUpdateClient.due(1000, 1000 + 86400) and XUpdateClient.due(1000, 500) and XUpdateClient.due(0, 1000))
	_check("调试构建或无头不自动查", client.auto_check() == false)
	# 重启后（清掉内存里的结果）红点从记录里来，但不带补丁地址
	client.last = {}
	_check("重启后红点从上次记录来", client.has_update() and client.last.get("stale") == true and client.last["patch"].is_empty())
	# 全读不到
	_served = {}
	FileAccess.open(XUpdateClient.stamp_path, FileAccess.WRITE).store_string("{坏的")
	r = await client.check()
	_check("全读不到＝读不到，不报错", r["state"] == C.BAD and not client.has_update())
	_check("读不到不更新记录", FileAccess.get_file_as_string(XUpdateClient.stamp_path) == "{坏的")
	# 签名被换
	_served = {"https://a.invalid/godot/channel.json": mc, "https://a.invalid/godot/channel.sig": _sign(key, mb)}
	r = await client.check()
	_check("签名对不上＝读不到", r["state"] == C.BAD)
	XUpdateClient.ENABLED = false
	_served = {"https://a.invalid/godot/channel.json": mc, "https://a.invalid/godot/channel.sig": _sign(key, mc)}
	_asked.clear()
	r = await client.check()
	_check("开关关着不联网", r["state"] == C.BAD and _asked.is_empty())
	XUpdateClient.ENABLED = true

	# 页面
	var host := Control.new()
	host.set_anchors_preset(Control.PRESET_FULL_RECT)
	get_tree().root.add_child(host)
	XUpdateInstall.ENABLED = false  # 先验「游戏内装补丁关着」时的提示
	# 反馈问卷（XFeedback.FORM_URL）：没链接不放按钮；有链接时点了复制游戏信息、打开问卷
	var form_url := XFeedback.FORM_URL
	_check("正式问卷链接是腾讯问卷", form_url.begins_with("https://wj.qq.com/"))
	XFeedback.FORM_URL = ""
	_check("没有问卷链接不放问卷按钮", not XFeedback.has_form())
	XFeedback.FORM_URL = "https://wj.qq.com/s2/test/ab12"
	var opened := []
	XFeedback.opener = func(u): opened.append(u)
	# 存档包：存档目录、输出目录都换到测试目录，不碰真存档和真「下载」文件夹
	var save_dir_old := XSave.dir_override
	XSave.dir_override = DIR + "/saves"
	DirAccess.make_dir_recursive_absolute(DIR + "/saves/sub")
	DirAccess.make_dir_recursive_absolute(DIR + "/out")
	var f1 := FileAccess.open(DIR + "/saves/save_3.json", FileAccess.WRITE)
	f1.store_string("{\"a\":1}")
	f1.close()
	var f2 := FileAccess.open(DIR + "/saves/sub/x.json", FileAccess.WRITE)
	f2.store_string("sub")
	f2.close()
	XFeedback.export_dir_override = DIR + "/out"
	var page := XUpdatePage.open(host)
	_check("打开先显示正在检查", page.state == "checking" and (page.get_node("../UpdatePage") == page))
	await _frames(12)
	var body: Label = page.find_child("Body", true, false)
	var title: Label = page.find_child("Title", true, false)
	var primary: Button = page.find_child("Primary", true, false)
	_check("有补丁但下载器没接：提示去 QQ 群，没有立即更新", page.state == C.PATCH and title.text == "有新版本" and body.text.contains("%s 0.%d" % [XUpdatePage.GROUP_HINT, cur + 5]) and body.text.contains(XFeedback.QQ_GROUP) and body.text.contains("· 修了一处") and not primary.visible)
	# 反馈群（XFeedback）：按钮下面一行，点一下复制群号；不抢焦点
	var fb: Button = page.find_child("FeedbackGroup", true, false)
	_check("更新页有反馈群一行", fb != null and fb.text.contains(XFeedback.QQ_GROUP) and fb.focus_mode == Control.FOCUS_NONE)
	if fb != null:
		fb.pressed.emit()
		_check("更新页点反馈群显示已复制", fb.text == XFeedback.COPIED)
	var ff: Button = page.find_child("FeedbackForm", true, false)
	_check("更新页有反馈问卷按钮", ff != null and ff.focus_mode == Control.FOCUS_NONE and ff.text == XFeedback.FORM_LINE)
	if ff != null:
		ff.pressed.emit()
		_check("点问卷按钮打开问卷并提示粘贴、上传存档包", opened == [XFeedback.FORM_URL] and ff.text == XFeedback.FORM_DONE_SAVES)
	var info := XFeedback.info_line()
	_check("游戏信息带版本和系统", info.begins_with("再刷一把 ") and info.contains(OS.get_name()) and info.contains(XVersionLabel.version_text()))
	var copied := XFeedback.open_form()
	var zip_path := XFeedback.last_export
	_check("open_form 复制游戏信息并带上存档包名", copied == info + " · 存档包 " + zip_path.get_file() and zip_path.get_file().begins_with(ReleaseEntry.file_name() + "_存档_") and zip_path.begins_with(DIR + "/out"))
	var zr := ZIPReader.new()
	var zok := zr.open(zip_path) == OK
	var zfiles := zr.get_files() if zok else PackedStringArray()
	_check("存档包里有全部存档（含子目录）、内容不变", zok and "save_3.json" in zfiles and "sub/x.json" in zfiles and zr.read_file("save_3.json").get_string_from_utf8() == "{\"a\":1}")
	if zok:
		zr.close()
	XSave.dir_override = DIR + "/empty"
	_check("没有存档不打包、只复制游戏信息", XFeedback.open_form() == info and XFeedback.last_export == "")
	XSave.dir_override = DIR + "/saves"
	XFeedback.EXPORT_SAVES = false
	_check("存档包开关关了不打包", XFeedback.open_form() == info and XFeedback.last_export == "")
	XFeedback.EXPORT_SAVES = true
	XSave.dir_override = save_dir_old
	XFeedback.export_dir_override = ""
	XFeedback.FORM = false
	_check("问卷开关关了不放按钮", not XFeedback.has_form())
	XFeedback.FORM = true
	XFeedback.FORM_URL = form_url
	XFeedback.opener = Callable()
	var called := []
	XUpdatePage.patch_installer = func(p, res): called.append(res["patch"]["code"])
	page.show_result(page.get_meta("result"))
	_check("下载器接上：显示大小和立即更新", primary.visible and primary.text == "立即更新" and body.text.contains("更新大小 2.4 MB") and not body.text.contains("QQ 群"))
	primary.pressed.emit()
	_check("点立即更新把结果交给下载器", called == [cur + 5])
	XUpdatePage.patch_installer = Callable()
	XUpdateInstall.ENABLED = true
	page.show_result({"state": C.LATEST, "current": "0.453", "version": "0.453"})
	_check("已是最新", title.text == "已是最新版本" and body.text == "当前版本 0.453" and not primary.visible)
	page.show_result({"state": C.FULL, "current": "0.453", "version": "0.470", "date": "2026-11-20", "notes": PackedStringArray(["说明"])})
	_check("要换整包", body.text.contains("新版本 0.470（2026-11-20）") and body.text.contains("请到 QQ 群 %s 的群文件下载 0.470" % XFeedback.QQ_GROUP) and not primary.visible)
	page.show_result({"state": C.BAD, "current": "0.453"})
	_check("读不到", title.text == "暂时查不到" and body.text.contains("当前版本 0.453") and body.text.contains("QQ 群"))
	_check("大小写法", XUpdatePage.size_text(322000) == "315 KB" and XUpdatePage.size_text(18234567) == "17.4 MB")
	var ev := InputEventAction.new()
	ev.action = "ui_cancel"
	ev.pressed = true
	Input.parse_input_event(ev)
	await _frames(3)
	_check("取消键关掉这一页", not is_instance_valid(page) or page.is_queued_for_deletion())

	# 弹框盖住标题：居中、铺满，键盘一个都不漏到标题菜单（Kyo 11-13 实机：框歪在左上角、说明溢出看不到按钮、方向键在动标题）
	var tq_calls := []
	var tq := XTianqiTitle.new()
	var acts := {}
	for k in ["new_game", "load", "options", "achievements", "check_update"]:
		acts[k] = func(): tq_calls.append(k)
	tq.setup(acts, [])
	host.add_child(tq)
	tq._show_final()
	await _frames(2)
	var sel0 := tq.selected()
	XUpdatePage.patch_installer = func(p, res): tq_calls.append("install")
	page = XUpdatePage.open(host)
	await _frames(12)  # 等打开时那次检查回来，免得盖掉下面的结果
	var long_notes := PackedStringArray()
	for i in range(30):
		long_notes.append("第 %d 条很长的更新说明，用来把框撑高，看说明会不会挤掉下面的按钮。" % i)
	page.show_result({"state": C.PATCH, "current": "0.01.03", "version": "0.01.05", "date": "2026-11-12", "notes": long_notes, "patch": {"code": 105, "size": 2516582}})
	await _frames(3)
	var vp := page.get_viewport_rect()
	var panel: Control = page.find_child("Panel", true, false)
	var pr := panel.get_global_rect()
	_check("弹框在单独的画布层里铺满视口", page.get_parent() is CanvasLayer and page.size.is_equal_approx(vp.size))
	_check("弹框居中且整个在画面里", vp.encloses(pr) and absf(pr.get_center().x - vp.size.x / 2) < 2.0, )
	primary = page.find_child("Primary", true, false)
	var close_b: Button = page.find_child("Close", true, false)
	_check("长说明时按钮仍在画面里", primary.visible and vp.encloses(primary.get_global_rect()) and vp.encloses(close_b.get_global_rect()) and close_b.text == "稍后再说")
	var scroll: ScrollContainer = page.find_child("Scroll", true, false)
	_check("说明能滚动、有提示", scroll.get_v_scroll_bar().max_value > scroll.size.y and (page.find_child("More", true, false) as Label).visible)
	var b2: Label = page.find_child("Body", true, false)
	_check("大小写在更新内容前面", b2.text.find("更新大小") < b2.text.find("更新内容") and b2.text.find("更新大小") >= 0)
	_check("默认选中立即更新", page.focused_button() == primary)
	for act in ["ui_down", "ui_down", "ui_up", "ui_down"]:
		_send(act)
		await _frames(1)
	_check("上下键滚说明，不动标题", scroll.scroll_vertical > 0 and tq.selected() == sel0 and tq_calls.is_empty())
	_send("ui_right")
	await _frames(1)
	_check("右键换到稍后再说", page.focused_button() == close_b)
	_send("ui_left")
	await _frames(1)
	_check("左键回到立即更新", page.focused_button() == primary)
	_send("ui_accept")
	await _frames(2)
	_check("确定键按立即更新、标题没被触发", tq_calls == ["install"] and tq.selected() == sel0)
	_send("ui_right")
	await _frames(1)
	_send("ui_accept")
	await _frames(2)
	_check("确定键按稍后再说就关掉、标题没被触发", (not is_instance_valid(page) or page.is_queued_for_deletion()) and tq_calls == ["install"])
	_send("ui_down")
	await _frames(1)
	_check("关掉后键盘回到标题", tq.selected() != sel0)
	XUpdatePage.patch_installer = Callable()
	tq.queue_free()

	host.queue_free()
	client.fetcher = Callable()
	client.last = {}
	XUpdateClient.channel_urls = saved["urls"]
	XUpdateClient.public_key = saved["key"]
	XUpdateClient.stamp_path = saved["stamp"]
	_cleanup()
	var passed := results.filter(func(x): return x["passed"]).size()
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size(), "results": results}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)
