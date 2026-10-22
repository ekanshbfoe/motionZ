# Glossary: obfuscated names and their roles

Paths are relative to `analysis/ultra-motion-6.6.6/jadx/sources/`. The audit docs refine this table as they go. **Confidence:** C = Confirmed, I = Inferred.

## Obfuscated packages with app logic

| Obfuscated path | Role | Conf. | Notes |
|---|---|---|---|
| `SJ0/` | ViewBinding classes | C | Generated from `res/layout` |
| `p103KC/` | Fragments on the main screen (project list) | I | 115 files |
| `f0P/` | Editor property panels and fragments | I | 187 files, about 40K lines |
| `p484z/` | GL shaders, textures and effect renderer | I | 68 files |
| `WzY/` | Layer and path drawing | I | 13 files |
| `p482yc/` | Timeline and layer list UI (RecyclerView adapters) | I | 64 files |
| `p226Y/` | Effect browser | I | 57 files |
| `Dj7/` | Compose UI components and design system | I | About 34.6K lines |
| `D3C/` | Compose home screen | I | `AbstractC0399Pl` |
| `KA9/`, `p491zT/` | Compose project and template lists | I | |
| `p036E/` | Compose UI for the template-import preview | I | |
| `Vil/` | Compose UI for the preset preview | I | |
| `p120M/` | Home feed, tutorials, project open, Crisper manager | I | `C2184qf` = crisperManager |
| `UO6/` | Export settings UI | I | |
| `p160Qk/` | Export flow and analytics; local `meta.json` | I | `AbstractC2763j` |
| `gIX/` | Cloud and shared project-package backend (Firebase callables) | I | `AbstractC14533QJ` |
| `HI0/` | File and directory utilities (projects, userfonts, videothumbs) | I | `afx` |
| `QmE/` | Analytics event definitions | I | `InterfaceC2793j`, 6.4K lines |
| `p113LM/` | `.amproj` package writer (`iwV`) and reader (`qYU`) | I | |
| `p177Si/` | ScenePlayer (playback controller) | I | |
| `p010B7/` | Fellini player core (Bending Spoons media framework) | I | |
| `Bn1/` | Fellini audio track output (AudioTrack plus Choreographer) | I | |
| `LdY/` | UndoManager (`AbstractC2065Ml`, `C2066j`) | I | |
| `IvA/` | Application and DI wiring (`AbstractApplicationC1491Xo`) | I | |
| `p449tu/` | Media probe (MediaStore, MediaExtractor, `MediaUriInfo`) | I | |
| `p249aO/` | Video frame decode to SurfaceTexture, thumbnails | I | |
| `p029Di/` | Audio decode and waveform | I | |
| `p119Lv/` | Export orchestration (felliniExport, watermark, render thread) | I | |
| `aUP/` | Export encoder and muxer (MediaCodec, MediaMuxer) | I | |
| `bEC/` | Export provider wiring | I | |
| `p017C6/`, `p358j/` | Device codec capability tests; `device_capabilities.csv` | I | |
| `p087IB/`, `z/` | Shader source loader (`AbstractC1389w6`, `C18091n`) | I | |
| `Mgn/` | Loads the libsamplerate coefficient tables | I | |
| `p337f2/`, `p054Fb/` | Room DAO for `unlock_feature`, migration 1→2 | C | |
| `kgE/` | IAP manager (`fuX`) passed to the effect parser for gating | I | |
| `td9/` | Effect initialization call site (`fuX:59`) | I | |
| `Igx/`, `nLb/` | Retrofit interfaces (BS setup and events) | C | |
| `p369k/` | Mod: Application subclass with a signature killer (`ApplicationC15285`) | C | |
| `p438s/` (package `s.*`) | Mod: string encryption, asset hook `C18708`, injected components | C | Class names use unprintable characters |
| `GJW/` | kotlinx.coroutines | I | Third-party |
| `p489zL/` | Bending Spoons `picox_events` Room database | I | Third-party |

## Readable `com.alightcreative` anchors

| Path | Role |
|---|---|
| `com/alightcreative/app/motion/scene/Scene.java` | Document root |
| `com/alightcreative/app/motion/scene/SceneElement.java` | Layer or element |
| `com/alightcreative/app/motion/scene/serializer/SceneSerializerKt.java` | Project XML reader and writer |
| `com/alightcreative/app/motion/scene/visualeffect/VisualEffectParserKt.java` | Effect XML parser |
| `com/alightcreative/app/motion/scene/rendering/SceneRenderingKt.java` | `renderWithGpu` |
| `com/alightcreative/app/motion/scene/SceneHolderImpl.java` | Editor state holder |
| `com/alightcreative/app/motion/activities/EditActivity.java` | Main editor (mostly PairIP stubs) |
| `com/alightcreative/nanovg/NanoVGWrapper.java` | JNI to `libalight-nanovg.so` |
| `com/alightcreative/giflib/GIFLibWrapper.java` | JNI to `libalight-giflib.so` |
