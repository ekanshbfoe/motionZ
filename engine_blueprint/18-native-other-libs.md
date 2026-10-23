# 18. Native libraries other than NanoVG

This doc lists every `.so` shipped in the APK for both ABIs. For each library it gives the size, SONAME, `NEEDED` list, JNI binding style, the Java classes that own it, and what it does. It then covers the GIF encoder `libalight-giflib.so` in depth. NanoVG has its own doc ([17](17-native-nanovg.md)). The PairIP VM is only placed here; its details are in [24](24-protection-and-mod.md). Javet's use is covered by [15](15-scripting-v8.md), GIF export orchestration by [20](20-export-pipeline.md), and app start-up loading by [03](03-startup-and-di.md).

## Scope & sources

| Area | Evidence |
|---|---|
| Binaries | `apktool/lib/arm64-v8a/*.so`, `apktool/lib/armeabi-v7a/*.so` (16 libraries per ABI) |
| Static inspection | `readelf -d` (SONAME and NEEDED), `nm -D` (exports and imports), `strings` |
| Disassembly | Ghidra 12.1.4 headless on arm64 `apktool/lib/arm64-v8a/libalight-giflib.so` (re-run for this revision: decompilation plus a call-site listing), decompiling `GIFLibWrapper_newInstance`, `_writeGLFrame`, `_freeInstance`, `GIFEncoder::writeGLFrame`, `GIFEncoder::writeFrame`, both `GIFEncoder::~GIFEncoder` variants, the three `*Quantizer::quantizeBuffer` methods, `NearestColorMapper::mapColors` and `FixedPaletteBuilder::FixedPaletteBuilder`. Addresses `@0x…` are Ghidra image addresses with base 0x100000, the same convention as [17](17-native-nanovg.md) (`nm -D` value = address − 0x100000, e.g. `Java_…_newInstance` is `0xb18f0` in `nm -D`) |
| GIF Java side | `jadx/sources/com/alightcreative/giflib/GIFLibWrapper.java`, `jadx/sources/p223XK/C3553j.java`, `jadx/sources/p223XK/EnumC3554n.java`, `jadx/sources/p160Qk/g9s.java`, `jadx/sources/p160Qk/AbstractC2752Ew.java` |
| Loaders | `jadx/sources/lfy/AbstractC15901j.java`, `jadx/sources/td9/psW.java:34-35`, `MainActivity.java:817-818`, Fresco `com/facebook/imagepipeline/nativecode/*`, `com/caoccao/javet/interop/loader/JavetLibLoader.java` |
| Manifest | `apktool/AndroidManifest.xml`: `extractNativeLibs="false"`, so the libraries are loaded directly from the APK |

Note: all libraries are stripped of local symbols (roadblock R3). Only dynamic exports are named.

## 1. Inventory (both ABIs)

Sizes are in bytes. "JNI style" is **static** when the library exports `Java_*` symbols (resolved by name), and **dynamic** when it exports `JNI_OnLoad` and binds methods with `RegisterNatives`. All facts in this table are **Confirmed** from `readelf`/`nm`/`strings` unless marked otherwise.

