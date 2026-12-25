#!/bin/sh
# Assembles every game into a folder, with those for Game Slime 2 in its folder `2`.
# Usage: scripts/build-games.sh <folder>
set -eu
folder=$(mkdir -p "$1/2" && cd "$1" && pwd)
cd "$(dirname "$0")/.."

cargo build --quiet --release --locked -p slime-cli
for game in games/*.asm games/2/*.asm; do
  target/release/slime asm "$game"
  cartridge=${game%.asm}.slime
  mv "$cartridge" "$folder/${cartridge#games/}"
  rm "${game%.asm}.map"
done
