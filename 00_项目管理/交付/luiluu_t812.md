# T812 发行构建关闭测试模式／GM

- 改：`modes/xiyou/core/test_mode.gd` 的 `unlocked()` 在 `ReleaseEntry.is_release()` 时恒为 false（沿用现成发行判断）。`enabled()`、`set_enabled()`、GM 各函数、圣诞日期覆盖（`xmas_date_key()`／`sync_xmas_date()`）、设置页入口都经它，无绕过路径；已开过的玩家状态文件不读不删，存档不涉及。
- 断言：`xiyou_test_mode` 新增 t812.*：开发构建行为不变；`simulate_release` 下解锁文件＋开启状态＋日期覆盖都在，仍关、`NOW_OVERRIDE` 为空走真实时间、`set_enabled` 无效。
- 结果：xiyou_test_mode 88/88、xiyou_xmas_t808 70/70、xiyou_determinism 372/372、xiyou_lobby_debug_npc 12/12、发行空壳.py check 通过。
- 未跑：全量检查.sh。