| Library | arm64-v8a | armeabi-v7a | SONAME | NEEDED | JNI style | Java owner(s) | Role |
|---|---:|---:|---|---|---|---|---|
| `libpairipcore.so` | 63,917,824 | 60,300,948 | `libpairipcore.so` | liblog, libc, libm, libdl | dynamic (`JNI_OnLoad`) | `com/pairip/application/Application.java:10` (`System.loadLibrary("pairipcore")`), `com/pairip/VMRunner` | PairIP integrity VM that runs the bodies of stubbed `native` app methods ([24](24-protection-and-mod.md)) |
| `libjavet-v8-android.v.4.1.4.so` | 35,294,592 | 25,023,868 | **`libjavet-v8-android.v.3.0.3.so`** | liblog, libm, libdl, libc | both: 166 `Java_*` exports plus `JNI_OnLoad` | `com/caoccao/javet/interop/loader/JavetLibLoader.java:37-40` (`LIB_VERSION="4.1.4"`) | V8 12.1.285.26 engine and Javet JNI bridge for scripts ([15](15-scripting-v8.md)) |
| `libalight-giflib.so` | 2,640,464 | 2,012,604 | `libalight-giflib.so` | liblog, **libGLESv2**, libm, libdl, libc | static: 3 `Java_com_alightcreative_giflib_GIFLibWrapper_*` | `giflib/GIFLibWrapper.java`, `XK/C3553j` | Animated GIF encoder: glReadPixels, quantise, giflib 4.x write (§2) |
| `libalight-nanovg.so` | 314,024 | 196,168 | `libalight-nanovg.so` | liblog, libGLESv2, libm, libdl, libc | static: 48 `Java_*` | `nanovg/NanoVGWrapper.java`, `WzY/C3476QJ` | Vector path renderer ([17](17-native-nanovg.md)) |
| `libgifimage.so` | 318,992 | 184,380 | `libgifimage.so` | libjnigraphics, liblog, libdl, libandroid, libc, libm | dynamic | `com/facebook/animated/gif/GifImage.java:108`, `GifFrame` | Fresco animated GIF decoder (bundles its own giflib `DGif*`, `DGifExtensionToGCB` = giflib 5.x) |
| `libstatic-webp.so` | 501,856 | 367,592 | `libstatic-webp.so` | libjnigraphics, liblog, libz, libdl, libc, libm | dynamic | `imagepipeline/nativecode/I28.java:14`; registers `animated/webp/WebPImage`, `WebPFrame`, `webpsupport/WebpBitmapFactoryImpl` | Fresco libwebp: static and animated WebP decode |
| `libimagepipeline.so` | 8,760 | 5,876 | `libimagepipeline.so` | liblog, libjnigraphics, libc, libm, libdl | dynamic | `nativecode/AbstractC9857j.java:17`, `memory/NativeMemoryChunk.java:27`; registers `NativeMemoryChunk`, `Bitmaps`, `DalvikPurgeableDecoder` | Fresco native memory chunks and bitmap pin/copy |
| `libnative-imagetranscoder.so` | 585,376 | 341,072 | `libnative-imagetranscoder.so` | liblog, libc, libm, libdl | dynamic | `nativecode/AbstractC9856Ml.java:15`, `NativeJpegTranscoder` | Fresco JPEG resize/rotate transcoder (libjpeg-turbo 2.1.5.1, build 20240418) |
| `libnative-filters.so` | 23,712 | 12,588 | `libnative-filters.so` | liblog, libjnigraphics, libc, libm, libdl | dynamic | `nativecode/AbstractC9858n.java:10`; `NativeBlurFilter.nativeIterativeBoxBlur`, `NativeRoundingFilter.native{AddRoundedCornersFilter,ToCircle*}` | Fresco bitmap post-processors (box blur, rounded corners, circle crop) |
| `libcrashlytics.so` | 232,384 | 133,284 | `libcrashlytics.so` | liblog, libc, libm, libdl | dynamic | `firebase/crashlytics/ndk/JniNativeApi.java:36`, `nativeInit(String[],Object)` | Crashlytics NDK client: installs signal handlers, launches the Crashpad handler |
| `libcrashlytics-handler.so` | 222,400 | 126,584 | `libcrashlytics-handler.so` | liblog, libz, libc, libm, libdl | dynamic (`JNI_OnLoad`, `JNI_Init`) | `ndk/CrashpadMain.java:13` (`System.load(dir+"libcrashlytics-handler.so")`) | Crashpad handler run in a separate process |
| `libcrashlytics-common.so` | 865,608 | 535,476 | `libcrashlytics-common.so` | liblog, libz, libdl, libc, libm | none (exports `CrashpadHandlerMain`, `install_signal_handler_java/_linker`) | used by handler and trampoline | Shared Crashpad code |
| `libcrashlytics-trampoline.so` | 4,752 | 3,316 | none | liblog, libc, libm, libdl | not JNI. It is a PIE executable (`INTERP /system/bin/linker64`) | Crashlytics NDK | Launches `CrashpadHandlerMain` from the APK (`extractNativeLibs=false` friendly) |
| `libapplovin-native-crash-reporter.so` | 860,200 | 500,664 | `libapplovin-native-crash-reporter.so` | libandroid, liblog, libm, libdl, libc | static: `Java_com_applovin_impl_sdk_NativeCrashReporter_{enable,disable,updateAdInfo}` | `com/applovin/impl/sdk/NativeCrashReporter.java:176-189` | AppLovin MAX native crash capture tagged with the current ad info |
| `libandroidx.graphics.path.so` | 10,096 | 7,252 | `libandroidx.graphics.path.so` | libm, libdl, libc | dynamic | `androidx/graphics/path/PathIteratorImpl.java:75`; natives in `PathIteratorPreApi34Impl` (7) and `ConicConverter.internalConicToQuadratics` | AndroidX `Path` iteration before API 34 (Compose graphics) |
| `libdatastore_shared_counter.so` | 7,112 | 4,416 | `libdatastore_shared_counter.so` | libm, libdl, libc | static: 4 `Java_androidx_datastore_core_NativeSharedCounter_*` | `androidx/p501datastore/core/SharedCounter.java:76` | Multi-process DataStore: mmap-backed atomic version counter (`nativeCreateSharedCounter(fd)`, `GetCounterValue`, `IncrementAndGetCounterValue`, `TruncateFile`) |

