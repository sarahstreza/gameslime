#!/bin/sh
# Builds the disk that a new Slime Station 1 has, with Ooze on it, and the cartridge that installs it:
# scripts/build-disk.sh DISK CARTRIDGE
#
# Their dates are always the same, so their bytes are too.
set -eu
disk=$(realpath "$1")
cartridge=$(realpath "$2")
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
for page in games/station/ooze/board/*; do
  put "$page" "system/board/$(basename "$page")"
done
put games/station/ooze/welcome.txt welcome

# The cartridge has the same files, and the installer, which the kernel runs before the shell.
target/release/slime disk get "$disk" system/start "$made/kernel.slime"
cp "$disk" "$made/cartridge.disk"
disk=$made/cartridge.disk
program games/station/ooze/install.asm first
target/release/slime disk cartridge "$disk" "$made/kernel.slime" "$cartridge"
