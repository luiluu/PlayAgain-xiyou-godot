class_name XUpdateCheck
extends RefCounted
## 自动更新第①批（Kyo 2026-11-11 批准；方案见私密仓库 重制设定/重制版_自动更新方案_v0.2.md）：
## 版本清单（channel.json）的验签、版本比较和「该提示什么」的判断。全是纯函数，不联网、不读写文件；
## 联网在 XUpdateClient，界面在 XUpdatePage。
##
## 清单格式（schema 1）：
##   {"schema": 1,
##    "latest": {"version": "0.470", "code": 470, "date": "2026-11-20", "notes": ["……"]},
##    "bases": {"453": {"patch": {"code": 470, "size": 123, "sha256": "…", "urls": ["…"]}}},
##    "min_base": 453, "revoked": [468],
##    "min_playable": 470, "download_url": "https://…"}   ← 强制更新（Kyo 11-14），两项都可以没有
## 强制更新：min_playable 是最低可玩的开发编号，现在运行的号低于它（且清单真有更新的版本）就在进标题前拦住、必须更新；
## 没有这项、或是 0 ＝不强制。download_url 是手动下载页（https 才认），没有就照旧指 QQ 群。
## 启封独立包（T989）的清单在最外层多一项 "edition": "qifeng"；西游版的清单没有这一项。parse 只收自己这一版的，
## 所以就算地址填错、共用同一把公钥，两边的清单也互相读不进。
## 老客户端只认上面那几项，多出的字段读到也不出错（schema 不变）。
## 同目录的 channel.sig 是对 channel.json 原始字节的 SHA256withRSA 签名（PKCS#1 v1.5，`openssl dgst -sha256 -sign` 的输出）。
## 公钥写在这里；私钥只在 Kyo 的 Mac 上仓库之外，不进任何仓库。验签不过的清单一律当读不到。

const SCHEMA := 1
## 第三方 GitHub 加速代理（T153，Kyo 11-17）：在 GitHub 地址前加这个前缀。只当镜像（验签、SHA-256 照旧）。
const GH_PROXY := "https://gh-proxy.com/"
const PUBLIC_KEY := """-----BEGIN PUBLIC KEY-----
MIICIjANBgkqhkiG9w0BAQEFAAOCAg8AMIICCgKCAgEAsvQZJi1MkQm/BZ3a7cue
qbB1VbDR2kB1ZvCSa6Pi9isv5gaUXwBuFRHsZ5FEKDJXrwZr58x8WD1ATYux9oCi
vxNPmviSGFEZ2TiPzeMkGs+W1BwgeHaHsbka/X8z9DeIpHwOIvIC9naKap5Hv8AX
0iSixvWBbHByf+vpB0sro8u/vG2yvmF2Y4X0/YvN4xI2M/4mQDe4cfxdVog+Xu5W
eYtmhG0fBeId7GU1gY5fWitfMGuXCybhYcBk2P8TqVaklNSJcSzzW4aCdtHlM6Mu
jjN/RM7XHANp1fHYbADeWp42yMmGPiXfxbpDGtcHvyrE2RbjELuCyLu5E3zMysrm
HbZ87I5+owiMpoxkknR7YzXqKOGvq49So0a+/O209rZHWVM+cbmb6egXqI1IUTpo
cy0w09kpS2tUIerjE2qL3vMzPhhY2gFEKJifxE4Hfxj1GXhoEZQ38PvgdnDm1rxJ
GixXzeaoOjHWPelIB/womnkyM8C2qNb0RfbtNbCIMn5KPeDUwVSRVbpUHF2ZSsay
9osg1wJSa8Ddr51gMCUNJAzEdFE8Ui29f4xordSoeOBfm0Zt68g+n6KHnJWUjffC
PZ5KB20VqEFCSTJg8FbY8pSojOEj8qW/gsFk3fJaRgGr4iUD8nB1g/iCOLgllVrK
Qu2RfrhhfnTbuCrv8BC97l8CAwEAAQ==
-----END PUBLIC KEY-----
"""

## 判断结果的 state
const LATEST := "latest"   # 已是最新
const PATCH := "patch"     # 有能在游戏内装的补丁
const FULL := "full"       # 要换整包（去 QQ 群）
const BAD := "bad"         # 读不到、验签不过或格式坏