Both ABIs ship the same 16 libraries with identical SONAME, NEEDED lists and export counts. Only the sizes differ.

### 1.1 Loading paths

```mermaid
flowchart LR
  A[com.pairip.application.Application &lt;clinit&gt;] -->|loadLibrary| P[libpairipcore]
  B[td9/psW SplitInstallInitializer] -->|lfy/AbstractC15901j| N[libalight-nanovg] & G[libalight-giflib]
  M[MainActivity:817-818] -->|lfy/AbstractC15901j| G & N
  X[XK/C3553j &lt;clinit&gt;] -->|lfy/AbstractC15901j| G
  F[Hwc/AbstractC1362w6 Fresco.initialize<br/>NativeCodeInitializer / SoLoader y5Y] --> FR[imagepipeline, static-webp, gifimage,<br/>native-filters, native-imagetranscoder]
  J[JavetLibLoader] --> JV[libjavet-v8-android.v.4.1.4]
  C[JniNativeApi / CrashpadMain] --> CR[libcrashlytics*, trampoline]
  AL[AppLovin NativeCrashReporter] --> ALN[libapplovin-native-crash-reporter]
  AX[PathIteratorImpl / SharedCounter] --> AXL[androidx.graphics.path, datastore_shared_counter]
```

- **App loader** `NativeLibLoader (lfy/AbstractC15901j.m77634n)`: tries `System.loadLibrary(name)`. On `UnsatisfiedLinkError` it falls back to `System.load(nativeLibraryDir + "/" + mapLibraryName(name))` if that file exists, and otherwise rethrows. The class is named after Play Core's `SplitInstallHelper` (log tag "SplitInstallHelper"), and the loading is serialised on a lock. (`lfy/AbstractC15901j.java`, **Confirmed**.)
- The giflib wrapper `GifEncoderHandle (XK/C3553j)` also loads `alight-giflib` in its static initializer, so the library is loaded even if the initializer has not run yet (`p223XK/C3553j.java:33-35`, **Confirmed**).
- Fresco libraries are loaded on demand through its SoLoader shim `y5Y/AbstractC17806j.m84829nr(name)` from each native-code class's static initializer (**Confirmed**).

### 1.2 Notes per library

