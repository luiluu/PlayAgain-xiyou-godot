## ✗ 云端选测有失败

- 提交 8771f7c9cc（ci/luiluu/t889），选测（基准 ce4d4a4f6058d58a7cc27579891b5feb3bd94b96），695 个场景、16 片，最长一片 16.9 分钟
- 失败场景 6 个：tianqi_qiling.tscn、xiyou_text_batch23.tscn、xiyou_tianqi_alien_finale.tscn、xiyou_tianqi_runewords.tscn、xiyou_tianqi_t566.tscn、xiyou_tianqi_t778_suit_signatures.tscn（日志在运行页的 logs-shard-* 附件）
- 第 1、2、5、7、9、11、13、16 片没有交回结果（任务出错或超时，看运行页）
- 偶发（并行时失败、单跑通过，算通过）：xiyou_tianqi_t838_half_hit.tscn
- 运行页：https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/51439853420
