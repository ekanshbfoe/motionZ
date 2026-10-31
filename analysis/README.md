# Reverse-engineered apps

Each target app has its own folder, `analysis/<app>-<version>/`, named after its APK in `apk/targets/`.

| Folder | App | Package | What we take from it | Status |
| --- | --- | --- | --- | --- |
| `ultra-motion-6.6.6/` | Ultra Motion 6.6.6 | | Editor, timeline, shapes, export | Done (P1–P15) |

## Inside a target folder

| Path | Contents | In git |
| --- | --- | --- |
| `apk.sha256` | Hash of the exact APK analysed | yes |
| `package.json`, `flutter.json`, `native-libs.txt` | REA package facts | yes |
| `features.md` | Every feature found, with evidence (class, method, address or resource) | yes |
| `<topic>.md` | Deep dives, such as `effects.md` or `editor-ux-audit.md` | yes |
| `jadx/`, `apktool/`, `ghidra/` | Decompiler output; regenerate with `scripts/decompile.sh` | no |

## APK folders

- `apk/targets/`: other people's apps we study. Never committed.
- `apk/builds/`: our own motionZ builds sent for testing. Never committed.
