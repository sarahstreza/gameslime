#!/bin/sh
# Copies every cartridge of a built site into target/cartridges, with a folder for each console,
# ready to copy among other ROMs. Run scripts/build-web.sh first.
set -eu
cd "$(dirname "$0")/.."

rm -rf target/cartridges
mkdir -p target/cartridges/gameslime target/cartridges/gameslime2
cp target/site/*/*.slime target/cartridges/gameslime/
cp target/site/*/2/*.slime target/cartridges/gameslime2/
