#!/bin/bash
cd /home/naguales/Projects/survival-fps-20261104-163445
godot-mono --path . -- --seed=${1:-4324084942523386194} 2>&1 | tee /tmp/game_run.log | grep --line-buffered -E "ERROR|SCRIPT|Parse|ARCH"
