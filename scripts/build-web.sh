#!/bin/sh
# Builds the web page into target/site, ready to serve or deploy.
set -eu
cd "$(dirname "$0")/.."

cargo build --quiet --release --locked -p slime-web --target wasm32-unknown-unknown
rm -rf target/site
cp -r web target/site
cp target/wasm32-unknown-unknown/release/slime_web.wasm target/site/slime.wasm
for game in games/*.asm; do
  cargo run --quiet --release --locked -p slime-cli -- asm "$game"
  mv "${game%.asm}.slime" target/site/
  rm "${game%.asm}.map"
done

commit=$(git rev-parse --short HEAD)
sed -i "s|<span id=\"build\">dev</span>|<span id=\"build\">$commit</span>|" target/site/index.html
grep -q "<span id=\"build\">$commit</span>" target/site/index.html
echo "built target/site from $commit"
