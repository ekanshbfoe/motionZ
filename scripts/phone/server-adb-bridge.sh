#!/usr/bin/env bash
# Run on the build server. Connects the server's adb to the phone through the phone's quick tunnel.
#   server-adb-bridge.sh pair <tunnel-hostname> <6-digit-code>   (once per phone)
#   server-adb-bridge.sh connect <tunnel-hostname>
#   server-adb-bridge.sh disconnect
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
source "$here/../build-env.sh"
cloudflared="${CLOUDFLARED:-$(command -v cloudflared || echo "$HOME/.local/bin/cloudflared")}"
state="${XDG_RUNTIME_DIR:-/tmp}/motionz-adb-bridge"
mkdir -p "$state"
PAIR_PORT=15556
CONNECT_PORT=15555

forward() { # forward <hostname> <local-port>: starts `cloudflared access tcp` and waits for the listener
  local host="$1" port="$2"
  host="${host#https://}"; host="${host%%/*}"
  stop_forward "$port"
  "$cloudflared" access tcp --hostname "$host" --url "127.0.0.1:$port" >"$state/$port.log" 2>&1 &
  echo $! >"$state/$port.pid"
  for _ in $(seq 1 20); do
    grep -q 'Start Websocket listener' "$state/$port.log" && return 0
    sleep 0.5
  done
  echo "cloudflared access did not start:"; cat "$state/$port.log"; return 1
}

stop_forward() {
  local pidfile="$state/$1.pid"
  [ -f "$pidfile" ] && kill "$(cat "$pidfile")" 2>/dev/null || true
  rm -f "$pidfile"
}

case "${1:-}" in
  pair)
    forward "${2:?hostname}" "$PAIR_PORT"
    adb pair "127.0.0.1:$PAIR_PORT" "${3:?pairing code}"
    stop_forward "$PAIR_PORT"
    ;;
  connect)
    forward "${2:?hostname}" "$CONNECT_PORT"
    adb connect "127.0.0.1:$CONNECT_PORT"
    adb -s "127.0.0.1:$CONNECT_PORT" wait-for-device
    adb -s "127.0.0.1:$CONNECT_PORT" shell getprop ro.product.model
    echo "Connected. Device serial: 127.0.0.1:$CONNECT_PORT"
    ;;
  disconnect)
    adb disconnect "127.0.0.1:$CONNECT_PORT" || true
    stop_forward "$CONNECT_PORT"
    ;;
  *)
    sed -n '2,6p' "$0"; exit 2 ;;
esac