- **libjavet:** the file name says 4.1.4 and `JavetLibLoader.LIB_VERSION` is `"4.1.4"`, but the ELF SONAME is still `libjavet-v8-android.v.3.0.3.so`. The SONAME is not used for loading (Javet calls `System.load` on the path), so this is harmless. It is probably left over from the upstream build scripts (**Inferred**). The embedded V8 version string is `12.1.285.26` (**Confirmed**, `strings`).
- **libgifimage vs libalight-giflib:** both embed giflib, but different major versions. Fresco's has `DGifExtensionToGCB` and `GifAddExtensionBlock` (giflib ≥ 5.0). Alight's uses the 4.x API (§2.6). They are separate shared objects, so their symbols do not clash.
- **libnative-filters:** not referenced by app code. Only Fresco's own post-processors use it (`grep` finds no app callers of `NativeBlurFilter`/`NativeRoundingFilter`). It is present because the Fresco `native-filters` artifact is a dependency (**Inferred**).
- **Fresco use in the app:** `SimpleDraweeView` appears in 29 layouts. The media browser requests thumbnails with `ResizeOptions(200, 200)` (`activities/mediabrowser/C7875n.java:178-180`, `MediaBrowser.java:1517`). Compose screens use Coil (`coil/`, callers in `FjR/`, `p274c0/`, `p328eQ/`). Editor media decode does **not** go through Fresco or Coil ([19](19-media-decode-and-audio.md)).
- **Crashlytics NDK:** `JniNativeApi.nativeInit(paths, assetManager)` starts Crashpad. The handler runs either as `CrashpadMain` (a Java `main` that `System.load`s `libcrashlytics-handler.so`) or through the trampoline executable (**Confirmed** for the strings and paths; process spawning is standard Crashlytics NDK behavior, **Inferred**).
- **libpairipcore:** `JNI_OnLoad` only. It interprets the encrypted bytecode behind the PairIP stubs (R1). Out of scope here; see [24](24-protection-and-mod.md).

## 2. `libalight-giflib.so`: GIF encoder

### 2.1 What is inside

The library is not just giflib. It statically links three pieces (**Confirmed** from exports and strings):

| Component | Evidence | Use |
|---|---|---|
| giflib **4.x** (encoder and decoder) | `EGifOpenFileName`, `EGifSetGifVersion`, `EGifPutScreenDesc/ImageDesc/Line/Extension*`, `EGifSpew`, `DGif*`, `GifLastError`, `_GifError`, `GifErrorString`, `MakeMapObject`; strings `GIF87a`, `GIF89a`, `NETSCAPE2.0` | Writing the file |
| **Leptonica** (full library, about 3,000 exported `pix*`/`boxa*`/`numa*` functions) | `getLeptonicaVersion`, format string `leptonica-%d.%d.%d`, base64 TIFF bitmap fonts, `pixMedianCutQuant`, `pixOctreeColorQuant` | Colour quantisation |
| Alight C++ glue | `GIFEncoder::{writeGLFrame,writeFrame}`, `IQuantizer` with `GeneralQuantizer`, `OctreeQuantizer`, `MedianCutQuantizer`, `IPaletteBuilder`/`FixedPaletteBuilder`, `IColorMapper`/`NearestColorMapper`, `Profiler` | JNI handle, readback, palette and frame writing |

Toolchain: `Android (8490178, based on r450784d) clang version 14.0.6` (NDK r25c class). The exact Leptonica version is a runtime-formatted string and is **Unknown**. Most of the Leptonica code (barcodes, morphology, I/O) is dead weight; only the quantisers are reached.

### 2.2 Java surface

`GIFLibWrapper` (`com/alightcreative/giflib/GIFLibWrapper.java`, Kotlin `object`, **Confirmed**):

| Native method | Parameters | Notes |
|---|---|---|
| `long newInstance(String path, int width, int height, int loop, int quantizer, boolean dither)` | output file path, frame size, NETSCAPE loop count, quantizer id (1, 2 or 3), dither flag | Returns a `GIFEncoder*` |
| `void writeGLFrame(long handle, int delayTime)` | delay in **centiseconds** (GIF units) | Reads the current GL framebuffer |
| `void freeInstance(long handle)` | | Virtual deleting destructor |

`GifEncoderHandle (XK/C3553j)` wraps the handle (`p223XK/C3553j.java:36-68`, **Confirmed**):
- Constructor → `newInstance(path, w, h, loop, quantizer.id, dither)`.
- `rl(delay)` → `writeGLFrame` and throws `IllegalStateException("Check failed.")` if released. `n()` → `freeInstance` and zeroes the handle.
- `finalize()` frees a leaked handle and logs `"WARNING: Leaked GIFLib reference; missing call to GIFLib.release()"` under the tag **"NanoVG"** (copy-paste from the NanoVG wrapper).

`GifQuantizer (XK/EnumC3554n)`: `FixedPalette(1)`, `Octree(2)`, `MedianCut(3)` (**Confirmed**).

### 2.3 Export caller and timing

