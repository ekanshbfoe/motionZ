#!/data/data/com.termux/files/usr/bin/bash
# Run on the phone, inside Termux. Publishes one local wireless-debugging port through a
# Cloudflare quick tunnel (no account needed) and prints the hostname to give the server.
#   phone-tunnel.sh <port>
# Use the "Pair device with pairing code" port once for pairing, then the main
# "IP address & Port" port for connecting. Keep Termux open while it runs; Ctrl+C stops it.
set -euo pipefail
port="${1:?usage: phone-tunnel.sh <port shown in Wireless debugging>}"
log="$(mktemp)"
cloudflared tunnel --no-autoupdate --url "tcp://127.0.0.1:${port}" >"$log" 2>&1 &
pid=$!
trap 'kill $pid 2>/dev/null; rm -f "$log"' EXIT
for _ in $(seq 1 60); do
  host=$(grep -oE '[a-z0-9-]+\.trycloudflare\.com' "$log" | head -1 || true)
  [ -n "$host" ] && break
  sleep 1
done
if [ -z "${host:-}" ]; then
  echo "Tunnel did not start:"; cat "$log"; exit 1
fi
echo
echo "Tunnel hostname (send this to the server):"
echo "    $host"
echo
echo "Leave this running. Press Ctrl+C to close the tunnel."
wait $pid
