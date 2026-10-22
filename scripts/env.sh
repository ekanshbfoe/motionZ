# Source this file to put the reverse-engineering toolchain on PATH.
REA_HOME="${REA_HOME:-$HOME/.local/share/rea}"
export PATH="$REA_HOME/bin:$PATH"
export JAVA_HOME="${JAVA_HOME:-/usr/lib/jvm/java-21-openjdk-amd64}"
export REA_JADX_MCP_JAR="$REA_HOME/android/jadx-headless-mcp-0.7.1-all.jar"
export REA_APKTOOL_COMMAND="$REA_HOME/bin/apktool"
export REA_ADB_PATH="$(command -v adb)"
export GHIDRA_INSTALL_DIR="$REA_HOME/ghidra_12.1.4_PUBLIC"
export REA_ANALYSIS_PROVIDER=ghidra