`GifExportContext (Qk/g9s)` implements the external-export interface `SPz` (`n()` = begin, `Z(gl, timeNs)` = beginFrame, `T(gl)` = endFrame, `release()`). It is chosen by `AbstractC2752Ew.n` for `ExportFormat.GIF` (`p160Qk/AbstractC2752Ew.java:69-79`). PNG/JPEG/WebP ZIP use `Qk/DAz` and plain image sequences use `Qk/C2758Z`. Orchestration is in [20](20-export-pipeline.md). All **Confirmed** (`p160Qk/g9s.java`):

1. `n()`: `new GifEncoderHandle(file.absolutePath, params.width, params.height, loop = 0, MedianCut, dither = false)`. The app therefore always uses **median cut without dithering and with infinite looping**. FixedPalette and Octree are never selected.
2. On construction it creates a `PBufferRenderTarget(width, height)` (`z/C18059OU`).
3. `Z(gl, t)` (beginFrame, `t` in Fellini nanoseconds): binds the PBuffer target (`gl.Uo(target)`). On the first call it sets `t0 = t`. Then `delay = (t − t0) / 10,000,000` (whole centiseconds) and `t0 += delay × 10,000,000`, carrying the remainder forward so rounding error does not drift.
4. The scene is rendered into the PBuffer by the export loop.
5. `T(gl)` (endFrame): `writeGLFrame(handle, delay)`.
6. `release()`: `freeInstance`.

**Delay quirk (Inferred from the arithmetic):** frame *k* is written with the time since frame *k−1*, so the first frame gets delay 0. In GIF the delay is how long that frame stays on screen *before* the next one, so durations are shifted by one frame, and frame 0's delay of 0 is shown by most browsers as about 100 ms. A rebuild should write the delay of frame *k* as `t(k+1) − t(k)`, and use the export frame duration for the last frame.

### 2.4 Native flow (Ghidra, arm64)

Function addresses (Ghidra image base 0x100000; all exported symbols, **Confirmed** by `nm -DC`):

| Symbol | Address | Role |
|---|---|---|
| `Java_com_alightcreative_giflib_GIFLibWrapper_newInstance` | @0x1b18f0 | Builds quantizer + `GIFEncoder`, opens file |
| `Java_com_alightcreative_giflib_GIFLibWrapper_freeInstance` | @0x1b1db8 | Calls vtable slot +8 (deleting destructor) |
| `Java_com_alightcreative_giflib_GIFLibWrapper_writeGLFrame` | @0x1b1dd0 | Null-checks the handle, tail-calls `GIFEncoder::writeGLFrame` (@0x1b1ddc) |
| `GIFEncoder::writeGLFrame(int)` | @0x1b1de4 | Readback, byte rotate, calls `writeFrame` (@0x1b2080) |
| `GIFEncoder::writeFrame(int)` | @0x1b3150 | Quantize, screen desc, NETSCAPE, GCE, image desc, rows |
| `GIFEncoder::~GIFEncoder()` (complete / deleting) | @0x1b30ac / @0x1b3100 | `EGifCloseFile` then delete the quantizer |
| `FixedPaletteBuilder::FixedPaletteBuilder()` | @0x1b1bf4 | Builds the fixed 256-entry map (`MakeMapObject` @0x1b1c1c) |
| `FixedPaletteBuilder::updatePalette` | @0x1b217c | 4-byte body (`ret`): no-op |
| `NearestColorMapper::mapColors` | @0x1b21cc | Nearest-entry mapping for FixedPalette mode |
| `GeneralQuantizer::quantizeBuffer` | @0x1b2418 | FixedPalette path: virtual `updatePalette` then `mapColors`, each in a `Profiler` scope |
| `OctreeQuantizer::quantizeBuffer` | @0x1b28d0 | `pixOctreeColorQuant` call @0x1b28fc |
| `MedianCutQuantizer::quantizeBuffer` | @0x1b2b6c | Exact path, then `pixMedianCutQuant` call @0x1b2ee8 |
| giflib: `EGifSetGifVersion` / `EGifOpenFileName` / `EGifPutScreenDesc` / `EGifPutImageDesc` / `EGifPutLine` / `EGifPutExtension` / `EGifPutExtensionFirst` / `EGifPutExtensionLast` / `EGifCloseFile` / `MakeMapObject` | @0x1af558 / @0x1af384 / @0x1af5a4 / @0x1af938 / @0x1afd3c / @0x1b0190 / @0x1b02e8 / @0x1b04f4 / @0x1b0740 / @0x1b10e0 | Statically linked giflib 4.x |

