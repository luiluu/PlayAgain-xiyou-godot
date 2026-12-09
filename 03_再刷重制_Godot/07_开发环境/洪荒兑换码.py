#!/usr/bin/env python3
"""T493／T508／T786 通用兑换码生成与登记工具（只在本机跑；码原文不进仓库、日志、交付单）。

游戏里的兑换（modes/xiyou/core/redeem_code.gd XRedeemCode.redeem，及洪荒碑 XHonghuangTitles.redeem）：
  输入的码规范化（大写、只留 ASCII 字母数字）后算 sha256("<salt>|<码>")，
  在 modes/xiyou/redeem_codes.json 的 codes 里找到同样的 hash 才算对：
  - 洪荒称号码（kind=titles）：salt="honghuang-redeem-v2"，rule="once_device"，按设备永久拥有称号；
  - 每周码（kind=weekly）：salt="redeem-v1"，rule="weekly"，按设备本地日期指定星期（1=周一…4=周四…7=周日）每周限兑一次；
  - 一次性道具码（kind=once）：salt="redeem-v1"，rule="once_device"，按设备永久限兑一次。

用法：
  # 生成随机洪荒称号码（兼容旧用法）
  python3 洪荒兑换码.py --out <码文件> --titles 52,53 [--write] [--note ...]
  # 生成随机每周码／一次性道具码
  python3 洪荒兑换码.py --kind weekly --weekday 4 --items 2867:5 --out <码文件> [--write] [--note ...]
  python3 洪荒兑换码.py --kind once --items 2867:5 --out <码文件> [--write] [--note ...]
  # 从已有本机私密码文件第一行算哈希并登记（绝不打印码原文）
  python3 洪荒兑换码.py --kind weekly --weekday 4 --items 2867:5 --from-file <私密码文件> [--write] [--note ...]
  # 核对一个码在配置里对不对（绝不打印码原文）
  python3 洪荒兑换码.py --check-file <码所在文件>

--out：新生成码时必填；码原文只写进这个普通文件（权限 600），终端只打印「已写入」和 hash，从不打印码原文。
--write：把 hash 条目写入配置（同 hash 已存在时拒绝重复追加）。不带 --write 只打印 hash，不改配置。
"""
import argparse
import hashlib
import json
import os
import secrets
import stat
import sys
from pathlib import Path

SALT = "honghuang-redeem-v2"      # 洪荒旧码兼容盐（与 XHonghuangTitles.SALT 一致）
DEFAULT_SALT = "redeem-v1"        # 通用码默认盐（与 XRedeemCode.DEFAULT_SALT 一致）
ALPHABET = "23456789ABCDEFGHJKMNPQRSTUVWXYZ"  # 去掉 0 O 1 I L，31 个字符；16 位约 79 比特
CONFIG = Path(__file__).resolve().parent.parent / "01_Godot工程" / "modes" / "xiyou" / "redeem_codes.json"
SAVE_TITLES = {52, 53}
WEEKDAY_NAMES = {1: "周一", 2: "周二", 3: "周三", 4: "周四", 5: "周五", 6: "周六", 7: "周日"}


def normalize(code: str) -> str:
    return "".join(ch for ch in code.upper() if ch.isascii() and ch.isalnum())


def code_hash(code: str, salt: str = SALT) -> str:
    return hashlib.sha256(f"{salt}|{normalize(code)}".encode("utf-8")).hexdigest()


def new_code() -> str:
    raw = "".join(secrets.choice(ALPHABET) for _ in range(16))
    return "-".join(raw[i:i + 4] for i in range(0, 16, 4))


def load_config() -> dict:
    if CONFIG.exists():
        return json.loads(CONFIG.read_text(encoding="utf-8"))
    return {"codes": []}


def parse_items(spec: str) -> list[dict]:
    out = []
    for part in spec.split(","):
        part = part.strip()
        if not part:
            continue
        if ":" not in part:
            raise ValueError("物品格式应为 物品ID:数量，如 2867:5")
        iid_s, cnt_s = part.split(":", 1)
        iid, cnt = int(iid_s.strip()), int(cnt_s.strip())
        if iid <= 0 or cnt <= 0:
            raise ValueError("物品 ID 和数量必须大于 0")
        out.append({"id": iid, "count": cnt})
    if not out:
        raise ValueError("至少需要指定一项 --items")
    return out


def entry_salt(entry: dict) -> str:
    s = str(entry.get("salt", ""))
    if s:
        return s
    return SALT if isinstance(entry.get("titles"), list) else DEFAULT_SALT


def read_code_file(path_str: str) -> str:
    p = Path(path_str).expanduser()
    lines = [l for l in p.read_text(encoding="utf-8").splitlines() if l.strip()]
    if not lines:
        sys.exit("码文件为空（未打印任何内容）")
    code = lines[0].strip()
    if not normalize(code):
        sys.exit("码文件首行规范化后为空（未打印任何内容）")
    return code


