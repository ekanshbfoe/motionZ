#!/usr/bin/env bash
# Installs the reverse-engineering toolchain on Debian/Ubuntu and registers REA with Claude Code.
set -euo pipefail

REA_HOME="${REA_HOME:-$HOME/.local/share/rea}"
JADX_MCP_SHA256=6e5eacf500b64292bfb73c49797c1958f6ee44646e43e868039ae7feb573ff75
APKTOOL_VERSION=3.0.3
GHIDRA_TAG=Ghidra_12.1.4_build
REA_VERSION=6.7.0

sudo apt-get update -qq
sudo DEBIAN_FRONTEND=noninteractive apt-get install -y -qq openjdk-21-jdk-headless adb unzip procps

mkdir -p "$REA_HOME/android" "$REA_HOME/bin"
cd "$REA_HOME/android"
curl -fsSL -o jadx-headless-mcp-0.7.1-all.jar \
  https://github.com/1013503897/jadx-headless-mcp/releases/download/v0.7.1/jadx-headless-mcp-0.7.1-all.jar
echo "$JADX_MCP_SHA256  jadx-headless-mcp-0.7.1-all.jar" | sha256sum -c -
curl -fsSL -o "apktool_$APKTOOL_VERSION.jar" \
  "https://github.com/iBotPeaches/Apktool/releases/download/v$APKTOOL_VERSION/apktool_$APKTOOL_VERSION.jar"
printf '#!/bin/sh\nexec java -jar %s "$@"\n' "$PWD/apktool_$APKTOOL_VERSION.jar" > "$REA_HOME/bin/apktool"
chmod +x "$REA_HOME/bin/apktool"

cd "$REA_HOME"
if [ ! -d jadx ]; then
  tag=$(gh release view -R skylot/jadx --json tagName -q .tagName)
  gh release download "$tag" -R skylot/jadx -p "jadx-${tag#v}.zip"
  unzip -q "jadx-${tag#v}.zip" -d jadx && rm "jadx-${tag#v}.zip"
fi
ln -sf "$REA_HOME/jadx/bin/jadx" "$REA_HOME/bin/jadx"

if [ ! -d ghidra_12.1.4_PUBLIC ]; then
  gh release download "$GHIDRA_TAG" -R NationalSecurityAgency/ghidra -p 'ghidra_12.1.4_PUBLIC_*.zip'
  unzip -q ghidra_12.1.4_PUBLIC_*.zip && rm ghidra_12.1.4_PUBLIC_*.zip
fi

sudo npm install -g "rea-agents@$REA_VERSION"

# shellcheck source=env.sh
source "$(dirname "$(readlink -f "$0")")/env.sh"
rea setup --client claude_code --yes
claude mcp remove rea -s user >/dev/null 2>&1 || true
claude mcp add -s user rea \
  -e GHIDRA_INSTALL_DIR="$GHIDRA_INSTALL_DIR" -e JAVA_HOME="$JAVA_HOME" \
  -e REA_ANALYSIS_PROVIDER=ghidra -e REA_JADX_MCP_JAR="$REA_JADX_MCP_JAR" \
  -e REA_APKTOOL_COMMAND="$REA_APKTOOL_COMMAND" -e REA_ADB_PATH="$REA_ADB_PATH" \
  -- "$(command -v rea)" mcp
rea doctor
