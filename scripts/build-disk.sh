#!/bin/sh
# Builds the disk that a new Slime Station 1 has, with Ooze on it: scripts/build-disk.sh FILE
#
# Its dates are always the same, so its bytes are too.
set -eu
disk=$(realpath "$1")
cd "$(dirname "$0")/.."
cargo build --quiet --release --locked -p slime-cli
made=$(mktemp -d)
trap 'rm -r "$made"' EXIT

put() {
  target/release/slime disk put "$disk" "$1" "$2" --time "1995-11-24 09:00"
}
program() {
  target/release/slime asm "$1"
  mv "${1%.asm}.slime" "$made/program.slime"
  rm "${1%.asm}.map"
  put "$made/program.slime" "$2"
}

rm -f "$disk"
target/release/slime disk new "$disk" "Slimegate"
program games/station/ooze/kernel/kernel.asm system/start
program games/station/ooze/shell.asm system/shell
for source in games/station/ooze/programs/*.asm; do
  program "$source" "system/programs/$(basename "$source" .asm)"
done
put games/station/ooze/welcome.txt welcome