```mermaid
sequenceDiagram
  participant J as Java (Qk/g9s)
  participant E as GIFEncoder
  participant Q as IQuantizer
  participant G as giflib 4.x
  J->>E: newInstance(path,w,h,loop,q,dither)
  E->>G: EGifSetGifVersion("89a") then EGifOpenFileName(path, false)
  loop each frame
    J->>E: writeGLFrame(delay)
    E->>E: glReadPixels(0,0,w,h,GL_RGBA,GL_UNSIGNED_BYTE) into quantizer input
    E->>E: byte rotate RGBA→ARGB per pixel
    E->>Q: quantizeBuffer()
    alt first frame
      E->>G: EGifPutScreenDesc(w,h,colorRes=8,bg=0,globalMap=palette)
      E->>G: NETSCAPE2.0 app ext {1, loop lo, loop hi}
    end
    E->>G: GCE 0xF9 {packed=0x05, delay lo, delay hi, transp=0xFF}
    E->>G: EGifPutImageDesc(0,0,w,h,interlace=0,localMap=palette)
    E->>G: EGifPutLine for rows h-1 … 0 (vertical flip)
  end
  J->>E: freeInstance → virtual destructor (closes file)
```

Details (all **Confirmed** from decompilation unless marked):

- **`newInstance`** (@0x1b18f0): gets the path with JNI `GetStringUTFChars` (env vtable +0x548), then builds a quantizer by id:
  - `3` → `MedianCutQuantizer` (`operator new(0x30)`): 256-entry `ColorMapObject` (`MakeMapObject(0x100, 0)` @0x1b19bc), an input `PIX` of `pixCreate(w, h, 32)`, and the dither flag stored.
  - `2` → `OctreeQuantizer`: same layout (`MakeMapObject` @0x1b1a14 / @0x1b1a58, `pixCreate` @0x1b1a28 / @0x1b1a6c), and the dither flag stored.
  - `1` **and any other value** → `GeneralQuantizer` (two code paths, each constructing `FixedPaletteBuilder` at @0x1b1970 and @0x1b1aa0): a `FixedPaletteBuilder`, a `NearestColorMapper` (a 0x8008-byte zeroed object, probably a 15-bit colour lookup cache, **Inferred**), a `w*h*4` RGBA buffer and a `w*h` index buffer. Dither is ignored.

  Then it allocates the `GIFEncoder` with fields `{GifFileType*, headerWritten=false, width, height, loop, quantizer, dither, errorCode=0}`, calls `EGifSetGifVersion("89a")` (call @0x1b1b64), then `EGifOpenFileName(path, 0)` (call @0x1b1b70; no existence test, overwrites). If the open fails, `errorCode = 1`.
