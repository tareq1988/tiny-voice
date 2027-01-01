#!/bin/sh
set -eu
root=$(cd "$(dirname "$0")" && pwd)
export RUSTUP_HOME="$root/.toolchain/rustup" CARGO_HOME="$root/.toolchain/cargo"
export PATH="$CARGO_HOME/bin:$PATH" IPHONEOS_DEPLOYMENT_TARGET=17.0
cd "$root/Vendor/tinyasr"
cargo build --release --features c-api --target aarch64-apple-ios --target aarch64-apple-ios-sim
