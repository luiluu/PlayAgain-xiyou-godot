#!/bin/bash
cd "$(git rev-parse --show-toplevel)"
B=03_再刷重制_Godot/07_开发环境/云端量数.py
PP=tests/virtual_player/t867_peak_probe.tscn
P="--tier=all --book-build=lianyu --noisy --cap-nine=0 --force-all-tiers --raw-fallback --event-tail"
W="--wait 5 --no-check --jobs 3"
case $1 in
 pko) python3 $B run $PP --name t871-r2pko --seeds 1-10 --shards 4 $W --each actor=163,167,94 --each on=0,1 -- $P --actors={actor} --t871={on};;
 p47) python3 $B run $PP --name t871-r2p47 --seeds 1-10 --shards 2 $W --each on=0,1 -- $P --act-tail --actors=47 --t871={on};;
 pkm) python3 $B run $PP --name t871-r2pkm --seeds 1-10 --shards 4 $W --each actor=142,71,21,98 --each on=0,1 -- $P --mat-weapon --actors={actor} --t871={on};;
 p99) python3 $B run $PP --name t871-r2p99 --seeds 1-10 --shards 2 $W --each wear=0,4994 -- $P --mat-weapon --actors=99 --wear={wear};;
 boss) python3 $B run tests/virtual_player/t867_boss_bench.tscn --name t871-r2boss --seeds 1-3 --shards 6 $W --each actor=163,167,47,94,142,71,21,98 --each mode=now,t870 -- --mode={mode} --actors={actor} --floors=28,31,36 --seeds={SEED} --max-turns=25 --out={OUT}.jsonl;;
 fox) python3 $B run tests/virtual_player/t867_boss_bench.tscn --name t871-r2fox --seeds 1-5 --shards 2 $W --each mode=now,t870,fox2 -- --mode={mode} --actors=98 --floors=28,31,36 --seeds={SEED} --max-turns=25 --out={OUT}.jsonl;;
 foes) python3 $B run tests/virtual_player/t867_foes.tscn --name t871-r2foes --seeds 1 --shards 3 $W --each actor=163,167,47,94,142,71,21,98 --each mode=now,t870 -- --mode={mode} --ids={actor} --seeds=3 --foes-list=1,3 --out={OUT}.json;;
 w21d) python3 $B run tests/virtual_player/t858_weak_bench.tscn --name t871-r2w21d --seeds 1-10 --shards 2 $W -- --keys=w21 --scene=dummy --foes=1 --full-mp --max-turns=20 --floor=31 --seeds={SEED} --out={OUT}.json;;
 w21b) python3 $B run tests/virtual_player/t858_weak_bench.tscn --name t871-r2w21b --seeds 1-10 --shards 2 $W -- --keys=w21 --scene=boss --foes=1 --full-mp --max-turns=20 --floor=28 --seeds={SEED} --out={OUT}.json;;
esac
echo "RC $1 $?"
[ "$1" = r3 ] && python3 $B run $PP --name t871-r3p167 --seeds 1-10 --shards 1 $W -- $P --actors=167 --t871=1
