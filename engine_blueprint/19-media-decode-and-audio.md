# 19. Media probing, decoding and audio

This doc covers how imported media is analysed and decoded. It covers probing (`MediaUriInfo` and the two probe engines), video decode for preview and export (the Fellini decoder on MediaCodec, rendering to a SurfaceTexture and then to an RGB texture), the seeking and keyframe strategy, timeline and preview thumbnails (`videothumbs/`), image, GIF and WebP input, and the whole audio side: decode, waveform, resampling, mixing, gain and fades, speed, output and A/V sync, the audio browser and recording. Device codec benchmarks are summarised here; their start-up side is in [03 §8](03-startup-and-di.md#8-device-capability-check).

Related docs: the speed/time-remap maths (Fellini time, `speedMap`, `timeMapping`) is in [06](06-keyframes-easing-animators.md) §6. How the Shape, Audio and nested elements consume media is in [14](14-element-types-deep-dive.md) (image decode `ImageCacheKt.loadImageFromUri` is documented in [14](14-element-types-deep-dive.md)). The player, Choreographer clock and `AudioTrack` basics are in [12 §7](12-timeline-and-playback.md#7-playback). The encoder and muxer side is in [20](20-export-pipeline.md). The native GIF encoder is in [18](18-native-other-libs.md).

## Scope & sources

| Area | Paths (relative to `jadx/sources/`) |
|---|---|
| Probe (legacy MediaExtractor) | `p449tu/AbstractC17290r.java` (1455 lines), `C17281aC` MediaInfo, `C17292u` VideoInfo, `C17275Ml` AudioInfo, `Dsr` ImageInfo, `DAz` SubtitleInfo, `C17273C` ProbeFailure, `CN3` magic numbers, `nKK` colour formats, `EnumC17286j`/`EnumC17287n` AVC level/profile, `p082Hr/AbstractC1351aC` MediaFormat accessors |
| Probe (Fellini) | `p128N1/*` (`Wre` FMMediaResourceInfo, failures), `p383lD/*` (video/audio, GIF, image info), `MoG/*` (FM asset model), `uPp/*` (stream info and errors) |
| MediaUriInfo | `com/alightcreative/app/motion/scene/MediaUriInfo.java`, `MediaUriInfoKt.java` |
| Media browser queries | `p449tu/AbstractC17283ci.java`, `C17280Z` MediaSummaryInfo, `afx` sort keys, `EnumC17274Ew` media types |
| Media import | `com/alightcreative/app/motion/activities/C7627VS.java` (add-media helpers) |
| Fellini video decode | `Ouh/C2522n.java` VideoDecoder, `VoG/C3384Ml.java` VideoTrackReader, `VoG/C3386n.java`, `kxT/*`, `p108Kp/Dsr.java` SurfaceTexture provider, `p484z/YzO.java` SurfaceTextureFactory, `Fw3/*` resource manager, `p235Z4/I28.java`, `p108Kp/I28.java` Scene→FMComposition |
| Legacy texture path | `scene/rendering/RenderEnvironmentImpl.java:360-460`, `SceneRenderingKt.java:179-280`, `p484z/psW.java`, `Sis.java`, `C18102tI.java`, `p177Si/fuX.java:1490-1530`, `ICC/AbstractC1393aC.java` |
| Thumbnails | `p249aO/*` (`C3858Pl` VideoThumbnailMaker, `AbstractC3870z` extractor and caches, `C3869w6` CachedVideoThumb), `p082Hr/Wre` extractor wrapper, `qcD/CN3` codec registry |
| GIF / image input | `mg/*` (GIF frame provider `mg/C16036w6.java`, plus `mg/C16034j.java`), `f6d/*` (GIF decoder: `f6d/I28.java` StandardGifDecoder port, `f6d/C14381Ml.java` GifHeaderParser port, `f6d/InterfaceC14382j.java` decoder interface), `p371kG/*`, `p464w9/*` (bitmap retrieval), `Fw3/Wre.java`, `Fw3/CN3.java` |
| Audio | `p029Di/*`, `Bn1/*`, `Mgn/*`, `com/libsamplerate_kotlin/*`, `com/bendingspoons/fellini/audioprocessing/resampler/libresample`, `p048F6/*`, `p010B7/*`, `widget/AudioThumbnailView`, `activities/audiobrowser/*`, `apktool/unknown/{high,mid,low}_qual_coeffs.txt` |
| Capability tests | `p017C6/*`, `p358j/*` |

Mod obfuscation: many integer and string literals in `p449tu/AbstractC17290r` are XOR-hidden through `s.C18709`–`C18715` statics. They are decoded here from the initial field values (`C18709=-611`, `C18710=317`, `C18711=-884`, `C18712=664`, `C18713=-465`, `C18714=843`, `C18715=-940`); see [99](99-roadblocks.md). String literals encrypted with `C187xx.m880xx(short[],…)` are not decoded; their meaning is inferred from use.

## 1. Architecture

```mermaid
flowchart TB
  subgraph Import
    PICK[MediaBrowser / AudioBrowser<br/>MediaStore queries p449tu.AbstractC17283ci] --> ADD[Add-media helpers C7627VS]
    ADD --> PROBE[MediaProbe p449tu.AbstractC17290r.g]
    PROBE -->|1st| FMP[Fellini resource info p128N1 / p383lD]
    PROBE -->|fallback| MEX[MediaExtractor + MediaMetadataRetriever probe]
    PROBE --> MUI[MediaUriInfo cache + Scene.mediaInfo]
  end
  subgraph Preview/Export engine
    SC[Scene] --> COMP[Scene→FMComposition p108Kp.I28]
    COMP --> VID[FMAnimatedItem video/GIF] & AUD[FMAudibleItem audio]
    VID --> RM["ResourceManager Fw3.C1041j<br/>≤256 MB, ≤3 decoders"]
    RM --> VDEC[VideoDecoder Ouh.C2522n<br/>ExoPlayer2 MediaCodecVideoRenderer]
    VDEC --> ST[SurfaceTexture p484z.YzO] --> OES[OES→RGB_888 texture p108Kp.Dsr]
    RM --> GIF[GIF frames mg.C16036w6 + f6d.I28] & IMG[Bitmap p464w9 + Fw3.Wre]
    OES --> OVR[overrideVideoTextures by trackId]
    OVR --> RENDER[renderWithGpu / textureForVideoTrack]
    AUD --> AP[audio pipeline: decode, resample, mix] --> AT[Bn1 AudioTrack]
  end
  THUMB[VideoThumbnailMaker p249aO] --> RENDER
  THUMB --> DISK[("files/videothumbs/sha1(uri)/prev_next")]
```

Two generations of media code coexist:
- **Legacy "mediacore" code** (`p249aO`, `p449tu` MediaExtractor probe, the `z.psW`/`Sis` texture cache, `ICC` PTS table). In this build it is used for thumbnails and probe fallback. Its texture cache is dead (§3.6).
- **Fellini** (Bending Spoons' media framework: `MoG` assets, `p128N1` resource info, `Ouh`/`VoG` decoding, `Fw3` resources, `p010B7` player, `Bn1` audio output). It drives preview and export frames.

## 2. Probing

### 2.1 Entry point and caching (**Confirmed**)

`MediaProbe.probe(resolver, uri, quick = true) (p449tu/AbstractC17290r.g / te)`:
1. Looks up the in-memory `Map<Uri, MediaInfo>` `f110385rl`. Only successes are cached; failures are not.
2. `iF(resolver, uri, quick)`:
   - If `uri.scheme` equals the internal generated-media scheme `kPg.fuX.f102625n.rl()` (solid/generated images), it parses `w` and `h` from the query string (`?k=v&…`) and returns an image MediaInfo with a fixed MIME, size 1024 bytes and the display name from `kPg.Wre` (`:661-689`). **Inferred:** this is the "am" generated-image scheme.
   - Otherwise it runs the **Fellini probe** `fD(uri)` first. If that returns a MediaInfo, it is used. If not, it runs the **legacy probe** `o(uri, resolver, quick)`, but returns the legacy result only if it found an image (`HI(info)`). Otherwise the Fellini failure is returned (`:646-660`).
3. URIs whose Fellini probe failed with `FMFileNotFoundFailure` are added to the set `f110384n` ("missing media"), which `r(uri)` queries (`:1428-1437`).

Every caller in the app passes the default `quick = true` (`MediaUriInfoKt.java:36`, `C7627VS.java:152,268,647`, `p113LM/iwV.java:384`, `ICC/CN3.java:85,175`, `MediaBrowser.java:937`). The full sync-frame scan (§2.3) is therefore never run in production (**Confirmed** by call sites).

Result type: `ProbeResult (p449tu/SPz)` is either `MediaInfo (C17281aC)` or `ProbeFailure (C17273C)(message, stringResId, throwable)`. The string resource is shown as a toast on import (`C7627VS.java:351-353`).

### 2.2 MediaInfo fields

| Field (`C17281aC`) | Type | Meaning | Source |
|---|---|---|---|
| `uri` | Uri | | |
| `mimeType` | String | container MIME | MediaMetadataRetriever `METADATA_KEY_MIMETYPE` (12), or Fellini `containerMime` |
| `durationUs` | long | duration in µs | quick mode: `METADATA_KEY_DURATION` (9) ms × 1000; full mode: last video PTS. Fellini: `C13584j` duration |
| `image` | ImageInfo? | `{supported, mime, width, height}` (`Dsr`) | BitmapFactory bounds / Exif (legacy); `p383lD/AbstractC15881w6` (MediaStore columns `width,height,orientation`, then ExifInterface `ImageWidth`/`ImageLength`) |
| `video` | VideoInfo? | see below | |
| `audio` | AudioInfo? | see below | |
| `width`, `height` | int | from video or image | |
| `orientation` | int | rotation in degrees: `METADATA_KEY_VIDEO_ROTATION` (24) or `rotation-degrees`; images from MediaStore or EXIF | |
| `title` | String? | `METADATA_KEY_TITLE` (7) | |
| `bitrate` | int | `METADATA_KEY_BITRATE` (20) | |
| `fileSize` | long | `AssetFileDescriptor.length` or `_size` | |
| `displayName` / `filename` | String? | `_display_name` | |
| `error` | Throwable? | | |
| `parseTimeNanos` | long | probe time | |
| `fullySupported` | bool | | |

Decoded XOR constants: `extractMetadata(C18714^851 = 24)`, `(C18710^297 = 20)`, `(C18715^-931 = 9)`, `(C18709^-623 = 12)`, `(C18714^844 = 7)`. The sample-flag test `C18710 ^ 319 = 2` is `MediaExtractor.SAMPLE_FLAG_ENCRYPTED` (it sets an "encrypted" flag) and flag 1 is `SAMPLE_FLAG_SYNC` (**Confirmed** arithmetic; `p449tu/AbstractC17290r.java:959-965, 1236-1237`).

Derived predicates (`AbstractC17290r.java:326-420`, **Confirmed**): `hasAudio = audio?.supported`, `hasVideo = video?.supported`, `hasImage = image?.supported`, `hasAny = any of them`, `isFullySupported = hasAny && every present track is supported`.

**VideoInfo (`C17292u`):** `supported` (a decoder was found), `decoderName` (`MediaCodecList.findDecoderForFormat`, falling back to `p082Hr/CN3.t`), `mimeType` (the codec, or Android 8+ `MediaExtractor.getMetrics()` container format if it starts with a given prefix), `maxInputSize`, `width`, `height`, `colorFormat` (enum `C17292u.j`, 50 OMX values, `p449tu/nKK.java`), `colorFormatRaw`, `durationUs`, `frameRate` **×100** (fphs-style), `syncFrames` (list of µs), `syncFrameCount`, `rotation` (`rotation-degrees`), `level` (`EnumC17286j` Level1…Level51 bit values), `profile` (`EnumC17287n` Baseline…High444), `min/max/avgSyncFrameInterval` µs, `containerFormat` label.

**AudioInfo (`C17275Ml`):** `supported`, `sampleRate`, `decoderName`, `mimeType`, `channelCount`, `maxInputSize`, `pcmEncoding` (`PCM_16_BIT` = 2, `PCM_8_BIT` = 3, `PCM_FLOAT` = 4, else `UNKNOWN`), `durationUs`, `containerFormat`.

Codec MIME strings are hidden, but their `String.hashCode` cases identify them (**Confirmed** by recomputing hashes): video `video/hevc` (−1662541442), `video/avc` (1331836730), `video/mp4` (1331848029); audio `audio/mp4a-latm` (−53558318), `audio/mpeg` (1504831518), `audio/mp4` (187090232), plus one more (187046506, unidentified). Track types are `audio` (93166550), `video` (112202875) and `text` (3556653). Each maps to a short container label.

### 2.3 Legacy probe algorithm (`AbstractC17290r.o`, **Confirmed**)

1. Open an `AssetFileDescriptor` through `ContentResolver (HI0/C1272Q).nr(uri,"r")`. Set it on a `MediaMetadataRetriever` and a `MediaExtractor`.
2. Read the metadata keys above. On Android 8+ read the container format from `MediaExtractor.getMetrics()`.
3. For each track (`AbstractC1351aC.HI(extractor)`), branch on the MIME prefix before `/`:
   - `audio`: if no supported audio yet, build AudioInfo. If supported, `selectTrack(i)`.
   - `video`: same for VideoInfo. Width and height come from `width`/`height`, colour format from `color-format`, profile from `profile`, level from `level`, rotation from `rotation-degrees`.
   - `text`: SubtitleInfo `{mime, language}`.
   - other: log the MIME into the set of unsupported tracks.
4. **Sample scan:** iterate `getSampleTrackIndex/getSampleTime/getSampleFlags/advance()`. For the video track it counts samples, records sync-frame PTS, min PTS, max PTS and min/max sample deltas. For the audio track it counts samples and tracks min/max PTS. In **quick** mode the loop stops once `(audioSamples ≥ 500 or videoSamples ≥ 100) and (syncFrames ≥ 5 or videoSamples ≥ 1000)` (`:1277`).
5. `avgFrameDur = maxPts / videoSamples`; `fps = videoSamples / ((maxPts + avgFrameDur − 1) / 1e6)`; `frameRate = rint(fps × 100)`. Duration is `METADATA_KEY_DURATION × 1000` in quick mode, or `maxPts` in full mode. Sync-frame interval stats (avg, max, min) are computed only in full mode; in quick mode they are −1 and the list is empty.

### 2.4 Fellini probe (`AbstractC17290r.fD`, `p128N1`, `p383lD`, **Confirmed**)

`FMMediaResourceInfo (p128N1/Wre)` = `{uri, containerMime, filename, fileSize, duration, videoAsset, audioAsset, imageAsset, gifAsset}`:
- The resolver gets `_display_name` and `_size`, and uses `MimeTypeMap` from the extension (`p128N1/AbstractC2355j`).
- Video and audio come from `p383lD/AbstractC15878Ml` over a Fellini `AssetSampleStream (uPp)`. It validates that rotation is in {0, 90, 180, 270}, dimensions are positive, and bitrate is null or positive (`uPp/CN3.java` messages). It yields `MoG.AbstractC2308eO.Video(sampleMime, containerMime, dimensions, profile, level, frameRate)` and `.Audio(sampleMime, containerMime, sampleRate, channelCount)`.
- GIF (`p383lD/AbstractC15880n`): `FMGifAsset(uri, duration, dimensions)`. A non-animated GIF fails with `NotAnAnimatedGIFFailure` and is treated as a still image.
- Image (`p383lD/AbstractC15881w6`): MediaStore `width,height,orientation`, then ExifInterface. Invalid orientation or dimensions are failures.
- Failures: `FMFileNotFoundFailure`, `FMSecurityFailure`, `FMIOFailure`, `FMGenericFailure`. Each maps to a `ProbeFailure` with its own string resource.

When mapping to MediaInfo, Fellini video frame rate becomes `round(fps)` (not ×100). The decoder name is empty, and `supported` is always true.

### 2.5 `MediaUriInfo` (stored per project)

`MediaUriInfo(uri, filename, title, mime, size, infoUpdated, sig, width, height, orientation, duration, fphs)` is serialized in the project's `<mediaInfo>` ([07](07-project-xml-format.md)). Durations are in ms here.
- `mediaUriInfoOf(resolver, uri, scene)` (`MediaUriInfoKt.java:24-47`): global cache, then `scene.mediaInfo[uri]`, then a probe (keeping mime, width, height, orientation, duration). It returns null on probe failure.
- `updateCache(info)` merges with the existing entry. `merge(old, new)` keeps `old` unchanged when `old.infoUpdated < new.infoUpdated`. This looks inverted; **Inferred** bug or "first write wins". Otherwise it takes each non-null or non-negative field from `new`.
- Import (`C7627VS.java:400-460`): video `fphs` comes from `VideoInfo.frameRate`. Layer size fits the scene (`AbstractC13580j.Uo(w, h, sceneW, sceneH)`), swapping w and h for rotation 90 or 270. Any rotation other than 0/90/180/270 throws `IllegalStateException`. Images: `BitmapFactory.Options` bounds plus EXIF orientation; MIME is `outMimeType`, defaulting to `image/*`.

### 2.6 Magic-number sniffing (`p449tu/CN3`, `fuX`, **Confirmed**)

Signature table (with `??` wildcards): JPEG (`FF D8 FF DB`, JFIF, Exif), PNG, GIF87a/89a, TIFF (II and MM), WEBP (RIFF…WEBP), ZIP (3 variants), PDF, WAV (RIFF…WAVE), BMP. If several types match, it throws "Multiple file type matches; check table".

## 3. Video decode (Fellini)

### 3.1 From scene to decode items (`p108Kp/I28`, **Confirmed**)

- Every element with `fillVideo` (or the nested-element path) becomes `FMAnimatedItem (MoG/C2310n)(id, FMVideoAsset, portionTimeRange [inTime, max(outTime, inTime+ε)], speed = element.timeMapping speed function)`.
- The item id is `"<ancestor ids joined by _>_<element id>-video"` (`m6959az`). `xMQ(map, scene)` maps those ids back to `engineState.trackId` over nested scenes. This is how decoded frames reach `textureForVideoTrack(trackId)`.
- A null asset logs to Crashlytics ("Null video asset for scene element with fillVideo") and the item is skipped.
- GIF fills become animated items over `FMGifAsset`. Static images are `p345gB.I28.C14515n` image resources.

### 3.2 Resource manager (`Fw3/C1041j`, `Fw3/Dsr`, `p235Z4/I28`, **Confirmed** values)

- `SystemResourceAmount(memory, videoDecoders)`. The default cache limit is **256,000,000 bytes and 3 video decoders** (`Fw3/C1041j.java:111`, `Sbr/AbstractC3021n.java:23`).
- Cost per resource: a video item costs 1 decoder plus its memory. A static image costs its bitmap bytes, or 3 × the estimated size if it is not loaded yet (`:1869-1890`).
- Failure policy `THROW` or `PLACEHOLDER_TEXTURE`. Errors are `DecoderCreationFailure`, `VideoDecodingFailure[Resource=…]`, `VideoRenderingFailure`, `GIFTextureRenderFailure`, `FigureGenerationFailure` and `ResourceReleaseException`.
- Modes `MEMORY_SAVING` / `HIGH_PERFORMANCE` (`p235Z4/I28.t`): memory-saving releases resources more eagerly (**Inferred**).
- Image max size is the GL max texture size (square), read from `GL_MAX_TEXTURE_SIZE` via `p087IB/AbstractC1389w6.java:107` (`p108Kp/Dsr.t()`).

### 3.3 Decoder (`VideoDecoder (Ouh/C2522n)`, **Confirmed**)

- Wraps **ExoPlayer 2's `MediaCodecVideoRenderer`** (inner class `Ml`) driven by hand: `xMQ(sampleStream, format, surface)` initialises, `t(time)` decodes to a time, `KN()` returns the last output time, and there is `release()`. It runs on a dedicated `HandlerThread("VideoDecoderThread")`.
- Input comes from a Fellini `SampleStream` (ExoPlayer extractor-based `AssetSampleStream`, `kxT/*`, "Stream doesn't seem to contain any sample").
- It tracks the PTS of every queued input in `queuedFrameTimestamps`. Guards:
  - More than **64** queued without output → "Decoder failed to produce any output after receiving more than 64 frames".
  - More than **32** frames dropped before the requested one → "Decoder dropped too many frames!".
  - No output for **2.0 s** of wall time → "The decoder didn't produce any output frame for …" (`f10344e`, `:1152-1156`).
  - At end of stream with missing frames → "Decoder failed to produce an output for some frames…".
- Output frames (`OutputFrameImpl[codec=…, index, info]`) can be rendered once. Rendering releases the codec buffer to the Surface. `onOutputFormatChanged` updates the current frame size, and flush increments a generation counter.
- Codecs are created through ExoPlayer's `MediaCodecSelector.DEFAULT` and `MediaCodecAdapter.Factory`, so decoder fallback lists come from ExoPlayer (**Inferred**).

### 3.4 Seeking strategy (`VideoTrackReader (VoG/C3384Ml.s7N)`, **Confirmed**)

Given a requested time `t`, `lastSeek` (PTS of the last keyframe seeked to) and `decoded` (last output time):

```
threshold = max(decoded, lastSeek + 0.5 s)
if t < lastSeek:                      // backwards
    sp = seekPoints(t).first           // keyframe at or before t
    return sp if sp.time <= t else null
if t <= threshold: return null         // keep decoding forward, no seek
sp = seekPoints(t).first
return sp if sp.time > threshold else null   // seek only if it skips ahead
```

Requests outside the track's `videoStreamTimeRange` throw "The requested time … is not in the valid time range". After a seek, frames before `t` are decoded and dropped (up to 32). This is GOP-aware: forward scrubbing within a GOP never re-seeks, and a seek happens only when the next keyframe at or before `t` lies beyond what decoding forward would reach. There is no all-intra proxy and no `/P/` proxy directory. A search for proxy paths in app code finds nothing (**Confirmed** negative).

### 3.5 Surface → texture (`p484z/YzO`, `p108Kp/Dsr`, **Confirmed**)

1. `SurfaceTextureFactory (z/YzO)` owns a worker thread with its own PBuffer EGL context ("stf"). It creates an OES texture, a `SurfaceTexture` and a `Surface`, then **detaches** the SurfaceTexture from that context and deletes the temporary texture (`m85636nY`).
2. Each decoder outputs to that Surface. On the render GL context, the frame is attached, `updateTexImage` is called, and it is drawn with the external-OES program (`z/C18084hQ`, a `samplerExternalOES` shader) into an **RGB_888 texture of the frame size**, labelled `surfaceTextureBuffer(<st>, <time>, <size>)`. The texture is reused while the size matches and reallocated otherwise.
3. Those textures are passed to `renderWithGpu(..., overrideVideoTextures: Map<trackId, Texture>)` (`SceneRenderingKt.java:273`) and returned by `RenderEnvironmentImpl.textureForVideoTrack` before any cache lookup.
4. A video element with no texture yet draws the thumbnail for time 0 ([14](14-element-types-deep-dive.md), Shape fill section).

Video rotation is applied by the layer transform from `MediaUriInfo.orientation`, not by the decoder (**Inferred** from §2.5 sizing and the absence of any rotation in the OES draw).

### 3.6 Legacy texture cache (dead in this build)

`RenderEnvironmentImpl.textureForVideoTrack` still contains the old path:
- It converts the scene frame to media ms (`SceneElementKt.sceneFrameToMediaTimeMillis`).
- It looks up a PTS with `getCachedVideoPtsLessOrEqual(uri, t − 500 µs)`, which **always returns null** (`SceneRenderingKt.java:179-186`). **Confirmed (smali)**: under `synchronized(ptsCache)` it does `ptsCache.get(uri)`, passes the value to the R8 stub `android/support/v4/media/j.n` (which returns if the value is null and throws `ClassCastException` otherwise, because the value's class was stripped), then returns `null` unconditionally (`apktool/smali_classes5/com/alightcreative/app/motion/scene/rendering/SceneRenderingKt.smali:1372-1416`). `ptsCache` is only created in `<clinit>` (`:260`) and never written anywhere in the app's smali, so the map is always empty. It then falls back to `ICC/AbstractC1393aC` (TreeMap floor of known PTS per URI, or −1) and converts to a frame number.
- Then it queries `videoTextureCache.n(uri, trackId, frame)`. In PLAY mode it also tries frame − 1, and in EXPORT mode frames −1 … −5.
- The cache is `MultiTextureCache (z/Sis)` of five `z/C18102tI` tiers built by `p177Si/fuX.rl` (**Confirmed**):

| Tier | Size | Format | Budget by device RAM (>4 GB / >3 / >2 / >1.5 / >1 / >0.5 / else) |
|---|---|---|---|
| 1 | 1920×1080 | RGB_888 | 37.3 / 33.2 / 24.9 / 20.7 / 16.6 / 12.4 / 10.4 MB |
| 2 | 640×360 | RGB_565 | 40 / 30 / 20 / 15 / 8 / 5 / 5 MiB |
| 3 | 320×180 | RGB_565 | 25 / 15 / 10 / 8 / 4 / 3 / 3 MiB |
| 4 | 160×90 | RGB_565 | 25 / 15 / 10 / 8 / 4 / 3 / 3 MiB |
| 5 | 80×45 | RGB_565 | 50 / 40 / 28 / 16 / 8 / 5 / 5 MiB |

The base lookup `z/psW.n` computes a key, calls `nr(key)`, logs it and **always returns null** (`p484z/psW.java`). **Confirmed (smali)**: `n(uri, trackId, frame)` calls `Uo(uri, trackId, frame)` for the key and `nr(key)` for the tier entry, builds the log lambda `z/K(key, entry, null, uri)`, logs it, and returns a register that is only ever set by `const/4 v5, 0x0` (`apktool/smali_classes2/z/psW.smali:132-158`). Neither subclass (`z/CN3`, `z/tI`) overrides `n`, and `MultiTextureCache z/Sis.n` only forwards to each tier's `n` (`apktool/smali_classes9/z/Sis.smali:58-76`). So the tiers never serve a frame, and only `overrideVideoTextures` produces video. A rebuild can drop this path.

## 4. Thumbnails (`p249aO`, `videothumbs/`)

### 4.1 VideoThumbnailMaker (`aO/C3858Pl`, **Confirmed**)

- Built per `ContentResolver` (a `WeakHashMap` in `SceneRenderingKt.videoThumbnailMakerCache`). Its directory is `HI0.afx.HI(context)` = `files/videothumbs` ([08](08-storage-packages-backup.md)). The output box is **160×160**: both callers (`SceneRenderingKt.java:285` and `widget/nSC.java:23`) pass the defaults mask 24 (decoded from `C18711^-876`).
- The request time is quantised to the middle of its second: `t' = t − t mod 1000 + 500` ms.
- **Lookup order:**
  1. The in-memory `LruCache` (32 MiB, sized by bitmap bytes) keyed by `(uri, t')`.
  2. An index of `WeakReference<CachedVideoThumb>` per URI in 1800 buckets of 4 s (`t'/4000 mod 1800`). A hit is valid if `prevIdrMs ≤ t' < nextIdrMs`.
  3. Disk: `videothumbs/<sha1hex(uri.toString())>/<prevIdrMs>_<nextIdrMs>`. The directory listing is cached per URI, and the file whose range covers `t'` is decoded with `BitmapFactory`.
  4. **Extract** (only when the global gate `aO/I28` allows it): open `p082Hr/Wre` (MediaExtractor wrapper) on the FD, pick the video track, compute `prevSync = extractor.te(t)` and `nextSync = extractor.E(t)`, and decode the frame.
- A new thumbnail is saved asynchronously as **WEBP quality 70** to `prev_next` on a single-thread executor (`aO/C3865n`).
- Weak-ref index cleanup runs every 200 inserts.
- The `CachedVideoThumb (aO/C3869w6)` is `(bitmap, uri, prevIdrMs, nextIdrMs)`: one thumbnail stands for a whole GOP, so the timeline shows keyframe images.
- Failure sentinel: a shared 1×1 bitmap is returned as `null` to callbacks.

### 4.2 Extraction (`aO/AbstractC3870z`, **Confirmed**)

1. Fit `(videoW, videoH)` into the box (`AbstractC13580j.Uo`). Make an EGL context "videoThumbs" with a PBuffer of that size, an OES texture "extractThumbnailSyncInternal", a SurfaceTexture and a Surface.
2. `MediaCodec.createByCodecName(decoderName)`, register it in the codec registry `qcD/CN3` with tag "thumbs", `configure(format, surface)`, `start()`.
3. Loop: feed one sample per iteration (`dequeueInputBuffer(0)`, reader → `queueInputBuffer`, EOS flag 4 at end), and release outputs with `render = true`. Wait for `onFrameAvailable` for up to **1.5 s** (100 ms waits). The first rendered frame wins.
4. Draw OES → PBuffer, `glReadPixels(RGBA)`, swizzle each pixel (`HI0/AbstractC1292qf.n`), and build an ARGB_8888 bitmap.
5. `CodecException`, `IllegalArgumentException` and `IllegalStateException` are logged ("Thumbnail extraction"), sent to Crashlytics, and yield null.

The reader is positioned at the keyframe at or before `t`, so the decoded frame is that keyframe (**Inferred** from `prevSync`/`nextSync` and the first-frame-wins loop).

`qcD/CN3` counts live video codecs ("registerVideoCodec[tag] : count=") to stay under device limits.

## 5. Image, GIF, WebP and Lottie input

| Input | Path | Notes |
|---|---|---|
| Still images (editor render) | `ImageCacheKt.loadImageFromUri` ([14](14-element-types-deep-dive.md)) | `inSampleSize` power of 2 up to 2048 or 4096 px |
| Still images (Fellini) | `p464w9/AbstractC17573n` + `Fw3/Wre` | `inSampleSize` = smallest power of 2 such that `size / n` fits `maxSize` (= `GL_MAX_TEXTURE_SIZE`). EXIF orientation is applied with a `Matrix` (`m84057O`). Decoded on the IO dispatcher. Output `ImageLoadingSizeInfo(outputSize, subsamplingSize)` |
| GIF | `GIFFrameProvider (mg/C16036w6)` + `GifDecoder (f6d/I28)` (interface `f6d/InterfaceC14382j`, header parser `GifHeaderParser (f6d/C14381Ml)`) | f6d is a port of Glide's `GifHeaderParser`/`StandardGifDecoder` (strings "GifHeaderParser" `f6d/C14381Ml.java:55`, "NETSCAPE2.0" `f6d/C14381Ml.java:85`, "No valid color table found for frame #" `f6d/I28.java:722`; provider ctor `(gifDecoder, gifBitmapProvider, decodingContext)` at `mg/C16036w6.java:251`). Frames are requested by time inside the GIF duration and drawn into pooled bitmaps (`gifBitmapProvider`), then uploaded as textures. A non-animated GIF is reported and treated as a still |
| WebP (static, animated) | Fresco `libstatic-webp` (media-browser thumbnails only) | No animated-WebP layer path was found in editor code; animated WebP imports as a still (**Inferred**) |
| Lottie | `com/airbnb/lottie` | UI animations only (`MainActivity`); not importable as media (**Inferred**: no element type references it) |
| Media-browser thumbnails | Fresco `SimpleDraweeView` with `ResizeOptions(200,200)` for images; video items use their own bitmap loader (`C7875n.java:170-195`) | |

## 6. Audio

### 6.1 Two audio engines

| Engine | Code | Used for | Resampler | Conf. |
|---|---|---|---|---|
| Legacy Alight audio graph | `AudioGraph (p029Di/CN3)`, `MediaCodecInputNode (p029Di/C0530vd)`, `AudioTrackOutputNode (p029Di/C0531w6)`, `Mgn/*` (Kotlin libsamplerate port) | **Only** `widget/AudioThumbnailView` (waveforms). `p029Di` has no other referrers | `Mgn`, user-selectable | C |
| Fellini audio pipeline | `p108Kp/I28` → `FMAudibleItem (MoG/I28)` → `NtE/*` sound instructions → `p335ey/*` decoder → `p322dC/*` gain, speed, channels, mix → `p184Tc/C3166n` + `YHx/*` (linear-only SRC) → `Bn1/*` AudioTrack | Preview playback and export ([20](20-export-pipeline.md)) | `YHx`, linear only | C |

```mermaid
flowchart LR
  EL[Audio element src / any element fillVideo] -->|speedMap all 1.0?| AI["FMAudibleItem<br/>portion in..out, speed 1.0,<br/>VolumeShaper = gain"]
  EL -.->|any speed ≠ 1| X[no audio item: silent]
  AI --> SI["SoundBlocksConverter NtE/CN3<br/>50 ms SectionSoundInstruction<br/>AmplificationRamp(g0,g1)"]
  SI --> DEC[AudioDecoder p335ey<br/>media3 MediaCodecAudioRenderer]
  DEC --> PROC[AudibleItemProcessor p322dC/C13610w6<br/>gain ramp → speed SRC]
  PROC --> CH[ChannelConverter → stereo]
  CH --> MIX[FragmentMixer saturating sum]
  MIX --> OUT[Bn1 AudioPlayer 2 s fragments, 10 s buffer<br/>AudioTrack PCM16 48 kHz stereo]
```

### 6.2 Which media produce sound (`p108Kp/I28.java:164-246`, **Confirmed**)

- Source: for `SceneElementType.Audio` it is `src` (`Uri.EMPTY` → none). For every other element it is `fillVideo`, so a Shape, Text or Drawing with a video fill plays its sound here. Compare the `hasAnyAudio` quirk in [14](14-element-types-deep-dive.md).
- **Speed gate:** if any `speedMap` keyframe differs from 1.0 by more than 1e-4, the builder returns null, so **the clip makes no sound**. This is the only place audible items are created, and item speed is always 1.0 (`:197-204, 236`). There is no time-stretch and no pitch preservation. Sped-up or ramped clips are silent in preview and export.
- `portionTimeRange = [clamp(inTime, 0, assetDur), clamp(outTime, start, assetDur)]` in Fellini ns. `loop` is **not** consulted. **Confirmed (smali)**: `apktool/smali_classes3/Kp/I28.smali` contains no `SceneElement.getLoop()` call in any method (audio builder `J2`, video builder `Uo`, composition builder `KN`), and `FMAudibleItem (MoG/I28)` has exactly five fields, `id`, `asset`, `portionTimeRange`, `speed` and `options`, with no loop flag (`apktool/smali_classes2/MoG/I28.smali:6-14`). The item is placed on the timeline as `MoG/fuX(item, [startTime, endTime])` (`Kp/I28.smali` `KN`). The only readers of `getLoop()` in the app are the legacy time-mapping helpers in `SceneElementKt` (`sceneTimeToMediaTime*`, `sceneFrameToMedia*`, used only by `RenderEnvironmentImpl`), XML serialization, and `yc/Fo.nr` (a helper that takes a `SceneThumbnailMaker`). So a looping audio clip plays its portion once in preview and export. What the Fellini mixer outputs for the rest of `[startTime, endTime]` is not visible here; silence is **Inferred**. A rebuild should implement looping explicitly.
- Item id: `"<ancestor ids>_<id>-audio-<uri>"`. A missing asset logs "Null audio asset for uri …" to Crashlytics.
- `audibleOptions = FMAudibleOptions(VolumeShaper (p108Kp/C1936C))`. `VolumeShaper.n(timeNs): Float`, `equals` and `hashCode` are **PairIP stubs**. Inferred body: `gain.valueAtTime(fractionalTime(element, t))`, the same evaluation the gain panel uses (`f0P/mnr.java:266,519`, shown ×100 %). Whether nested-scene parents' gain multiplies in is **Unknown**.

### 6.3 Volume, fades and keyframed gain (**Confirmed**)

- The only volume property is the keyable `gain` (`SceneElement.java:48`, XML `<gain>`, [07](07-project-xml-format.md)). There are no fade-in or fade-out fields; fades are gain keyframes.
- `NtE/CN3` (SoundBlocksConverter) splits each item's range into **50 ms** segments (`as/C7099j`). Each segment becomes a `SectionSoundInstruction(indexInPercent, AmplificationRamp(g(segStart), g(segEnd)), speedFactor)` (`NtE/fuX.java:38-55`, `xkG/C17777j`). The speed factor is validated in [0.05, 50].
- The gain is applied per frame as `s · ((1−f)·g0 + f·g1)` with `f = frame / frames`, saturated to int16 (`p040Ea/AbstractC0776j`, `p461v9/I28`). A constant segment uses a single multiply, and the identity is skipped. Keyframed volume is therefore piecewise linear at 50 ms resolution, whatever the keyframe easing.
- Other protocol types (`p156Q6/*`): `SoundInstruction`, `SoundCommand(instructions, timeRange, outputStreamProperties)`, `AudioDataRequest(item, range, rightPadding)`, `AudioDataHint(anticipatedRequests, unessentialItems)` for prefetch, and `InstructionFrameCount(left, frames, right padding)` (`NtE/I28`).

### 6.4 Decode

**Fellini (`p335ey`, `NtE/C2419w6`, Confirmed):**
- `AudioDecoder (p335ey/C13808w6)` drives media3 `MediaCodecAudioRenderer` to `audio/raw`. It rejects non-default playback parameters.
- The range decoder `p335ey/CN3` seeks the `AssetSampleStream` to `getSeekPoints(t).first` and decodes the requested range ("Requested range must be fully contained in …"). The seek tolerance constant is **Unknown**.
- Output bytes per sample 1/2/3/4 map to PCM 8/16/24/float-or-32 (`p335ey/AbstractC13807n.java:9-24`).
- `AudioDataRetriever` failure policy is THROW or SILENCE. Preview uses SILENCE (`p048F6/AbstractC0830Ml.java:6-9`).

**Legacy `MediaCodecInputNode (p029Di/C0530vd)` (waveforms, Confirmed):**
- Constructor `(extractor, graph, start, end, inPoint, outPoint, loop, tag)`. Preroll 0.15 s. Output and free queues are `ArrayBlockingQueue(3)`. It runs on thread "MediaCodecInputNode:<tag>".
- Media time map (`:775-778`): `media = in + (loop ? (min(t,end) − start) mod (out − in) : min(min(t,end) − start, out − in))`.
- Codec: the first audio track with a decoder. On `IOException` it tries every other decoder for the format (`p082Hr/CN3.nr`). It requests `pcm-encoding = 2` (PCM16) and reads in 8192-byte chunks.
- Output encoding: 2 → S16, 3 → S8, 4 → FLOAT. If the key is missing, it infers bytes per sample as `size / (channels · rate · Δpts)` from deferred buffers (up to 3 buffers, up to 8 if the result is not an integer, then up to 20 before failing).
- Pull: it outputs silence before ready (waits up to 500 ms), past the end or EOS, on error, or on underrun. Drift is allowed within ±2 graph buffers. If decoding runs less than 1 s ahead it discards buffers. Otherwise it seeks: `extractor.seekTo(max(t − 0.15 s, 0))`, `codec.flush()`, increments the generation, and drops buffers that end before the target.
- PCM → float (`Mgn/C2247s4`): S8 `/255`, S16 `/32767`, S24 `/8388607`. Channels are remapped with `i mod srcChannels`. Bug: the 24-bit path with channel remapping divides by 32767.

### 6.5 Resampling

| | Fellini `YHx` | Legacy `Mgn` |
|---|---|---|
| Origin | Bending Spoons Kotlin port of libsamplerate (`com/bendingspoons/fellini/audioprocessing/resampler/libresample/SRCErr*`, 8 error classes) | Kotlin port of libsamplerate (`com/libsamplerate_kotlin/SRC_ERR_*`, 22 error classes) |
| Converters | **Linear only** (`YHx/CN3` `linear_vari_process`) | Sinc best/medium/fastest (`Mgn/AbstractC2245qz`, mono/stereo/quad/hex/multi), linear (`AbstractC2231C`), ZOH (`AbstractC2238Xo`); enum `EnumC2244o` BEST 0, MEDIUM 1, FASTEST 2, ZOH 3, LINEAR 4 |
| Selection | fixed | User setting `audioResamplerType` (`Mgn/EnumC2242j`: Neighbor, Linear, SincLow, SincMid, SincHigh). Default **SincLow** (`persist/C7987j.java:621`), labels in `res/values/arrays.xml` `audioResamplerTypeLabels`. Mapping `Mgn/UGc`: Neighbor → nearest-sample index, Linear → LINEAR, SincLow → SINC_FASTEST, SincMid → SINC_MEDIUM, SincHigh → SINC_BEST (the last two are **Inferred**; the switch is truncated) |
| Coefficients | — | `Mgn/I28` lazily loads classpath `low_qual_coeffs.txt` / `mid_qual_coeffs.txt` / `high_qual_coeffs.txt` (`apktool/unknown/`; line 1 = increment, then floats). Increment and count: 128 / 2,464; 491 / 22,438; 2,381 / 340,239. These match upstream libsamplerate fastest, medium and best tables (**Confirmed** by counts) |
| Speed | `SpeedResamplerProcessor (p184Tc/C3166n)`: resamples to `round(outRate / speed)`, speed in [0.05, 50]. That gives tape-style pitch shift, but speed is always 1.0 in practice (§6.2) | — |

When the rates are equal, `YHx/C3649C` bypasses SRC and only converts and maps channels (`:101-107`).

### 6.6 Channel conversion and mixing (**Confirmed**)

- `ChannelConverter (p322dC/C13608j)` → stereo: mono is duplicated to L and R, stereo passes through, more than 2 channels are averaged to mono and then duplicated.
- `FragmentMixer (p322dC/C13609n)`: all fragments must share rate, channels and byte size. The mix is `acc = sat16(acc + xᵢ)`, **saturating after each track in order**. Clipping is therefore order-dependent, with no headroom, no normalisation and no limiter.
- The pipeline (`NtE/C2417j.java:456-464`) wires the processor factory (`p432r5/AbstractC16658w6.java:12`), mixer, channel converter and a creation scope.
- `AudibleItemProcessor (p322dC/C13610w6)`: the first fragment fixes channels, input rate and output rate. A later mismatch throws ("must be reset before…"). For each fragment it copies the data, applies the gain ramp, sets the speed and queues it to SRC.

### 6.7 Output and A/V sync (additions to [12 §7.3](12-timeline-and-playback.md#73-composition-and-frame-clock))

- Preview stream properties are fixed at **stereo, 48,000 Hz** (`Sbr/AbstractC3021n.java:32`).
- `AudioPlayer (Bn1/C0237w6)`: fragment duration **2 s**, total buffer **10 s** (5 fragments; it checks "total buffer duration must be ≥ fragment duration"). A third duration is 100 ms (start/refill latency, **Inferred**). The poll delay is 5 ms and the request clamp is 10,800 s (3 h) (`:214, 1298-1334, 1395`). Data is written as `ShortBuffer` PCM16.
- `AudioTrack (Bn1/I28.java:100-145)`: PCM16, mono or stereo only, buffer `5 × getMinBufferSize`, `FELLINI_AUDIO_TRACK` tag.
- Audio is the master clock. Video samples the audio position once per vsync and drops frames rather than stalling audio ([12](12-timeline-and-playback.md)).

### 6.8 Waveforms (`widget/AudioThumbnailView`, `widget/psW`, **Confirmed**)

- A single-thread executor and a process-global, unbounded, memory-only cache `Map<Uri, byte[][]>`. There is no disk cache.
- It uses the legacy `AudioGraph()` (48 kHz, stereo, buffer = rate/240 = 200 frames) and a `MediaCodecInputNode` over `[0, outTime]` of the source with the element's `loop`.
- Chunks are **5,000 ms** (XOR-decoded `C18712^4368`, `C18714^4291`). The cache array length is `outTime/5000 + 1` and grows on demand. A chunk is skipped if it is already cached.
- Per chunk: seek the output node, pull 5 × 1 s (`ByteBuffer(48000·2·2)`). Take the max of the 2 channels, then the max over windows of 50 samples, then `byte = short / 256` (`p063GP/*`). That gives **960 peak bytes per second** (4,800 per chunk). It keeps the signed maximum, so the positive peak only, not the absolute value.
- Drawing: bars `max(0.5 px, peak · (h/256) / 2)` drawn symmetrically around the centre, in white. Missing chunks in view are queued. The left edge has a `LinearGradient` fade 15 × height wide (`:604-605`). It redraws when pixels-per-second changes or the playhead moves more than `max(250 ms, screenWidth·1000/pps/4)`.
- The waveform shows raw media amplitude and ignores `gain`.

### 6.9 Audio browser and import

- `AudioBrowserActivity` (`activities/audiobrowser/`, 957 lines, readable) hosts `AudioListFragment (C7662j)`, which has **38 PairIP stubs** including the `MediaPlayer` preview (`audioPreviewPlayer`, `seekHandler`, `updateSeekBar`, "MediaPlayerCreateFailed"). `AudioPlayCircleProgressBar` is the circular preview progress. `C7664w6` is the adapter.
- Modes `persist/C7987j.j`: SONGS (default), ALBUMS, ARTISTS, GENRES, FOLDERS. Bucket modes `D5a/Dsr`: ALBUMS, ARTISTS, GENRES, FOLDERS, NONE.
- Queries (`p449tu/AbstractC17283ci.java`): `MediaStore.Audio.Media.EXTERNAL_CONTENT_URI` with `_id, mime_type, title, _display_name, duration, album, album_id, artist, composer, bucket_id, bucket_display_name, date_added, date_modified, is_music/alarm/notification/podcast/ringtone…`. Genres: `Audio.Genres`, then **one query per genre** on `Genres.Members.getContentUri("external", id)`, joined by `_display_name` (`:829-860`). Album art comes from `Audio.Albums` (`:914`). Images and videos use `Images.Media` and `Video.Media` with the same `MediaSummaryInfo (C17280Z)` shape.
- Sort keys `p449tu/afx`: DATE_TAKEN, DATE_ADDED, MEDIA_TITLE, MEDIA_ARTISTS, MEDIA_ALBUMS, MEDIA_GENRES, with `MediaQueryParams(sortOrder, descending)` (`p449tu/g9s`).
- Bundled music and sound effects: see [10](10-other-assets.md).

### 6.10 Recording

There is no voiceover or recording. App packages have no `AudioRecord` or `MediaRecorder`, and the manifest has no `RECORD_AUDIO` (**Confirmed** absence).

### 6.11 Export audio (pointer)

Export uses the same Fellini mix and encodes AAC (`audio/mp4a-latm`, `p119Lv/AbstractC2089n.java:638-640`) through the `p424qO/AbstractC16533n` MediaFormat builder (mime, bitrate, sample-rate, channel-count). Rates and bitrates are in [20](20-export-pipeline.md).

## 7. Device codec capability tests (brief)

Details are in [03 §8](03-startup-and-di.md#8-device-capability-check). In summary: `CapabilityChecker (p358j/C15137Ml)` uses the `assets/data/device_capabilities.csv` lookup, then a benchmark `p358j/C15140aC` running `CodecTest (p017C6/l3D)`. The benchmark encodes a synthetic clip and decodes N parallel streams at 720p, 1080p, 1440p and 2160p, capped by the `MediaCodecList` max heights for AVC and HEVC. If neither works it guesses. The result `DeviceCapabilities (p358j/C15145qz)` holds `maxLayers720/1080/1440/2160` and `maxRes`. It limits how many video layers the editor allows per resolution, and `maxResWithVideo()` picks the export or preview resolution. `p017C6/C0275mz` is the per-decoder test worker (log tags "CodecTest:decoder(", "EOS INPUT", "Decoder Action Timeout", "Timeout process remaining decoder output" in `p017C6/l3D`). It uses the same MediaCodec → SurfaceTexture pattern as thumbnails.

## Rebuild notes

- **Probe once, store forever.** Persist `MediaUriInfo` (duration ms, w, h, orientation, fphs, size, mime) in the project and probe only when it is missing. Use `MediaExtractor` + `MediaMetadataRetriever` (or Media3 `MetadataRetriever`) with the quick-scan limits (stop after about 100 video samples and 5 sync frames). Derive fps as `samples / (maxPts + avgDur)`, stored ×100.
- **Decoding:** one `MediaCodec` per visible video layer, capped by a resource budget (3 decoders and 256 MB by default; read device capabilities for the real cap). Output to a `SurfaceTexture` created on a shared context. Copy OES → RGBA texture per frame so effects can sample a plain 2D texture.
- **Seeking:** keep the `s7N` rule (decode forward when the target is within max(last output, lastSeek + 0.5 s) or before the next keyframe, otherwise seek to the previous keyframe), and guard with the 64-queued, 32-dropped and 2-second watchdogs.
- **Thumbnails:** one thumbnail per GOP keyed by `[prevSync, nextSync)`, WebP q70 on disk under `videothumbs/<sha1(uri)>/`, with a 32 MiB memory LRU. Fix the quirks: drop the dead tiered texture cache and the stubbed PTS cache.
- **Images:** power-of-2 subsampling to the max texture size, then EXIF rotation.
- **GIF:** a Glide-style decoder with a frame index by time. Consider `ImageDecoder`/`AnimatedImageDrawable` on API 28+ for GIF and animated WebP.
- **Audio:** decode to PCM16 or float, convert to the 48 kHz stereo bus, apply gain per sample from the gain keyframes (finer than the 50 ms ramp), and mix in float with a soft limiter instead of order-dependent int16 saturation. Support speed-changed audio (at least resampling, ideally a time-stretch such as Sonic or WSOLA for pitch preservation) instead of muting it. Honour `loop` for audio items. Keep audio as the master clock.
- **Waveforms:** keep 5 s chunks at about 960 peaks per second, store the absolute peak, and persist the cache to disk next to `videothumbs/`.
- **Resampler:** one high-quality SRC (libsamplerate or soxr via JNI, or the Kotlin port with the upstream coefficient tables) is enough. The user-selectable resampler only affects waveforms today.
- Modern approach: Media3 Transformer/ExoPlayer for decode, with a custom `VideoFrameProcessor`, can replace both stacks; keep frame-exact seeking for export.

## Open questions

1. What exact string literals (container labels, URI scheme for generated media) are behind the mod-encrypted constants in `p449tu/AbstractC17290r`? They need runtime capture.
2. The unidentified audio MIME hash 187046506.
3. Whether `MediaUriInfoKt.merge`'s `infoUpdated` comparison is intended.
4. How `MEMORY_SAVING` vs `HIGH_PERFORMANCE` is chosen (device class or preference).
5. Whether animated WebP is supported as a layer by any path not found statically.
6. The body of `VolumeShaper (p108Kp/C1936C)` (PairIP): whether parent nested-scene gain and opacity scale the audio.
7. Whether a looping Audio element repeats in the Fellini path. Partly resolved (smali): the builder and `FMAudibleItem` carry no loop information, so it cannot repeat (§6.2). Still open: what the mixer outputs after the portion ends (silence is expected; check on a device).
8. The Fellini audio seek tolerance and prefetch (`AudioDataHint`) constants.
