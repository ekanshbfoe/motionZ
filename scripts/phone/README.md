# Testing motionZ on your phone (Cloudflare quick tunnel + wireless ADB)

This connects the build server's `adb` to your phone over the internet, so builds can be installed and logs collected without a PC. It needs **no Cloudflare account** and costs nothing: it uses Cloudflare *quick tunnels*. Raw TCP through a quick tunnel was verified end to end on 2026-10-23 with a local echo server.

```
phone: adbd (wireless debugging) ← Termux cloudflared tunnel ← Cloudflare ← server cloudflared access tcp ← server adb
```

## Requirements
- Android 11 or newer (for Wireless debugging), on Wi-Fi.
- [Termux](https://f-droid.org/packages/com.termux/) from F-Droid (the Play Store build is outdated).
- Developer options turned on: Settings → About phone → tap **Build number** 7 times.

## One-time setup on the phone
1. Open Termux and get the scripts:
   ```
   pkg install -y git
   git clone https://github.com/ekanshbfoe/motionZ.git   # private repo: sign in when asked, or copy the two scripts by hand
   cd motionZ/scripts/phone && bash termux-setup.sh
   ```
2. Settings → Developer options → **Wireless debugging** → turn it on.

## Pair (once per phone)
Pairing needs two apps on screen. Use split-screen, or a floating window for Settings.
1. In Wireless debugging, tap **Pair device with pairing code**. Note the **port** in the "IP address & Port" line of that dialog, and the **6-digit code**. Keep the dialog open.
2. In Termux: `bash phone-tunnel.sh <pairing port>`. It prints a hostname like `abc-def.trycloudflare.com`.
3. Send the hostname and the code to the server (tell Claude). The server runs:
   `scripts/phone/server-adb-bridge.sh pair <hostname> <code>`
4. When the phone shows the server as paired, press Ctrl+C in Termux.

## Connect (each session)
1. On the Wireless debugging main screen, note the port in **IP address & Port**. It changes each time Wireless debugging is turned on.
2. In Termux: `bash phone-tunnel.sh <that port>` and send the printed hostname to the server.
3. The server runs:
   ```
   scripts/phone/server-adb-bridge.sh connect <hostname>
   scripts/phone/deploy.sh                 # install the latest build, launch it, collect logcat
   ```
4. When finished: the server runs `server-adb-bridge.sh disconnect`, and you press Ctrl+C in Termux.

## Notes
- Debug APKs are large (about 170 MB). Installing over a tunnel takes a few minutes, so per-ABI release builds are used when possible.
- Android may stop Termux in the background. Keep it in the foreground, or run `termux-wake-lock`.
- A quick-tunnel hostname is random and dies with the tunnel. Anyone with the hostname could reach the port, but adb still needs the pairing key. Close the tunnel when you are done.
- **Fallbacks:** if Cloudflare quick tunnels stop allowing TCP, use a named tunnel via Cloudflare Zero Trust with the WARP client (free), or Tailscale (free), and point `adb connect` at the phone's private address.
