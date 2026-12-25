#!/bin/sh
# Builds the libretro core for each platform given, into target/libretro/<platform>.
# Usage: scripts/build-libretro.sh <platform>...
#
# linux-x86_64 linux-aarch64 linux-armv7: need `pip install cargo-zigbuild==0.20.1 ziglang==0.14.1`,
#   which links for an old glibc, so that the core also loads on systems from 2014 on.
# android-arm64 android-armv7 android-x86_64: need the NDK, at $ANDROID_NDK_HOME.
# windows-x86_64: on Windows. macos: on a Mac, for both kinds of CPU at once.
set -eu
cd "$(dirname "$0")/.."

# Netplay compares the versions, so they say which commit they are.
SLIME_COMMIT=$(git rev-parse --short=7 HEAD)
export SLIME_COMMIT

# The toolchain of rust-toolchain.toml. `rustup target add` would install it too, but that is deprecated,
# and sometimes stops halfway on GitHub's machines.
rustup toolchain install >&2

# Build for a Rust target with a Cargo command, and say where the library is.
# For the tests the crate is of two types. With only this one, the linker can optimize all of it.
build() {
  command=$1 target=$2 file=$3
  rustup target add "${target%.2.17}" >&2
  $command rustc --quiet --release --locked -p slime-libretro --lib --crate-type cdylib --target "$target" >&2
  echo "target/${target%.2.17}/release/$file"
}

linux() {
  build cargo-zigbuild "$1.2.17" libslime_libretro.so
}

# For a Rust target, and what the NDK calls its CPU.
android() {
  # Newer phones have memory pages of 16 KB. With `defs`, a function that Android does not have is an
  # error now, and not a core that does not load.
  flags="-C link-arg=-Wl,-z,max-page-size=16384,-z,defs"
  linker=$(echo "$ANDROID_NDK_HOME"/toolchains/llvm/prebuilt/*/bin/"$2"21-clang)
  variable=$(echo "$1" | tr a-z- A-Z_)
  export "CARGO_TARGET_${variable}_LINKER=$linker" "CARGO_TARGET_${variable}_RUSTFLAGS=$flags"
  build cargo "$1" libslime_libretro.so
}

for platform; do
  folder=target/libretro/$platform
  name=slime_libretro.so
  case $platform in
    linux-x86_64) library=$(linux x86_64-unknown-linux-gnu) ;;
    linux-aarch64) library=$(linux aarch64-unknown-linux-gnu) ;;
    linux-armv7) library=$(linux armv7-unknown-linux-gnueabihf) ;;
    android-arm64) library=$(android aarch64-linux-android aarch64-linux-android) ;;
    android-armv7) library=$(android armv7-linux-androideabi armv7a-linux-androideabi) ;;
    android-x86_64) library=$(android x86_64-linux-android x86_64-linux-android) ;;
    windows-x86_64)
      # Without the C library inside, people would have to install it.
      export RUSTFLAGS="-C target-feature=+crt-static"
      library=$(build cargo x86_64-pc-windows-msvc slime_libretro.dll)
      name=slime_libretro.dll
      ;;
    macos)
      name=slime_libretro.dylib
      library=target/$name
      lipo -create -output "$library" \
        "$(build cargo x86_64-apple-darwin libslime_libretro.dylib)" \
        "$(build cargo aarch64-apple-darwin libslime_libretro.dylib)"
      ;;
    *)
      echo "there is no platform '$platform'; this script says at its start which there are" >&2
      exit 1
      ;;
  esac
  case $platform in android-*) name=slime_libretro_android.so ;; esac
  rm -rf "$folder"
  mkdir -p "$folder"
  cp "$library" "$folder/$name"
  cp crates/libretro/slime_libretro.info "$folder/"
  echo "built $folder/$name from $SLIME_COMMIT"
done
