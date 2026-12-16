# 交付：luiluu/t824

- 车道／工作者：发版链路／小A（ag，luiluu/t824，gemini-4-neon-high）
- 状态：可合并

## 推荐方案与结论总览（T824）

- **推荐主方案（治本＋下载协议兼容，已实测；自家仓库待首传验证）：Gitee Release 附件直链**（`https://gitee.com/kyoluu/play-again_-xiyou_-kyo/releases/download/<tag>/patch_<base>_<code>.pck`）替代超 10 MB 会 403 的 Gitee raw；`gh-proxy.com`、4 个 `jsDelivr` 域名、`raw.githubusercontent.com` 全部保留作兜底镜像。
- **配合方案（可选省流量）：大贴图有损 WebP 瘦身**——解剖 `patch_894_903.pck`（10,938,268 字节）发现 59 张无损贴图占 5.04 MB，`cwebp -q 85` 可立省约 3.13 MB（补丁降到 ~7.81 MB），让所有玩家少下约 30% 流量；但同一底包继续累积仍会再破 10 MB，只宜作配合优化（本单未改美术 `.import`，免未经视觉确认改动画面）。
- **改动量**：小且安全。本分支已完成发布工具（含 R1 返修）与客户端防御改动（4 个文件）：
  - `03_再刷重制_Godot/07_开发环境/发布补丁.py`：
    - 新增 `--gitee-release-tag <tag|auto>` / `--gitee-patch-url <https://gitee.com/<发版仓库>/releases/download/<tag>/<本次补丁名>>`（严格校验路径与文件名，拒绝 `@`、查询串、`#` 及跳转后的 `foruda.gitee.com` 地址）与 `--reuse-patch <已导出.pck>`（支持「先导出 → Kyo 传附件 → 核对 → 签名」两步流程且不重新导出；强制文件名必须为 `patch_<底包>_<本次>.pck`，并在复用前重跑删除条目检查、发行内容审计、资源加密扫描，任何一道不过即中止不签名）；
    - **签名前硬核对（R1 必改 1）**：传了 Gitee Release 参数时，在任何 git 提交和签名之前先匿名下载附件（同客户端请求头、最多 4 跳且拒绝非绝对 `https://` 重定向），逐字节核对大小与 SHA-256；404、HTML 页、大小不对、校验和不对或超时一律报错退出，绝不签出新 `channel.sig`、不动任何发版仓库；
    - **同号重跑保护（R1 必改 2）**：动任何发版仓库前只读预检两仓状态，消除 `KeyError` 与半截提交；不传新参数同号重跑保持旧版行为（干净报错返回 1、不签名、两仓 HEAD 不变）；传新参数从 raw 同号切走 Release 且附件核对通过时，复用 GitHub 现有包提交（先确认 HEAD 里 `.pck` 字节与 SHA-256 一致）并同步提交两仓；
    - **不加 `--stage` 留占位（R1 必改 3）**：未传 `--stage` 时即使带新参数也保留 `https://example.invalid/...` 占位地址；
    - 超 10 MB 未切 Release 时打 `⚠` 预警并提示两步命令；超 20 MB（jsDelivr 上限）打 `⚠` 预警；`--verify-online` 统一带与游戏客户端一致的 `User-Agent: xiyou-godot-update`；不传新参数时与 `main` 旧版 6 步实测逐字节一致。
  - `03_再刷重制_Godot/01_Godot工程/core/update_install.gd`：`_fetch_to()` 收到非 200/206（非 3xx，如 403/404/5xx）直接关闭连接返回状态码，不再把 403 错误正文写进 `.chunk` 也不再发虚假非零进度（仅 +4 行，R1 未再改动）。
  - 对应单测：`03_再刷重制_Godot/07_开发环境/测试发布补丁.py` 扩展 `T824GiteeReleaseTests`（覆盖 404／200 HTML／同长度 HTML／大小不对／SHA 不对／超时／重定向守卫、`--reuse-patch` 不重导＋传错文件＋文件名强校验＋删除条目／发行内容审计／加密扫描三道检查、同号重跑与原子性、不加 `--stage` 留占位、严格 URL 校验，全套 48/48 通过）；`03_再刷重制_Godot/01_Godot工程/tests/xiyou_update_install.gd` 5 项断言（全套 69/69 通过）。