## 版本号按段比较（0.62.12 < 0.62.13 < 0.63.0；0.9 < 0.10），不是按字符串比。开头的 v 去掉；缺的段当 0；非数字段当 0。
## 返回 -1／0／1。
static func compare_versions(a: String, b: String) -> int:
	var pa := a.strip_edges().trim_prefix("v").trim_prefix("V").split(".")
	var pb := b.strip_edges().trim_prefix("v").trim_prefix("V").split(".")
	for i in range(maxi(pa.size(), pb.size())):
		var x := (pa[i].to_int() if i < pa.size() and pa[i].is_valid_int() else 0)
		var y := (pb[i].to_int() if i < pb.size() and pb[i].is_valid_int() else 0)
		if x != y:
			return -1 if x < y else 1
	return 0


## 发行版本名（Kyo 11-11 定整包 v0.01；T763 支持补丁换大版本名）：build_info 的 releaseVersion 与起算开发编号（build_info 的可选 releaseBase，缺失或非法时回落底包 base_code）；XUpdateClient.init_versions 时填。
## 空＝没有发行版本名（开发版、测试），版本号照旧是 0.<号>。
static var release_name := ""
static var release_base := 0


## 开发编号 → 玩家看到的版本号。有发行版本名时：
## - 两段名（如 0.01、0.04）：整包是「0.04」，之后补丁是「0.04.<多几号，两位>」（0.04.01）；
## - 三段名（如 0.04.05，T517 方案 A）：整包是「0.04.05」，之后补丁末段直接累加两位补零（0.04.06、0.04.07…）；
## 没有时是 0.<号>（导出给系统看的 Mac／Windows 版本号、安卓 versionCode 不走这里，照旧按编号）。
## 新旧一律比开发编号（evaluate、has_update），版本号只给人看。
static func version_of(code: int) -> String:
	if release_name != "" and release_base > 0 and code >= release_base:
		if code == release_base:
			return release_name
		var delta := code - release_base
		var segs := release_name.split(".")
		if segs.size() == 3 and segs[2].is_valid_int():
			return "%s.%s.%02d" % [segs[0], segs[1], segs[2].to_int() + delta]
		return "%s.%02d" % [release_name, delta]  # 两位：0.01.01（Kyo 11-12：修 bug 改末两位）
	return "0.%d" % code


## 验签：sig 是对 json_bytes 的 SHA256withRSA 签名。公钥可换，给测试用。
static func verify(json_bytes: PackedByteArray, sig: PackedByteArray, public_key_pem: String = PUBLIC_KEY) -> bool:
	if json_bytes.is_empty() or sig.is_empty() or not public_key_pem.strip_edges().begins_with("-----BEGIN PUBLIC KEY-----"):
		return false
	var key := CryptoKey.new()
	if key.load_from_string(public_key_pem, true) != OK:
		return false
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(json_bytes)
	return Crypto.new().verify(HashingContext.HASH_SHA256, ctx.finish(), sig, key)


## 解析清单文本；格式不对返回空字典（不打引擎报错）。
static func parse(json_text: String) -> Dictionary:
	var j := JSON.new()
	if j.parse(json_text) != OK or typeof(j.data) != TYPE_DICTIONARY:
		return {}
	var d: Dictionary = j.data
	if int(d.get("schema", 0)) != SCHEMA or typeof(d.get("latest")) != TYPE_DICTIONARY:
		return {}
	if str(d.get("edition", "")) != ReleaseEntry.edition:
		return {}
	var latest: Dictionary = d["latest"]
	if int(latest.get("code", 0)) <= 0 or not (latest.get("version") is String):
		return {}
	return d


## 几个源各自读到的清单里，挑验签通过、版本最高的一份。sources：[{ "json": PackedByteArray, "sig": PackedByteArray }]。
## 都不行返回空字典。
static func pick_best(sources: Array, public_key_pem: String = PUBLIC_KEY) -> Dictionary:
	var best := {}
	for s in sources:
		if typeof(s) != TYPE_DICTIONARY:
			continue
		var raw: PackedByteArray = s.get("json", PackedByteArray())
		if not verify(raw, s.get("sig", PackedByteArray()), public_key_pem):
			continue
		var d := parse(raw.get_string_from_utf8())
		if d.is_empty():
			continue
		if best.is_empty() or _newer(d["latest"], best["latest"]):
			best = d
	return best


static func _newer(a: Dictionary, b: Dictionary) -> bool:
	var ca := int(a["code"])
	var cb := int(b["code"])
	if ca != cb:
		return ca > cb
	return compare_versions(str(a["version"]), str(b["version"])) > 0


