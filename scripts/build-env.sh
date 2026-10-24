# Source this file to put the motionZ build toolchain on PATH.
export SDK_ROOT="${SDK_ROOT:-/data/sdk}"
export ANDROID_HOME="$SDK_ROOT/android"
export ANDROID_SDK_ROOT="$ANDROID_HOME"
export ANDROID_NDK_VERSION="28.2.13676358"
export ANDROID_NDK_HOME="$ANDROID_HOME/ndk/$ANDROID_NDK_VERSION"
export JAVA_HOME="${JAVA_HOME:-/usr/lib/jvm/java-21-openjdk-amd64}"
export PATH="$SDK_ROOT/flutter/bin:$ANDROID_HOME/cmdline-tools/latest/bin:$ANDROID_HOME/platform-tools:$HOME/.cargo/bin:$HOME/.local/google-cloud-sdk/bin:$PATH"
# The build box has 4 vCPU / 8 GB: keep native and Gradle builds from starving each other.
export CARGO_BUILD_JOBS="${CARGO_BUILD_JOBS:-3}"
export GRADLE_OPTS="${GRADLE_OPTS:--Xmx2g -Dorg.gradle.daemon=true}"
# The 20 GB build disk fills up with incremental caches (several GB across host and Android
# targets); full rebuilds of the engine crates take seconds, so skip them.
export CARGO_INCREMENTAL="${CARGO_INCREMENTAL:-0}"
# bindgen (QuickJS bindings for Android targets) needs a libclang: the NDK's.
export LIBCLANG_PATH="${LIBCLANG_PATH:-$ANDROID_NDK_HOME/toolchains/llvm/prebuilt/linux-x86_64/lib}"