- **对旧客户端（底包 894～code 902）是否有效**：**下载协议兼容，已实测；自家仓库待首传验证**（主机仍是 `gitee.com`，旧客户端 `XUpdateCheck.url_rank()` 自动判为 Rank 0；2 跳 302 全为绝对 `https://`、无需登录／Cookie／Referer，已用真 Godot 4.7.2 未改代码实跑公开仓通过，待 Kyo 首次往发版仓上传附件实测）。
- **要不要 Kyo 动手**：
  - **不花钱、不注册新账号、不碰发版私钥**。
  - **每次发 >10 MB 补丁需 Kyo 按下方 5 步在 Gitee 网页传附件（约 10 秒）**：第一步由工具本地导出 `patch_*.pck` → Kyo 建发行版上传附件并把下载链接发回来 → 第二步工具用 `--reuse-patch` 匿名下载核对字节数和 SHA-256 通过后再签名提交 → Kyo 回「推」后推送并 `--verify-online`。
  - **对已发 0.06.01 是否补救**：现状旧客户端遇 Gitee raw 403 会立刻切到 `gh-proxy.com`／`jsDelivr` 并未卡死，建议暂不补、留到 0.06.02 启用；若需先验证自家仓库匿名直链，可随时先按下面步骤上传一次 `patch_894_903.pck`（不改清单，对玩家零影响）。

---

## 给 Kyo 的操作说明（上传超 10 MB 补丁到 Gitee 发行版，共 5 步）

1. **打开 Gitee 发行版页**：浏览器登录 Kyo 的 Gitee 账号，打开 `https://gitee.com/kyoluu/play-again_-xiyou_-kyo/releases`，点击右上角 **「新建发行版」**。
2. **填写标签与标题**：**标签（Tag）** 填发版单指定的英文编号（如 `patch-894-904`，仅用英文字母、数字和 `-` `.` `_`，勿含空格或中文）；**标题** 填版本号（如 `v0.06.02 补丁`）；目标分支保持 `main`。
3. **上传补丁附件**：在页面下方 **「附件」** 处，把第一步导出的 `.pck` 文件（如 `05_发布/补丁/dev904/patch_894_904.pck`，**不要修改文件名**）拖入上传，等进度到 100%。
4. **发布发行版**：不要勾选「预览版」或设为私有，点击 **「创建」** 发布；进入刚创建的发行版详情页，在底部附件列表中找到该 `.pck` 文件。
5. **复制直链发回来**：右键该 `.pck` 附件选 **「复制链接地址」** 并把链接发回来（形如 `https://gitee.com/kyoluu/play-again_-xiyou_-kyo/releases/download/<标签>/patch_<底包>_<新号>.pck`，**不要点下载后去复制跳转出的 `foruda.gitee.com?...token=` 临时链接**）；工具会自动匿名下载核对字节数与 SHA-256，核对无误后才签名并备好本地提交，等 Kyo 回「推」再推送。

---

## 一、已装旧版客户端（底包 894～code 902）硬约束核查

核对 `git diff 306d3ad5a..7ee6f42b2`（`patch/v0.04` 从底包 `dev.894` 到 `dev.903`，且与当前 `main` 一致）：`core/boot_patch.gd`、`core/update_install.gd` 在 894～903 间**一行未改**；`core/update_check.gd` 的清单解析、校验和地址排序逻辑也**一行未改**。

1. **清单字段（`channel.json`）**：
   - 必须 `schema == 1`，`latest.code > 0`，`latest.version` 为字符串；多出未知字段会被静默忽略。
   - `bases["894"]["patch"]` 必须含正整数 `code`/`size`、64 位十六进制 `sha256`、非空数组 `urls`，且**数组里每一条都必须以 `https://` 开头**（任一条不是 `https://` 会导致整条补丁判无效、退化为提示换整包）。
   - 不限制域名白名单，但受 `order_urls()` 强排序控制。
2. **关键发现：`XUpdateCheck.url_rank()` 地址排序规则**：
   - Rank 0：`host == "gitee.com"` 或 `host.ends_with(".gitee.com")`
   - Rank 1：`u.begins_with("https://gh-proxy.com/")`
   - Rank 2：`host.ends_with("jsdelivr.net")`
   - Rank 3：`host == "raw.githubusercontent.com"`
   - Rank 4：**其余所有域名**
   - **直接后果**：若引入 GitCode、腾讯云 CNB、AtomGit、OSS/COS、R2 等非 `gitee.com` 域名同时保留现有 GitHub 镜像，**旧客户端会把新国内源排到 Rank 4（最后一位），甚至排在会超时的 `raw.githubusercontent.com` 之后**；而 **Gitee Release 附件直链主机是 `gitee.com`，旧客户端自动排 Rank 0（首位）**。
