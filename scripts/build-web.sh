#!/bin/sh
# Builds the web page into target/site, ready to serve or deploy.
#
# Everything but index.html goes in a folder named after the commit. Browsers keep files for a
# while, so with fixed names a new page could load an old script.
set -eu
cd "$(dirname "$0")/.."

cargo build --quiet --release --locked -p slime-web --target wasm32-unknown-unknown
commit=$(git rev-parse --short HEAD)
files=target/site/$commit
rm -rf target/site
mkdir -p target/site
cp -r web "$files"
cp target/wasm32-unknown-unknown/release/slime_web.wasm "$files/slime.wasm"
cargo build --quiet --release --locked -p slime-cli
mkdir "$files/2" "$files/station"
for game in games/*.asm games/2/*.asm games/station/*.asm; do
  target/release/slime asm "$game"
  cartridge=${game%.asm}.slime
  mv "$cartridge" "$files/${cartridge#games/}"
  rm "${game%.asm}.map"
done
scripts/build-disk.sh "$files/station/station.disk" "$files/station/ooze.slime"
node scripts/make-directory.mjs "$files"

mv "$files/index.html" target/site/
sed -i "s|src=\"main.js\"|src=\"$commit/main.js\"|; s|<span id=\"build\">dev</span>|<span id=\"build\">$commit</span>|" target/site/index.html
grep -q "<span id=\"build\">$commit</span>" target/site/index.html
grep -q "src=\"$commit/main.js\"" target/site/index.html
echo "built target/site from $commit"