## 该提示什么。manifest 是 parse／pick_best 的结果（空＝读不到）；base_code 是安装包自带的开发编号，
## current_code 是现在实际运行的（装了补丁就是补丁的号）。
## 返回 {"state", "current", "version", "code", "date", "notes", "patch", "revoked"}：
##   current／version 是给玩家看的版本号；patch 只在 state＝patch 时非空（code、size、sha256、urls）；
##   revoked＝现在运行的这一版被撤回了（第②批用它自动退回）；
##   forced＝要强制更新（min_playable 比现在运行的号大，且有更新的版本）；min_playable、download_url 照清单（没有是 0／空）。
static func evaluate(manifest: Dictionary, base_code: int, current_code: int) -> Dictionary:
	var out := {"state": BAD, "current": version_of(current_code), "version": "", "code": 0, "date": "",
		"notes": PackedStringArray(), "patch": {}, "revoked": false, "forced": false, "min_playable": 0, "download_url": ""}
	if manifest.is_empty():
		return out
	var mp = manifest.get("min_playable")
	out["min_playable"] = int(mp) if (mp is int or mp is float) and mp > 0 else 0
	var du = manifest.get("download_url")
	out["download_url"] = du if du is String and du.begins_with("https://") else ""
	var latest: Dictionary = manifest["latest"]
	out["code"] = int(latest["code"])
	var manifest_ver := str(latest["version"]).strip_edges()
	out["version"] = version_of(out["code"]) if release_name != "" else manifest_ver
	out["date"] = str(latest.get("date", ""))
	var notes := PackedStringArray()
	if typeof(latest.get("notes")) == TYPE_ARRAY:
		for n in latest["notes"]:
			if n is String:
				notes.append(n)
	out["notes"] = notes
	if typeof(manifest.get("revoked")) == TYPE_ARRAY:
		for r in manifest["revoked"]:
			if int(r) == current_code and current_code != base_code:
				out["revoked"] = true
	if out["code"] <= current_code:  # 新旧比开发编号（版本号可能是 0.01 这种发行名，按段比会判反）
		out["state"] = LATEST
		return out
	out["state"] = FULL
	if manifest_ver != "":
		out["version"] = manifest_ver  # T500：要换整包时直接用清单 latest.version，不按旧底包 release_base 算成 0.01.415
	out["forced"] = out["min_playable"] > current_code  # 走到这里已确定有更新的版本；清单最新号比 min_playable 还小时照样拦，只能手动下载
	if base_code < int(manifest.get("min_base", 0)):
		return out
	var bases = manifest.get("bases")
	if typeof(bases) != TYPE_DICTIONARY or typeof(bases.get(str(base_code))) != TYPE_DICTIONARY:
		return out
	var p = bases[str(base_code)].get("patch")
	if not valid_patch(p) or int(p["code"]) <= current_code:
		return out
	if out["forced"] and int(p["code"]) < out["min_playable"]:
		return out  # 强制时补丁不够新（装完重启还是被拦）：当整包，只给手动下载（gpt 核查 P2-1）
	out["state"] = PATCH
	out["version"] = manifest_ver if manifest_ver != "" else version_of(out["code"])
	out["patch"] = {"code": int(p["code"]), "size": int(p["size"]), "sha256": str(p["sha256"]).to_lower(), "urls": order_urls(p["urls"])}
	return out


## 补丁下载地址按国内能用的先后排（T153）：Gitee → gh-proxy → jsDelivr → GitHub raw → 其它；同一类保持清单里的先后。
## 发布补丁.py 本来就这么写，这里再兜一次底，不靠清单的顺序（旧清单也照这个顺序试）。镜像只传字节，下完照旧比字节数和 SHA-256。
static func order_urls(urls: Array) -> Array:
	var buckets: Array = [[], [], [], [], []]
	for u in urls:
		buckets[url_rank(str(u))].append(u)
	var out: Array = []
	for b in buckets:
		out.append_array(b)
	return out


static func url_rank(u: String) -> int:
	if GH_PROXY != "" and u.begins_with(GH_PROXY):
		return 1
	var host := u.trim_prefix("https://").trim_prefix("http://").get_slice("/", 0).get_slice(":", 0).to_lower()
	if host == "gitee.com" or host.ends_with(".gitee.com"):
		return 0
	if host.ends_with("jsdelivr.net"):
		return 2
	if host == "raw.githubusercontent.com":
		return 3
	return 4


## 补丁条目是否完整：编号、字节数为正，SHA-256 是 64 位十六进制，至少一个 https 地址。
static func valid_patch(p: Variant) -> bool:
	if typeof(p) != TYPE_DICTIONARY:
		return false
	if int(p.get("code", 0)) <= 0 or int(p.get("size", 0)) <= 0:
		return false
	var sha = p.get("sha256")
	if not (sha is String) or sha.length() != 64 or not sha.is_valid_hex_number():
		return false
	var urls = p.get("urls")
	if typeof(urls) != TYPE_ARRAY or urls.is_empty():
		return false
	for u in urls:
		if not (u is String) or not u.begins_with("https://"):
			return false
	return true