3. **下载器（`XUpdateInstall._fetch_to`）协议约束**：
   - 使用 Godot `HTTPClient` 直连，固定头 `Accept: */*`、`User-Agent: xiyou-godot-update`，**不带 Cookie、不带 Referer**。
   - 跟随 `301/302/303/307/308`，上限 `MAX_REDIRECTS = 4`（最多 4 跳重定向）；要求 `Location` 为绝对 `https://`（拒绝相对路径、拒绝从 https 降级 http）。
   - 断点续传时发 `Range: bytes=<have>-`；服务器支持 `206` 则续接，服务器忽略 `Range` 回 `200` 且下完 `got == total` 则整份覆盖 `.part`，同样成功。
   - 只认单个完整 `.pck` 文件并由 `boot_patch.gd` 单次 `load_resource_pack` 载入。

---

## 二、客户端遇 403 行为实测与核查

**测试地点说明**：以下全部联网实测于 2026-12-16 在本机 Mac 执行，网络出口位于**荷兰阿姆斯特丹（AS26277 ServerPoint.com）**；**国内真实下载速度未测**。

1. **Gitee raw 10 MB 边界实测**（只读，未推送任何文件）：
   - `patch_894_902.pck`（9,719,236 B，<10 MB）：`302 Found` → `raw.giteeusercontent.com?...signature=...`（可匿名下）。
   - `patch_894_903.pck`（10,938,268 B，>10 MB）：`HTTP/1.1 403 Forbidden`，`Content-Length: 55`，`Connection: keep-alive`，正文 `[session-...] large file require login for access.`。
   - 同 `channel.json` 其余 6 个地址（`Range: bytes=0-1023`）：`gh-proxy.com` 206（1.55s）、`fastly.jsdelivr.net` 206（1.03s）、`raw.githubusercontent.com` 206（1.18s）、`cdn/gcore/testingcf.jsdelivr.net` 200（1.09～2.05s）全部可用。
2. **旧客户端遇到 403 换下一个地址要等多久**：
   - **不会等 30 秒超时（`STALL_SEC = 30`）**。因为 Gitee 403 立即返回 `Content-Length: 55` 且 `Connection: keep-alive`，Godot `HTTPClient` 读完 55 字节即切回 `STATUS_CONNECTED` 返回 `403`，`download()` 删除 `.chunk` 并 `i += 1` 立刻请求 `urls[1]`（`gh-proxy.com`）。
   - 真 Godot 4.7.2 跑现网 `XUpdateInstall` 实测（荷兰出口）：Gitee 403 耗时 4,930 ms（跨洲 TLS＋1 RTT，国内通常 <1 秒，未实测），从 403 返回到发出下一个地址请求间隔仅 **1 ms**。
3. **有没有把失败提示给玩家**：
   - **单源 403 完全静默**：只要后续镜像成功，玩家看不到任何失败提示，控制台也无报错日志。
   - **顺带发现的旧版小瑕疵**：旧客户端 `_fetch_to()` 未对非 200/206 提前返回，会把 55 字节 403 文案写入 `.chunk` 并先发一次 `progress(55, total)`（界面瞬间闪一下 `1 KB / 10.4 MB`），1 ms 后再归零切源。本分支已在 `core/update_install.gd` 修复（供后续版本受益）。
   - **全部源都失败时**：`XUpdatePage` 进入 `FAILED`（标题「下载没完成」／强制更新「更新没完成」），正文仅显示泛化提示「网络不通或文件不对。」，**不展示 HTTP 403 状态码或具体失败网址**。

---

## 三、四方案实测对比

