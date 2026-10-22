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
- [ ] [04-onboarding-home-projects.md](04-onboarding-home-projects.md)

### Wave 2: data model and formats
- [x] [05-scene-model.md](05-scene-model.md)
- [x] [06-keyframes-easing-animators.md](06-keyframes-easing-animators.md)
- [ ] [07-project-xml-format.md](07-project-xml-format.md)
- [ ] [08-storage-packages-backup.md](08-storage-packages-backup.md)
- [ ] [09-effects-xml-format.md](09-effects-xml-format.md)
- [ ] [10-other-assets.md](10-other-assets.md)

### Wave 3: editor
- [ ] [11-editor-architecture.md](11-editor-architecture.md)
- [ ] [12-timeline-and-playback.md](12-timeline-and-playback.md)
- [ ] [13-property-panels-and-tools.md](13-property-panels-and-tools.md)
- [ ] [14-element-types-deep-dive.md](14-element-types-deep-dive.md)
- [ ] [15-scripting-v8.md](15-scripting-v8.md)

### Wave 4: rendering and native libraries
- [ ] [16-rendering-pipeline.md](16-rendering-pipeline.md)
- [ ] [17-native-nanovg.md](17-native-nanovg.md)
- [ ] [18-native-other-libs.md](18-native-other-libs.md)
- [ ] [19-media-decode-and-audio.md](19-media-decode-and-audio.md)

### Wave 5: export and share
- [ ] [20-export-pipeline.md](20-export-pipeline.md)
- [ ] [21-share-and-links.md](21-share-and-links.md)

### Wave 6: supporting systems
- [ ] [22-account-iap-monetization.md](22-account-iap-monetization.md)
- [ ] [23-backend-network-analytics.md](23-backend-network-analytics.md)
- [ ] [24-protection-and-mod.md](24-protection-and-mod.md)

### Wave 7: synthesis
- [ ] [25-end-to-end-flows.md](25-end-to-end-flows.md)
- [ ] [26-rebuild-blueprint.md](26-rebuild-blueprint.md)
