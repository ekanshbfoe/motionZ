#!/data/data/com.termux/files/usr/bin/bash
# Run once on the phone, inside Termux: installs the Cloudflare tunnel client.
set -euo pipefail
pkg update -y
pkg install -y cloudflared
cloudflared --version
echo "Done. Next: enable Wireless debugging, then run phone-tunnel.sh (see README.md)."