| 方案 | 实测结果（荷兰阿姆斯特丹出口；国内真实速度未测） | 对旧客户端（894～902）是否有效 | 容量／限制与风险 | 要不要 Kyo 动手 |
| --- | --- | --- | --- | --- |
| **A. Gitee Release 附件直链**（**推荐主方案**） | 用 `User-Agent: xiyou-godot-update`、免登录、无 Cookie 实测 8 个公开仓全通（含个人非 GVP 仓 `AimRT/boost` 92.5 MB、`ruitao_admin/godoos` 67.5 MB、`sillybot/binary` 1.25 MB、`witersen/SvnAdminV2.0` 1.49 MB、`smallc/SpringBlade` 2.96 MB、`kingparks/cursor-vip` 4.97 KB，以及 GVP 仓 `dromara/TLog` 12.6 MB、`dromara/northstar` 80.8 MB）：<br>· 全为 **2 跳 302**（`releases/download` → `attach_files/.../download` → `foruda.gitee.com/attach_file/...?token=...`）→ **200 OK**；<br>· 无 Referer 及外部 Referer（`https://other.example.com/`）均 200，**无防盗链拦截**；<br>· **真 Godot 4.7.2 `XUpdateInstall` 实跑下载＋校验通过**；<br>· `foruda.gitee.com` 忽略 `Range` 头返回 200（`XUpdateInstall` 兼容：首次下载无影响；断线后已收字节留 `.part` 自动切 `gh-proxy` 206 续传，重试整份覆盖也通过）。 | **下载协议兼容，已实测；自家仓库待首传验证**（排首位 Rank 0）。 | · 社区版单附件上限 **100 MB**、单仓附件总容量 **1 GB**（仓库附件与发行版附件合计算，定期删旧 Release 即可）；`.pck` 扩展名、实名与审核限制待自家仓库首传验证；<br>· 顺带停止把大 `.pck` 塞进 Gitee Git 历史（当前 `.git` 已 69 MB，远离 500 MB 仓上限）；<br>· 需注意补丁超 **20 MB** 时 jsDelivr 4 源会拒传（已加 20 MB 预警）；<br>· 备用源（gh-proxy、jsDelivr、GitHub）须永久保留作兜底。 | **轻度**：不配 Token 时每次发 >10 MB 补丁按上方 5 步在 Gitee 网页传附件约 10 秒；可选配一次 Gitee PAT 自动化。不注册新号、不花钱。 |
| **B. 补丁瘦身**（**配合方案**） | 拆解 `patch_894_903.pck`（10,938,268 B，365 条目）：<br>· `.ctex` 贴图 **7.14 MB（65.3%）**，其中 **59 张无损 `WEBP(VP8L)`（`compress/mode=0`）占 5.04 MB**（Top：`hall_stage4_vortex_abyss.png` 1.22 MB、`Map225_ground.png` 817 KB、`Map195_ground.png` 641 KB、`hall_stage4_backdrop.png` 424 KB、`Map018_ground.png` 286 KB、`lobby_eerie_tree.png` 214 KB、`battle_winter_maw_tree.png` 150 KB）；19 张 `rift4` webp 已有损（q=0.85）占 2.10 MB；<br>· 171 个 `.gdc` 脚本 **3.04 MB（27.8%）**（无压缩＋AES 加密，基本不可瘦）；`uid_cache.bin` 295 KB、`rift4_comic_sfx.ogg` 286 KB、`global_script_class_cache.cfg` 91 KB；<br>· 实测 `cwebp` 压 59 张无损图：**q=85 省 3.13 MB（补丁→~7.81 MB）**，**q=80 省 3.41 MB（→~7.52 MB）**，**q=75 省 3.64 MB（→~7.30 MB）**。 | **100% 有效**（降回 <10 MB 即可恢复 Gitee raw，且全员省流量）。 | **治标不治本**：同一底包再累积新内容仍会破 10 MB；改 `.import` 需区分大图背景（可压 q=0.85）与像素小图标（留无损）并目视验收。 | 长期由车道改 `.import` 即可；若要立刻重出 0.06.01 需重新导出发版。 |
| **C. 其他国内免费静态托管**（GitCode／腾讯云 CNB／AtomGit） | 实测公开大附件匿名下载（`User-Agent: xiyou-godot-update`）：<br>· **GitCode**（`CherryHQ/cherry-studio` 308 MB）：1 跳 302 → `file-cdn.gitcode.com`，**200/206 全通**；<br>· **腾讯云 CNB**（`CubeSandbox` 258 MB）：1 跳 302 → `asset.cnb.cool`，**200/206 全通**（免费 100 GiB）；<br>· **AtomGit**：未找到现成 >10 MB 公开附件，未实测；<br>· 另测第三方 GitHub 代理：`gh-proxy.com` 206 通、`gh-proxy.org` 206 通、`ghfast.top` SSL EOF 失败。 | **对旧客户端基本无效**。旧端 `url_rank()` 把一切非 `gitee.com`／`gh-proxy.com`／`jsdelivr.net`／`raw.githubusercontent.com` 域名排在 **Rank 4（垫底，在 GitHub raw 之后）**，不会优先走国内源。 | 需注册新账号、多维护仓库；适合未来发新整包升级 `url_rank()` 后再作国内第二源。 | 需要注册新账号并建仓，**不推荐作为 T824 首选**。 |
| **D. 分片（拆小包／多 pck）** | 代码核查定论，无需联网。 | **完全不支持**。旧端 `valid_patch` 仅认单文件 `size`/`sha256`，`download` 仅写单 `.pck`，`boot_patch.gd` 仅单次 `load_resource_pack` 且不可热更。 | 强行做需先发 <10 MB 过渡补丁改 `update_install.gd` 做拼接，工程复杂且多损坏风险，远不如 Gitee Release。 | 不推荐。 |