- **`writeGLFrame`** (@0x1b1de4): if `errorCode != 0` (field +0x28) or there is no file (field +0x8), it returns silently. It logs a warning (`"writeGLFrame: OpenGL already in error state (err=0x%08X)"`, tag `GIFLibJNI`) if `glGetError()` (@0x1b1e30) is already set, then reads the **currently bound framebuffer** with `glReadPixels(0, 0, w, h, GL_RGBA=0x1908, GL_UNSIGNED_BYTE=0x1401)` (call @0x1b1e94) straight into the quantizer's input buffer (quantizer vtable +0x10 = `getInputBufferPointer`). Each 32-bit pixel is rotated `x → (x >> 24) | (x << 8)`, which turns memory order R,G,B,A into A,R,G,B. If `glGetError()` (@0x1b204c) fails after the read, it logs `"writeGLFrame: glReadPixels failed (err=0x%08X)"` and sets `errorCode = 8`. Then it calls `writeFrame(delay)` (@0x1b2080). Each step (`writeGLFrame`, `readPixels`, `convertByteOrder`) is wrapped in a `Profiler` that logs `[Profile:…] ENDED x ms` at debug level (tag `Profiler`).
- **`writeFrame`** (@0x1b3150):
  1. `quantizer->quantizeBuffer()` (virtual call), then get the palette (`ColorMapObject`, 256 entries). Each palette entry is logged as `colorMap[i]=r,g,b` at debug level.
  2. On the first frame: `EGifPutScreenDesc(w, h, ColorRes=8, Background=0, palette)` (call @0x1b345c; the first frame's palette becomes the global colour table). Then `EGifPutExtensionFirst(0xFF, 11, "NETSCAPE2.0")` (@0x1b3478) and `EGifPutExtensionLast(0xFF, 3, {0x01, loop & 0xFF, loop >> 8})` (@0x1b34a0). Errors set `errorCode` to 4, 2 or 3.
  3. Graphic Control Extension (`0xF9`, 4 bytes): `packed = 0x05` (disposal method 1 "do not dispose", transparency flag set), delay little-endian, **transparent index 255** (`EGifPutExtension(gif, 0xF9, 4, {5, delay lo, delay hi, 0xFF})`, call @0x1b3308). An error sets 6.
  4. `EGifPutImageDesc(0, 0, w, h, Interlace=false, palette)` (call @0x1b3328): every frame repeats its palette as a **local colour table**. An error sets 5.
  5. Writes rows from the bottom of the index buffer upwards (`EGifPutLine(row_ptr, w)`, call @0x1b3420, with `row_ptr` starting at row h−1 and stepping by −stride; pointer and stride come from quantizer vtable +0x20 `getOutputBufferPointer` and +0x30 `getOutputBufferStride`). This undoes GL's bottom-left origin. An error sets 7.
  6. Frames are always full-canvas. There is no frame differencing or cropping.
- **`freeInstance`** (@0x1b1db8): calls the virtual deleting destructor (vtable slot +8). The destructor `GIFEncoder::~GIFEncoder` (@0x1b3100, deleting; @0x1b30ac, complete) calls `EGifCloseFile(file)` **unconditionally** (call @0x1b3124 / @0x1b30d0; writes the `;` trailer), then deletes the quantizer through its virtual destructor, then frees the object. **Confirmed** (this revision's decompilation; previously Inferred).

Errors never reach Java. Once `errorCode` is non-zero, every later call is a no-op and the file is left truncated.

### 2.5 Quantizers

| Quantizer | Algorithm | Colours | Dither |
|---|---|---|---|
| `MedianCutQuantizer` (**used**, `quantizeBuffer` @0x1b2b6c) | **Exact path first:** scans pixels and collects unique RGB triples. If there are 256 or fewer, the palette is exactly those colours and each pixel is written by palette lookup into an 8-bit `PIX` (logs `checkSimple: colorCount=…, tooManyColors=…`, `simpleQuant success=…`). Otherwise `pixMedianCutQuant(pix, dither)` (call @0x1b2ee8; exact-path `pixCreate` @0x1b2d74, `pixSetPixel` @0x1b2e68) and the Leptonica colormap is copied into the GIF map. | up to 256 | Leptonica Floyd–Steinberg when the flag is set (the app passes false) |
| `OctreeQuantizer` (`quantizeBuffer` @0x1b28d0) | `pixOctreeColorQuant(pix, 0xF0 = 240, dither)` (call @0x1b28fc) | 240 | flag |
| `GeneralQuantizer` (FixedPalette, `quantizeBuffer` @0x1b2418; builder ctor @0x1b1bf4; `NearestColorMapper::mapColors` @0x1b21cc) | `FixedPaletteBuilder` builds a fixed map once: the 6×6×6 web-safe cube (0x00, 0x33, …, 0xFF; 216 entries), a grey ramp (… 0x29, 0x31, 0x39 … 0xF6, 0xFF) and zero padding up to 256. `updatePalette` (@0x1b217c, a single `ret`) is a no-op. `NearestColorMapper::mapColors` maps each pixel to the nearest entry. | 256 fixed | none |

**Transparency quirk (Inferred):** the GCE always marks index 255 transparent. When median cut produces 256 colours, or when the exact path finds exactly 256 unique colours, whatever colour sits at index 255 shows as transparent in viewers. With disposal 1 that shows through to the previous frame. GIF export ignores alpha: the readback alpha byte is never consulted when building the palette or the indices. A rebuild should cap the palette at 255 colours and reserve one index for transparency, or clear the transparency flag.

### 2.6 Comparison with upstream giflib

| Aspect | This build | Upstream giflib 5.x (current) |
|---|---|---|
| Open | `EGifOpenFileName(name, TestExistence)`, two arguments (call @0x1b1b70 passes `(path, 0)`); errors via the global `_GifError`/`GifLastError()` | `EGifOpenFileName(name, TestExistence, int *Error)` |
| Version | `EGifSetGifVersion(const char*)` global (`"89a"`, call @0x1b1b64 with a single pointer argument) | `EGifSetGifVersion(GifFileType*, bool)` |
| Colour map | `MakeMapObject` (@0x1b10e0) | `GifMakeMapObject` |
| GCE helpers | none (raw 4-byte `EGifPutExtension`, call @0x1b3308) | `EGifGCBToExtension`, `EGifPutExtensionLeader/Block/Trailer` |
| Verdict | **giflib 4.2.x** API (`GifErrorString` was added in 4.2; `GifLastError` was removed in 5.0). **Confirmed** from the decompiled call shapes and exports | — |

The GIF stream produced is plain GIF89a: one global table, local tables per frame, LZW via giflib, no interlace, no comments.

## 3. Which libraries a rebuild needs

| Library | Needed? | Replacement / recommendation |
|---|---|---|
| `libalight-nanovg` | Yes, if keeping the NanoVG path renderer | Build upstream NanoVG with an equivalent JNI ([17](17-native-nanovg.md)) |
| `libalight-giflib` | Only for GIF export | Build giflib 5.2 plus a quantiser (libimagequant, or Leptonica median cut), or a Kotlin encoder. Fix the delay offset and the index-255 transparency (§2.3, §2.5). Prefer a PBO or async readback over a blocking `glReadPixels`. |
| `libjavet-v8-android` | Yes, if scripted effects and live shapes are kept ([15](15-scripting-v8.md)) | Javet 4.x, or a smaller engine (QuickJS) if V8-specific behavior is not required |
| Fresco libs (5) | Optional | Only the media browser and thumbnails use Fresco. Coil or Glide plus the platform `ImageDecoder` (GIF and WebP from API 28) cover it. Editor decode does not use them. |
| `libandroidx.graphics.path`, `libdatastore_shared_counter` | Pulled in by AndroidX | Keep with the dependencies |
| `libcrashlytics*` | Optional (crash reporting) | Any NDK crash reporter |
| `libapplovin-native-crash-reporter` | No (ads SDK) | Drop with the ads SDK |
| `libpairipcore` | **No** | Integrity/licensing VM. A rebuild has no PairIP stubs and must not include it ([24](24-protection-and-mod.md)) |

## Rebuild notes

- Keep the GIF contract: a file path, size, loop count (0 = forever), quantizer choice and dither flag at creation, then one `writeFrame(delayCs)` per rendered frame from the current GL framebuffer, then close. Keep the centisecond remainder carry from `Qk/g9s` but assign each delay to the correct frame.
- Median cut with exact-palette passthrough (256 or fewer unique colours means lossless) is the visible quality behaviour users get. Reproduce it.
- Read pixels from a FBO or PBuffer of exactly `ExportParams.width × height`. The encoder assumes a packed `w*4` stride and bottom-up rows.
- Prefer giflib 5.2.x for thread safety (no global error state). Write per-frame local palettes only when they differ from the global one, to save size.
- Ship arm64-v8a, plus armeabi-v7a if older devices matter. Both ABIs carry the same set today.

## Open questions

1. Exact Leptonica version (the version string is formatted at runtime). (Resolved: the `GIFEncoder` destructor calls `EGifCloseFile` on every path, including after `errorCode` is set, @0x1b30ac/@0x1b3100; a stream left after an error is closed but incomplete.)
2. Whether `NearestColorMapper` uses its 32 KiB table as an RGB555 cache (only relevant to the unused FixedPalette mode).
3. Why the `newInstance` loop parameter is passed as `int` but written as 16-bit. Values above 65535 would wrap. The app always passes 0.
4. Whether any remote-config path selects Octree, FixedPalette or dithering. No Java caller other than `Qk/g9s` constructs `XK/C3553j`.
