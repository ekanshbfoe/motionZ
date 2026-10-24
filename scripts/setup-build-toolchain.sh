#!/usr/bin/env bash
# Installs the motionZ build toolchain under $SDK_ROOT (default /data/sdk).
# Accepts the Android SDK licences: run only with the project owner's consent.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
source "$here/build-env.sh"
mkdir -p "$SDK_ROOT"

if [ ! -x "$SDK_ROOT/flutter/bin/flutter" ]; then
  git clone -b stable --depth 1 https://github.com/flutter/flutter.git "$SDK_ROOT/flutter"
fi
flutter config --no-analytics >/dev/null

if [ ! -x "$ANDROID_HOME/cmdline-tools/latest/bin/sdkmanager" ]; then
  url=$(curl -s https://developer.android.com/studio | grep -oE 'https://dl.google.com/android/repository/commandlinetools-linux-[0-9]+_latest.zip' | head -1)
  tmp=$(mktemp -d); curl -sSL -o "$tmp/c.zip" "$url"
  mkdir -p "$ANDROID_HOME/cmdline-tools"; unzip -q "$tmp/c.zip" -d "$tmp"
  mv "$tmp/cmdline-tools" "$ANDROID_HOME/cmdline-tools/latest"; rm -rf "$tmp"
fi
yes | sdkmanager --licenses >/dev/null || true
sdkmanager "platform-tools" "platforms;android-36" "build-tools;36.0.0" "ndk;$ANDROID_NDK_VERSION"

rustup target add aarch64-linux-android armv7-linux-androideabi x86_64-linux-android
command -v cargo-binstall >/dev/null || curl -L --proto '=https' --tlsv1.2 -sSf \
  https://raw.githubusercontent.com/cargo-bins/cargo-binstall/main/install-from-binstall-release.sh | bash
cargo binstall -y cargo-ndk flutter_rust_bridge_codegen@2.13.0 cargo-deny

# Headless Mesa GLES/EGL for host golden-frame tests; clang/cmake for native deps.
sudo apt-get install -y libegl-dev libgles-dev libegl-mesa0 libgl1-mesa-dri clang cmake ninja-build pkg-config glslang-tools
