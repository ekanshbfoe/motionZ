# motionZ

Reverse engineering an Android app with [REA](https://github.com/morluto/rea) and rebuilding it from the findings.

## Layout

| Path        | Contents                                                                  |
| ----------- | ------------------------------------------------------------------------- |
| `apk/`      | `targets/` (apps we study) and `builds/` (our APKs), git-ignored          |
| `analysis/` | Notes and findings per target; bulky decompiler output is git-ignored     |
| `app/`      | The rebuilt application                                                   |
| `scripts/`  | Toolchain setup and decompile helpers                                     |

## Toolchain

- REA 6.7.0 (`rea` CLI and MCP server)
- JDK 21, JADX (CLI and jadx-headless-mcp 0.7.1), apktool 3.0.3, adb
- Ghidra 12.1.4 for native `.so` libraries

Install everything and register REA with Claude Code:

```sh
scripts/setup-toolchain.sh
```

## Workflow

1. Drop the APK into `apk/targets/<app>-<version>.apk`.
2. Decompile it: `scripts/decompile.sh apk/targets/<app>-<version>.apk`, which writes to `analysis/<app>-<version>/`.
   Add a row to `analysis/README.md`.
3. Investigate features with REA and write the findings under `analysis/<app>/`.
4. Rebuild the app in `app/`.
