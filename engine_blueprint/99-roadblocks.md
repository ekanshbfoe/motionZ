# Roadblocks

These are areas a static audit could not fully recover. Each entry gives what is missing, why, what is known anyway, and how a rebuild can work around it.

| # | Area | Cause | What is known | Workaround for rebuild | Doc |
|---|---|---|---|---|---|
| R1 | Method bodies in `EditActivity` (619), `persist/C7987j` (326), `MainActivity` (326), `SceneKt` (99), `TimelineLayoutManager` (93), `SceneExporterKt` (16) and the preview/import Compose screens | PairIP turns these methods into VM bytecode inside `libpairipcore.so`. JADX shows only `native` stubs. | Signatures, fields, readable callers and callees, and strings | Rebuild the behavior from surrounding readable code and the data model | [24](24-protection-and-mod.md) |
| R2 | 510 of 811 effect XMLs are encrypted (magic `DC C5 A1 01`) | The mod decrypts them at runtime through a native method (`s.C18708.m88047`) | File names and thumbnails | Use the 301 plaintext effects as the schema reference. These encrypted files are mod content, not part of stock Alight Motion. | [09](09-effects-xml-format.md) |
| R3 | All native libraries are stripped | No local symbols | Dynamic JNI exports for nanovg, giflib and javet | Disassemble with Ghidra where it matters; upstream NanoVG and giflib are open source | [17](17-native-nanovg.md), [18](18-native-other-libs.md) |

Wave docs append further entries below.