---

## 变更记录草稿

## 2026-12-16 【ag·小A·未经审查】T824：补丁超 10 MB Gitee raw 403 方案实测、Gitee Release 直链支持与客户端 403 快切（dev.待定）

- 排查底包 894～code 902 已装旧客户端的更新协议约束：确认 `XUpdateCheck.url_rank()` 仅将 `gitee.com`/`*.gitee.com` 排 Rank 0（其余非 GitHub 域名全落 Rank 4），旧客户端不支持分片，遇到 403 时会在读完 55 字节错误正文后立即（1 ms）切下一个镜像且单源失败对玩家静默。
- 荷兰阿姆斯特丹出口实测（国内真实速度未测）：Gitee Release 附件直链 8/8 公开仓（含 92.5 MB、67.5 MB 个人非 GVP 仓）免登录、无 Cookie、无 Referer/外域 Referer 均 2 跳 302 返回 200，真 Godot 4.7.2 `XUpdateInstall` 实跑下载与校验通过；拆解 `patch_894_903.pck`（10.94 MB）确认 59 张无损 `.ctex` 占 5.04 MB，`cwebp -q 85` 可省约 3.13 MB；GitCode 与腾讯云 CNB 实测支持 200/206 匿名下载，但在旧客户端排 Rank 4 不适用。
- 落地改动（含 R1 复核返修）：
  - `03_再刷重制_Godot/07_开发环境/发布补丁.py`：新增 `--gitee-release-tag <tag|auto>`、`--gitee-patch-url <https://gitee.com/<发版仓库>/releases/download/<tag>/<本次补丁名>>`（严格校验仓库、路径、tag 与补丁名，拒绝 `@`、查询串、`#` 及跳转后的 `foruda.gitee.com`）与 `--reuse-patch <已导出.pck>`（支持先导出 → 上传 → 核对 → 签名两步流程且不重新导出，强制文件名必须为 `patch_<底包>_<本次>.pck`，并重跑删除条目／发行内容审计／加密扫描）；签名前先匿名下载附件逐字节核对大小与 SHA-256（404、HTML 页、大小/SHA 不一致、超时或非绝对 `https://` 重定向一律中止不签名不提交）；动仓库前只读预检两仓避免同号重跑 `KeyError` 与半截提交（不传新参数同号重跑干净报错返回 1，传新参数同号改走 Release 时核验并复用 GitHub 包提交）；不加 `--stage` 时保留 `example.invalid` 占位地址；保留 10 MB／20 MB 预警与 `--verify-online` 同口径请求头。
  - `03_再刷重制_Godot/01_Godot工程/core/update_install.gd`：`_fetch_to()` 遇到非 200/206（非 3xx）状态码立刻关闭连接并返回，不再写错误页到 `.chunk`、不再触发虚假非零进度闪烁（R1 未改动）。
  - 补专项：`测试发布补丁.py` 扩展 `T824GiteeReleaseTests`（覆盖 404／HTML／大小不对／SHA 不对／超时、两步 `--reuse-patch` 及传错文件／文件名不对／三道导出审计不过、同号重跑、不加 `--stage` 留占位、严格 URL 校验，全套 48/48 通过）；`tests/xiyou_update_install.gd` 新增 5 项断言（全套 69/69 通过）。
