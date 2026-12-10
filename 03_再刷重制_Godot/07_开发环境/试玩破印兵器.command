#!/bin/zsh
# T773 破印兵器样板试玩：开一份临时的启封档（存在 user://test_t773_trial），不碰真实存档。双击即可。
set -e
d="${0:A:h}"
exec "$d/godot" --path "$d/../01_Godot工程" -s res://tests/test_main_loop.gd res://tests/virtual_player/t773_trial.tscn