def write_code_file(path_str: str, code: str) -> None:
    # 先写码文件（写不了就停，配置里不会留下没人知道原文的 hash）
    # 不跟符号链接、不截断地打开，再按文件描述符确认是普通文件（终端、管道、设备一律拒绝），然后才截断写入；不是就报错，配置不动
    try:
        fd = os.open(path_str, os.O_WRONLY | os.O_CREAT | os.O_NOFOLLOW | os.O_NONBLOCK, 0o600)
    except OSError as e:
        sys.exit("--out 打不开（%s）：必须是普通文件；配置没改" % e.strerror)
    if not stat.S_ISREG(os.fstat(fd).st_mode):
        os.close(fd)
        sys.exit("--out 必须是普通文件（不能是终端、管道、设备、符号链接）；配置没改")
    os.set_blocking(fd, True)
    os.ftruncate(fd, 0)
    os.fchmod(fd, 0o600)  # 覆写已有文件时 O_CREAT 的权限位不生效，这里再收紧一次
    with os.fdopen(fd, "w", encoding="utf-8") as f:
        f.write(code + "\n")
    print("码已写入 %s（权限 600）；别贴进仓库、日志、交付单" % path_str)


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--kind", choices=["titles", "weekly", "once"], default="", help="码类型：titles（洪荒称号）／weekly（每周一次）／once（一次性道具）")
    ap.add_argument("--titles", default="", help="titles 模式的称号 ID 列表，默认 52,53")
    ap.add_argument("--items", default="", help="weekly／once 模式的道具奖励，格式 ID:数量[,ID:数量]，如 2867:5")
    ap.add_argument("--weekday", type=int, default=4, help="weekly 模式的 ISO 星期（1=周一…4=周四…7=周日，默认 4）")
    ap.add_argument("--salt", default="", help="自定义盐（一般留空：titles 默认 honghuang-redeem-v2，其余默认 redeem-v1）")
    ap.add_argument("--write", action="store_true", help="把 hash 条目写进 redeem_codes.json")
    ap.add_argument("--out", help="新生成码原文写到这个文件（权限 600）；不用 --from-file 时必填")
    ap.add_argument("--from-file", help="从已有本机私密文件第一行读取码原文算哈希（不打印原文）")
    ap.add_argument("--note", default="")
    ap.add_argument("--check-file", help="从文件第一行读码核对（码不经命令行，免得进 shell 历史）")
    a = ap.parse_args()
    cfg = load_config()

    if a.check_file:
        code = read_code_file(a.check_file)
        hits = [e for e in cfg.get("codes", []) if e.get("hash") == code_hash(code, entry_salt(e))]
        if not hits:
            print("不对：配置里没有这个码")
            return 1
        e = hits[0]
        if isinstance(e.get("titles"), list):
            print("对：洪荒称号 %s" % e.get("titles"))
        elif e.get("rule") == "weekly":
            wd = int(e.get("weekday", 4))
            print("对：每%s 道具 %s" % (WEEKDAY_NAMES.get(wd, str(wd)), e.get("items")))
        else:
            print("对：一次性道具 %s" % e.get("items"))
        return 0

    kind = a.kind or ("weekly" if a.items else "titles")
    if a.from_file and a.out:
        ap.error("--from-file 和 --out 不能同时指定")
    if not a.from_file and not a.out:
        ap.error("生成码必须给 --out <文件>（或用 --from-file 从已有私密文件读码）：码原文不打印到终端")

    salt = a.salt or (SALT if kind == "titles" else DEFAULT_SALT)
    if kind == "titles":
        raw_titles = a.titles or "52,53"
        titles = [int(x) for x in raw_titles.split(",") if x.strip()]
        bad = [t for t in titles if t not in SAVE_TITLES]
        if not titles or bad:
            ap.error("--titles 只能是 52（洪荒首证）、53（洪荒·阿夜）")
        payload = {"rule": "once_device", "titles": titles}
    elif kind == "weekly":
        if a.weekday < 1 or a.weekday > 7:
            ap.error("--weekday 必须在 1～7 之间（1=周一…4=周四…7=周日）")
        try:
            items = parse_items(a.items)
        except ValueError as e:
            ap.error(str(e))
        payload = {"rule": "weekly", "weekday": a.weekday, "items": items}
    else:
        try:
            items = parse_items(a.items)
        except ValueError as e:
            ap.error(str(e))
        payload = {"rule": "once_device", "items": items}

    if a.from_file:
        code = read_code_file(a.from_file)
    else:
        code = new_code()
        write_code_file(a.out, code)

    entry = {"hash": code_hash(code, salt), "salt": salt, **payload}
    if a.note:
        entry["note"] = a.note

    if a.write:
        codes_list = cfg.setdefault("codes", [])
        if any(e.get("hash") == entry["hash"] for e in codes_list):
            print("配置里已有同一 hash，未重复追加（%s）" % entry["hash"])
            return 0
        codes_list.append(entry)
        CONFIG.write_text(json.dumps(cfg, ensure_ascii=False, indent="\t") + "\n", encoding="utf-8")
        print("已把 hash 写进 %s（%d 条）；hash＝%s" % (CONFIG.name, len(codes_list), entry["hash"]))
    else:
        print("没带 --write：配置没改；hash＝%s" % entry["hash"])
    return 0


if __name__ == "__main__":
    sys.exit(main())