- 验证（没跑云端：本单要求不推线上仓库、不合并，已在本机跑齐全部专项、工具回归与旧版逐字节对照）：
  - `python3 03_再刷重制_Godot/07_开发环境/测试发布补丁.py`：48/48 OK（全用临时密钥与临时仓库，未碰发版私钥）
  - 与 `main` 旧版 `发布补丁.py` 不传新参数 6 步对照（只导出、dry-run、stage、同号重跑、11 MB stage、full-only）：退出码、产物与两仓提交号全部逐字节一致
  - `python3 03_再刷重制_Godot/07_开发环境/工具回归.py`：25/25 全部通过
  - `python3 03_再刷重制_Godot/07_开发环境/语法检查.py`：1481 个 `.gd`，0 个问题（R1 未改 `.gd`）
  - `python3 03_再刷重制_Godot/07_开发环境/发行空壳.py check`：117 个脚本 1285 个函数全齐（R1 未改 `.gd`）
  - 本机 Godot 无头专项（`--audio-driver Dummy`，R0 已通过、R1 未改 `.gd`）：`xiyou_update_install` 69/69、`xiyou_update_check` 116/116、`xiyou_force_update` 55/55、`xiyou_whats_new` 80/80、`xiyou_t369_update_skin` 60/60

## 交接板

- 下一步：请 Kyo 拍板是否采纳「Gitee Release 附件直链（为主）＋大贴图有损 WebP 瘦身（可选配合）」，以及是否对已发 0.06.01 补建一次 Gitee Release 或从 0.06.02 起用。
- 用户试玩说明：无（本单为发版工具与底层下载器防抖改动，未推送任何线上内容）。
- 需要用户决定：
  1. 确认发 >10 MB 补丁启用 `--gitee-release-tag auto`（每次发版需在 Gitee 网页拖上传 `.pck` 附件约 10 秒；若要全自动可后续再接 Gitee PAT）。
  2. 已发 0.06.01 是否补传 Gitee Release 并重签 `channel.json`，或直接留到 0.06.02 启用。
  3. 是否单开小单将 `hall_stage4_*`、`adjacent_stage4/Map*_ground`、`lobby_eerie_tree`、`battle_winter_maw_tree` 等大背景无损贴图改为 `compress/mode=1`（有损 WebP q=0.85，可立省约 3.1 MB 补丁流量）。

## 进度账

- 发版链路：无主表百分比变化（T824 补丁超 10 MB 方案调研、实测与工具／下载器安全落地）。

## 可优化（流程／工具／效率）

- 已做：`发布补丁.py --verify-online` 统一携带 `User-Agent: xiyou-godot-update` 与 `Accept: */*`（回退：恢复直接 `urlopen(url)`），使线上核对与真客户端同口径。
- 建议：大尺寸背景／地图底图（如 1000px 以上非像素小图标）在 `.import` 统一使用 `compress/mode=1`（lossy WebP q=0.85），单次可省 3+ MB 补丁体积；归美术／内容车道并经实机目视确认。
- 建议：下次出新整包（换底包）时顺手调整 `XUpdateCheck.url_rank()`，允许清单显式指定的国内镜像（如 CNB / GitCode）不再被旧硬编码压到 Rank 4。

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XUpdateInstall._fetch_to` | 调用方 1 处（`git grep -nE '(^|[^[:alnum:]_])_fetch_to[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`） | 调用方 1 处逐处结论：`core/update_install.gd:119`（`download()` 内）；原先收到非 200/206（如 403/404）会写完错误正文后返回状态码，由 `download()` 的 `else` 分支删 `.chunk` 并 `i += 1`。改为收到非 200/206 直接关闭连接并返回同一状态码，`download()` 分支完全一致，且避免把错误页写盘和发一次虚假非零 `progress`。 |

## 本分支提交

- `b9ba3c80d` T824：发布补丁支持 Gitee Release 附件直链与超 10 MB 预警；客户端 403/非 200 响应直切不发虚假进度
- `e2b1522c3` T824 交付单：超 10 MB 补丁方案实测、旧客户端兼容性与推荐方案
- `3f839c811` T824 R1：发布补丁签名前匿名核对附件、支持 `--reuse-patch`、修同号重跑 KeyError 与严格 URL 校验
- `b194eb3e6` T824 R1 交付单：补充 Kyo 5 步操作说明与返修验证记录
- `96051fa22` T824 R1 P2：`--reuse-patch` 强制文件名与重跑导出三道审计（删除条目／发行内容／加密扫描）
- （本交付单更新提交待补号）
