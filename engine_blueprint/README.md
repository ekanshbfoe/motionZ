# Engine Blueprint: Ultra Motion 6.6.6

An architectural audit of **Ultra Motion 6.6.6**, a modded build of Alight Motion (`com.alightcreative.motion`), reconstructed from the decompiled APK. It documents how the app works end to end, from launch through the project and effect XML formats, editing and rendering, to export. The goal is to support a from-scratch rebuild. This is documentation only: no code from the original app is reused.

## Sources and conventions

- **Code citations:** paths are relative to `analysis/ultra-motion-6.6.6/`. Java code is under `jadx/sources/`. Resources, assets and native libraries are under `apktool/`.
- **Confidence labels:**
  - **Confirmed:** read directly in decompiled code or assets.
  - **Inferred:** deduced from signatures, strings, call sites or naming.
  - **Unknown:** not recoverable statically. These are logged in [99-roadblocks.md](99-roadblocks.md).
- **Obfuscated names:** cited as `RoleName (obf/Path)`. The mapping is in [00-glossary.md](00-glossary.md).
- **PairIP stubs:** some methods are `native` stubs whose bodies run inside the PairIP VM (`libpairipcore.so`). For these, the docs reconstruct behavior from signatures, fields, readable callers and callees, and strings.
- **Copyright:** the docs describe behavior. They contain no large verbatim code or copied assets.

## Checklist

### Wave 0: scaffolding
- [x] [README.md](README.md): this index
- [x] [00-glossary.md](00-glossary.md): obfuscated name to role mapping
- [x] [99-roadblocks.md](99-roadblocks.md): unrecoverable or opaque areas
- [x] [01-overview.md](01-overview.md): stack, module map, layering

### Wave 1: app lifecycle (launch to home screen)
- [x] [02-manifest-and-components.md](02-manifest-and-components.md)
- [x] [03-startup-and-di.md](03-startup-and-di.md)
- [x] [04-onboarding-home-projects.md](04-onboarding-home-projects.md)

### Wave 2: data model and formats
- [x] [05-scene-model.md](05-scene-model.md)
- [x] [06-keyframes-easing-animators.md](06-keyframes-easing-animators.md)
- [x] [07-project-xml-format.md](07-project-xml-format.md)
- [x] [08-storage-packages-backup.md](08-storage-packages-backup.md)
- [x] [09-effects-xml-format.md](09-effects-xml-format.md)
- [x] [10-other-assets.md](10-other-assets.md)

### Wave 3: editor
- [x] [11-editor-architecture.md](11-editor-architecture.md)
- [x] [12-timeline-and-playback.md](12-timeline-and-playback.md)
- [x] [13-property-panels-and-tools.md](13-property-panels-and-tools.md)
- [x] [14-element-types-deep-dive.md](14-element-types-deep-dive.md)
- [x] [15-scripting-v8.md](15-scripting-v8.md)

### Wave 4: rendering and native libraries
- [x] [16-rendering-pipeline.md](16-rendering-pipeline.md)
- [x] [17-native-nanovg.md](17-native-nanovg.md)
- [x] [18-native-other-libs.md](18-native-other-libs.md)
- [x] [19-media-decode-and-audio.md](19-media-decode-and-audio.md)

### Wave 5: export and share
- [x] [20-export-pipeline.md](20-export-pipeline.md)
- [x] [21-share-and-links.md](21-share-and-links.md)

### Wave 6: supporting systems
- [x] [22-account-iap-monetization.md](22-account-iap-monetization.md)
- [x] [23-backend-network-analytics.md](23-backend-network-analytics.md)
- [x] [24-protection-and-mod.md](24-protection-and-mod.md)

### Wave 7: synthesis
- [x] [25-end-to-end-flows.md](25-end-to-end-flows.md)
- [x] [26-rebuild-blueprint.md](26-rebuild-blueprint.md)

## Verification status (2026-10-23)

- **Docs:** 29 Markdown files (README, 00 glossary, 01–26, 99 roadblocks), 17,608 lines in total.
- **Citation check:** all 1,471 inter-doc links resolve to an existing file; all 66 `#anchor` links match a GitHub-style heading slug; every `§x` in a link label (1,094 labelled links) resolves to a heading in the target doc. 2,752 cited source paths (`jadx/sources/…`, `apktool/…`, smali and shorthand such as `scene/X.java`, `p484z/Foo.java`), 2,101 of them with `:line` numbers, were checked against `analysis/ultra-motion-6.6.6/`. Fixed: 3 line ranges past end of file (docs 12, 14, 19) and 1 link label naming a non-heading (doc 26). Not checkable by design: Kotlin source names from `SourceDebugExtension` (`*.kt`, with original-source line numbers), backend URLs, on-device paths and schematic patterns.
- **Roadblocks:** 83 rows in the consolidated [99-roadblocks.md](99-roadblocks.md#master-table): 16 Resolved-smali, 7 Resolved-other, 25 Partial, 28 Unrecoverable-static, 7 Needs-runtime-check (cause × status matrix in [99](99-roadblocks.md#summary-by-cause--status)).
