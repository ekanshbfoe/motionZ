# 12. Timeline and playback

How the editor's timeline is laid out, drawn and manipulated (scroll, zoom, move, trim, keyframe drag, layer reorder, multi-select), and how the preview player turns a `Scene` into frames and sound in sync: the `ScenePlayer` facade, the Fellini "Previewer" core, the Choreographer frame clock, the `AudioTrack` output and the adaptive preview resolution.

The data the timeline edits (`startTime`, `endTime`, `inTime`, `outTime`, `speedMap`, keyframes, bookmarks) is defined in [05-scene-model.md](05-scene-model.md). Time units and the frame conversions (`TimeKt`) are in [06 §2](06-keyframes-easing-animators.md#2-time-units-and-conversions). Keyframe edit helpers are in [06 §3.4](06-keyframes-easing-animators.md#34-keyframe-editing-helpers-keyablektjava239-440). This doc does not repeat them.

## Scope & sources

Paths are relative to `analysis/ultra-motion-6.6.6/`.

| Area | Main sources |
|---|---|
| Timeline layout manager | `jadx/sources/com/alightcreative/app/motion/activities/edit/widgets/TimelineLayoutManager.java` (806 lines, 93 PairIP `native` methods), its overlay type `.../edit/widgets/AbstractC7756n.java`, lambdas in `jadx/sources/p480yU/` |
| Timeline host view | `jadx/sources/com/alightcreative/widget/RecyclerViewEx.java` |
| Timeline adapters and rows | `jadx/sources/p482yc/C17986mz.java` (whole-scene adapter), `p482yc/C17955cF.java` (single-element adapter), `p482yc/C17899Fo.java`, `C17890Ch.java`, `Z5b.java`, `ZX7.java`, `AbstractC17958d.java`, `InterfaceC17908J.java`, `AbstractC17993oJ.java` |
| Layer reorder | `jadx/sources/p482yc/fhj.java`, `jadx/sources/nCS/C16050j.java` |
| Row widgets | `jadx/sources/com/alightcreative/widget/KeyframeView.java`, `ThumbnailView.java`, `AudioThumbnailView.java`, `TimelineBackgroundView.java`, `TimelineTrimmingBarView.java`, `TimelineVerticalBarView.java`, `TimelineSimpleHighlightView.java`, `ThumbnailTimelineHighlightView.java`, `LevelMeterView.java` |
| Drag HUD and undo access | `jadx/sources/p076HW/AbstractC1305C.java`, `p076HW/InterfaceC1310o.java` |
| Preview gestures | `jadx/sources/p482yc/Kk1.java`, `p482yc/nKE.java`, `p482yc/AbstractC17934RP.java`, `p482yc/EnumC17994op.java` |
| Canvas snapping | `jadx/sources/com/alightcreative/snap/SnapGuide.java`, `jadx/sources/b1P/`, `jadx/sources/f0P/Wqz.java:608-1400`, `f0P/D9M.java:120-300`, `f0P/C14233oC.java:939-997, 1509-1545` (Move/Transform snap candidates), `jadx/sources/com/alightcreative/widget/ControlPad.java` (sticky snap maps) |
| Point scroller | `jadx/sources/com/alightcreative/app/motion/activities/edit/widgets/OutlineScrollerView.java` |
| ScenePlayer | `jadx/sources/p177Si/` (11 files): `fuX.java` (2003 lines), `C3042qz.java`, `InterfaceC3029Xo.java`, `InterfaceC3041o.java`, `AbstractC3028QJ.java`, `AbstractC3030aC.java`, `C3027Pl.java`, `l3D.java` |
| Fellini previewer core | `jadx/sources/Sbr/` (player factory and state), `jadx/sources/p010B7/` (29 files, `C0113z.java` 1953 lines), `jadx/sources/p391mF/`, `jadx/sources/p340fX/`, `jadx/sources/p108Kp/` |
| Audio output and clock | `jadx/sources/Bn1/` (`C0237w6.java` 1673 lines, `I28.java`, `C0235j.java`, `Dsr.java`, `C0236n.java`), `jadx/sources/p048F6/` |
| Worker thread base | `jadx/sources/com/alightcreative/mediacore/naxyasync/AbstractC8273o.java` |
| Resources | `apktool/res/values/dimens.xml`, `apktool/res/values/attrs.xml`, `apktool/res/layout/APKTOOL_RENAMED_0x7f0d0022.xml` (edit activity), `..._0x7f0d0027.xml` (play bar), `..._0x7f0d01ae/01af/01b0.xml` (grip, header, row) |

`EditActivity` (619 PairIP stubs) glues the timeline to the player. Its Kotlin metadata still lists field names (`scenePlayer`, `timelineLayoutManager`, `playPending`, `lagFrames`, `lastEstimatedFPS`, `audioPeak`, `multiTrimButtons`, and others), which this doc uses as evidence. See [99-roadblocks.md](99-roadblocks.md) R1.

## 1. Architecture at a glance

```mermaid
flowchart TB
  subgraph UI["Main thread: editor UI"]
    EA[EditActivity<br/>PairIP]
    RV[RecyclerViewEx id=timeline]
    TLM[TimelineLayoutManager<br/>PairIP: layout, draw, scroll, pinch]
    AD1[C17986mz<br/>scene layer adapter]
    AD2[C17955cF<br/>selected-element adapter]
    REO[fhj<br/>layer reorder helper]
    SH[(SceneHolder)]
    UM[(UndoManager LdY)]
  end
  subgraph PLAYER["ScenePlayer p177Si.fuX"]
    SP[InterfaceC3029Xo API<br/>play / pause / seek / callbacks]
    INSTR[StateFlow of SceneCompositionInstruction C3027Pl]
  end
  subgraph FELLINI["Fellini previewer p010B7.C0113z"]
    REQ[Request queue:<br/>SetTime, PlayUntil,<br/>UpdateComposition, UpdateFrameRate]
    TICK[Bn1.Dsr Choreographer ticker]
    AUD[Bn1.C0237w6 audio player<br/>AudioPlayerThread]
    AT[Bn1.I28 AudioTrack PCM16]
    GL[fX GL context thread]
  end
  RV --> TLM
  RV --> AD1
  RV --> AD2
  RV --> REO
  AD1 -- update/undo batch --> SH
  AD2 -- update --> SH
  SH --> UM
  EA --> SP
  SH -- subscribe --> INSTR
  SP --> REQ
  INSTR --> REQ
  TICK -- Indication(time) --> REQ
  AUD -- position = clock --> REQ
  AUD --> AT
  REQ -- render request --> GL
  GL -- renderWithGpu --> SURF[SurfaceView previewView]
  SP -- currentFrame, playState --> EA
  EA -- W1c frame / playing --> TLM
```

## 2. Timeline geometry

### 2.1 View tree and dimensions (**Confirmed**)

The timeline is a `RecyclerViewEx` with id `timeline` in the edit activity layout. Its layout manager is declared in XML (`app:layoutManager="...TimelineLayoutManager"`) with `rowHeight=28dp`, `rowHeaderWidth=@dimen/timeline_header_width_expanded` and `gripWidth=@dimen/timeline_grip_width` (`apktool/res/layout/APKTOOL_RENAMED_0x7f0d0022.xml:24`). The constructor reads styleable indices 12 (rowHeight, default 40), 11 (rowHeaderWidth, default 80) and 8 (gripWidth, default 80) (`TimelineLayoutManager.java` constructor after line 557).

| Dimension | Value | Use |
|---|---|---|
| `edit_timeline_height` | 280dp | Height of the timeline view |
| `timeline_row_height` / XML `rowHeight` | 28dp | Height of one layer row |
| `timeline_header_width_expanded` | 70dp | Row header (layer thumbnail) width |
| `timeline_grip_width` | 35dp | Reorder grip column width |
| `timeline_element_trim_grip_size` | 30dp | Left and right trim handle width on a clip; also the margin around a clip in a row (`C17899Fo` sets left and right margins to this) |
| `timeline_top_space` | 42dp | Ruler and current-time strip above the first row |
| `add_button_height` | 74dp | Space kept below the last row for the floating Add button |
| `timeline_base_dp_per_sec` | 100dp | `basePixelsPerSecond`, the horizontal scale at zoom 1 |
| `timeline_tick_sec` / `_halfsec` / `_frame` | 18 / 12 / 5dp | Tick heights for seconds, half seconds and frames |
| `timeline_tick_width` | 1dp | Tick width (stored as half width) |
| `timeline_tick_min_space` | 4dp | Minimum gap between ticks before a tick level is dropped (**Inferred**) |
| `timeline_cts_text_size` / `_topmargin` / `_offset` / `_bg_width` | 14dp / 19dp / -2dp / 70dp | Current-time label ("cts") above the playhead |
| `playhead_width` | 1.5dp | Playhead line |
| `timeline_bookmark_touch_size` | 42dp | Touch target of a bookmark marker |
| `timeline_scroll_margin` | 38dp | Edge zone that triggers auto-scroll during drags |
| `timeline_scroll_per_second` | 120dp | Vertical auto-scroll speed during layer reorder |
| `keyframeMarkerSize` / `keyframeStrokeWidth` | 2.5dp / 1dp | Keyframe glyphs |
| `selectedHeaderOffset` / `unselectedHeaderOffset` | 8dp / 8dp | Header slide-in offset for multi-select |
| `clipMaskHeaderOffset` | 14dp | Header indent for a clipping-mask layer |

All values are from `apktool/res/values/dimens.xml`.

A `View` with id `playheadTouchZone` (100dp × 38dp, top-centred over the timeline, `APKTOOL_RENAMED_0x7f0d0022.xml:25`) is the grab area for the current-time label. The tooltip string "Tap on the current time to create a bookmark. Long press to see other options." (`strings.xml`, `APKTOOL_RENAMED_0x7f140c71`) describes its gestures.

Theme attributes read by the layout manager: `amTickMarks`, `amPlayheadLine`, `amTimeBookmark`, `amDragLayerBg`, `amTimelineHeaderColor`, `amBackgroundGradientTop`, `amBackgroundGradientBottom` (**Confirmed**, attr list built in the constructor).

### 2.2 Coordinates

The horizontal axis is time, the vertical axis is the layer stack.

- **x from time:** `x = rowHeaderWidth + (t_ms · pixelsPerSecond / 1000) - scrollX`. **Inferred.** The `pixelsPerSecond` getter (`jX`) is a stub, but every drag handler converts a raw x delta back to time as `Δt_ms = (Δx / pixelsPerSecond) · 1000` (`C17986mz.java:616, 768`; `C17955cF.java:265, 362, 527`), and `ThumbnailView` converts `inTime · pixelsPerSecond / 1000` to pixels (`ThumbnailView.onDraw`).
- **Zoom:** `pixelsPerSecond = basePixelsPerSecond · scaleFactor`, with `scaleFactor` starting at 1.0. **Inferred** from the fields `basePixelsPerSecond`, `scaleFactor`, `scaleGesturePrevFocusX`, `scaleGestureScrollX`, `scaleInProgress`. Zoom limits are not readable (**Unknown**).
- **Row from y:** `Of6(y)` maps a y position to a row index. Row `r` spans `timelineTopSpace + r · rowHeight - scrollY` to the next row. **Inferred.**
- **Row order:** row 0 is the topmost layer. Adapters implement `InterfaceC17908J.J2(position) = (N - 1) - (position mod N)` for N elements (`C17986mz.java:1392`), so the last element of `Scene.elements` (drawn on top) is the first row. The single-element adapter always returns row 0.
- **Current time:** `MPw()` returns the current time in ms, `rR()` the current frame, `curMs()` also exists. `W1c(frame)` moves the playhead to a frame and `pr(time)` to a time (names from the Kotlin metadata `d2` of `TimelineLayoutManager`). The playhead stays fixed in the middle of the view and the content scrolls under it (**Inferred** from the centred `playheadTouchZone` and the `dispatchScrollEvents` runnable that turns scroll into frame changes).
- **Scroll to time:** horizontal scroll and current time are linked. `internalScrollX` is an observable property: each change removes and re-posts the `dispatchScrollEvents` runnable on the main `Handler` (`TimelineLayoutManager.java:292-313`), so scroll events are coalesced into at most one frame-change notification per message loop. `notifiedScrollFrame` (initial -1) suppresses repeat notifications for the same frame. The listener is `onScrollListener: (Int) -> Unit`. `EditActivity` installs it through `U8A` (`activities/U8A.java`), which forwards the frame to a PairIP method that seeks the player.

### 2.3 Layout model (**Confirmed** structure, **Inferred** placement maths)

Each layer contributes **four** adapter items. `C17986mz.getItemCount() = 4 · N` and `getItemViewType(pos) = pos / N` (`C17986mz.java:1478-1490`):

| View type | Placement enum `TimelineLayoutManager.C7752j.j` | Holder | Layout | Content |
|---|---|---|---|---|
| 0 | `BACKGROUND` | `Z5b` | plain `View` | Full-width row background. Tinted with a highlight colour when the row is the main camera layer, or `0xFF484B5B` (`-12039333`) while a reorder drag hovers it (`fhj.java` `m85274HI`). |
| 1 | `TIMELINE` | `C17899Fo` | `APKTOOL_RENAMED_0x7f0d01b0` (`SJ0/C2981rd`) | The clip bar: `elementFrame` card, `timelineItemBg` (`TimelineBackgroundView`), `elementThumbnails` (`ThumbnailView`), `audioThumbnails` (`AudioThumbnailView`), `elementKeyframes` (`KeyframeView`), `elementLabel`, `clippingMaskIcon`, `trimGripLeft`, `trimGripRight` |
| 2 | `HEADER` | `C17890Ch` | `APKTOOL_RENAMED_0x7f0d01af` (`SJ0/C2948b`) | Layer header: `trackThumb`, `trackTag`, `headerBg`, `layerVisibilityToggle`, `layerSelectionCheckmark`, `clippingMaskIndicator` |
| 3 | `GRIP` | `ZX7` | `APKTOOL_RENAMED_0x7f0d01ae` (`SJ0/g62`) | Reorder grip |

Every holder sets `TimelineLayoutManager.C7752j` layout params: `(startTime, endTime, row, placement)` with `-2 × -1` size defaults (`TimelineLayoutManager.java:315-395`). The layout manager reads these to place children:

- `TIMELINE` children span `x(startTime)` to `x(endTime)` plus the 30dp trim-grip margins, in their row. **Inferred.**
- `HEADER` children are pinned at the left edge (`rowHeaderWidth`), `GRIP` children at a fixed column, `BACKGROUND` children full width. **Inferred** from the enum and the `gripWidth` and `rowHeaderWidth` attributes.
- Children whose `C7752j` placement is `TIMELINE` are what the overlay and keyframe code iterate over (`C17986mz.Ml` `m85381HI`, `m85396o`).

Clip colour comes from the element type (`AbstractC17993oJ.java:58-103`, **Confirmed**). Each pair is (start, end) in hex:

| Type | Colours |
|---|---|
| Shape | `48C3F5` → `156AE0` |
| Live shape (Shape with `liveShape.id`) | `52CCBC` → `46A8D6` |
| Drawing | `6F92D5` → `A772D4` |
| Scene (group or nested) | `F16586` → `F66A28` |
| Text | `FAD961` → `F89436` |
| Audio | `5236D1` → `AF62D6` |
| Camera | `D13665` → `AA214A` |
| NullObject | `BDC3CE` → `A2AEC6` |

The pair is varied per element so neighbouring clips differ: start = `mix(a, b, ((191·id) mod 7)/7)`, end = `mix(a, b, ((773·id) mod 31)/31)`, then the end is pulled halfway towards the start (`m85423O`, `m85425nr`). The row label is black, or white for audio. `TimelineBackgroundView` also receives the `ElementTag` colours ([05 §6.5](05-scene-model.md#65-elementtag-sceneelementtagjava24-89)).

### 2.4 Row content

`C17899Fo.mo85024nr` (**Confirmed**):

| Element | Row shows |
|---|---|
| `hasFillImage`, `fillImage` set, `fillType == MEDIA` | `ThumbnailView` with `imageUri`, `inTime = 0`, `outTime = end - start` |
| `hasFillVideo`, `fillVideo` set, `fillType == MEDIA` | `ThumbnailView` with `videoUri`, `inTime = el.inTime`, `outTime = min(el.outTime, inTime + (end - start))` |
| `type == Audio` | `AudioThumbnailView` with `audioUri = src`, `inTime`, `outTime` as above, `loop` |
| Anything else | No thumbnails |

Label is `SceneElementKt.getDisplayLabel(element)`.

**ThumbnailView** (`widget/ThumbnailView.java`, **Confirmed**): tiles thumbnails left to right. Tile width = `max(1, bitmapWidth · viewHeight / bitmapHeight)`, skipped if under 5 px. For each tile at pixel `p` (aligned to a multiple of the tile width), the source time is `p · 1000 / pixelsPerSecond` ms. Video tiles come from the video thumbnail cache (`C3858Pl.m14406r` sync lookup, `m14409ty` async fetch). Missing tiles show the first frame until the async result invalidates the view. An image fill repeats the one thumbnail and draws a translucent white wash (`0x55FFFFFF`). It implements:

- `InterfaceC17870vd.rl(currentTime, startTime, endTime, fphs, pixelsPerSecond)`: called by the layout manager on scroll or zoom. It stores `pixelsPerSecond` and only invalidates if the range of visible tiles changed.
- `InterfaceC17869u.n(playing)`: sets `allowLoadThumbs = !playing`. While playing, invalidations are deferred (`pendingInvalidate`) and replayed when playback stops. The layout manager's `playing` property fans this out to every child (`TimelineLayoutManager.java:270-290`, `C7754w6`).

**AudioThumbnailView** draws a waveform of the audio between `inTime` and `outTime`, honouring `loop`. Peaks are computed off-thread through the audio graph `p029Di.CN3` in chunks and cached per URI. Its constants are hidden by the mod's integer obfuscation, so chunk sizes are **Unknown**. Decoding is covered in [19](19-media-decode-and-audio.md).

**Row header** (`C17890Ch.java:127-226`, **Confirmed**): the header background is the tag colour. A clipping-mask layer is indented and its thumbnail scaled to 0.83. Missing media, audio, null and camera layers show fixed icons. Other layers get a thumbnail from the `rCj` bitmap cache or from `SceneThumbnailMaker.makeThumbnailAsync`. With the preference `thumbBounds == "element"`, the element is rendered alone: transform frozen at p=0.3 with opacity 1, effects without scripts kept, at time `thumbnailTime + 1000` for nested scenes, cropped to its bounds.

## 3. Timeline drawing (TimelineLayoutManager, PairIP)

Drawing goes through two hooks from `RecyclerViewEx`: `ty(rv, canvas)` before children (`dispatchDraw`) and `az(rv, canvas)` after them (`onDrawForeground`) (`widget/RecyclerViewEx.java`). Both are stubs. What they draw is **Inferred** from the fields:

| Layer | Fields | Notes |
|---|---|---|
| Background gradient | `timelineBgGradient`, `bgGradTop`, `bgGradBot`, `backgroundGradientTop/Bottom` | Vertical `LinearGradient` |
| Ruler | `timescalePaint`, `tickHeightSec`, `tickHeightHalfSec`, `tickHeightFrame`, `halfTickWidth`, `timelineTickMinSpace`, `framesPerHundredSeconds`, `totalTime` | Second, half-second and frame ticks; a level is skipped when its spacing would be below 4dp |
| Header column background | `timelineHeaderBgPaint` | |
| Bookmarks | `bookmarks: Map<Int, SceneBookmark>`, `bookmarkPaint`, `bookmarkPath`, `_bookmarkColors`, label lambda `C7B(int, SceneBookmark, int)` | One marker per bookmark time; colour from `SceneBookmark.appearance` ([05 §3.4](05-scene-model.md#34-scenebookmark-scenescenebookmarkjava10-15)) |
| Retime marks | `retimeIn`, `retimeOut` | Nested-scene in and out points while retiming ([06 §9](06-keyframes-easing-animators.md#9-nested-scene-retiming-retimedscene)) |
| Project thumbnail time | `thumbnailTime` | Marker for `Scene.thumbnailTime` |
| Dragged layer | `draggingLayers`, `draggingLayerOffset`, `dragLayerPaint` | Reorder ghost (§4.6) |
| Keyframe glyph template | `keyframeCBSpline`, `keyframePath`, `keyframeBounds` | Same glyph as `KeyframeView` |
| Playhead and current time | `playheadPaint`, `currentTimePaint`, `ctsTextSize`, `ctsBgWidth`, `scratchRect` | |
| Overlay | `overlay: AbstractC7756n` | See below |

**Overlay modes** (`edit/widgets/AbstractC7756n.java`, **Confirmed** types):

| Variant | `toString` | Set by | Draws (**Inferred**) |
|---|---|---|---|
| `w6` (object) | `PlayheadAndCurrentTime` | Default; restored on every drag end | Normal playhead and time label |
| `j(oldFrames: Set<Int>, newFrames: Set<Int>)` | `FrameChangeMarker` | Move and trim drags | Vertical markers at the original and new start/end frames |
| `n(frame: Int)` | `KeyframeMarker` | Keyframe drag | Marker at the keyframe's target frame |

## 4. Gestures on the timeline

### 4.1 Gesture routing (**Confirmed**, `widget/RecyclerViewEx.java`)

`RecyclerViewEx` extends `RecyclerView` and forwards to the layout manager through four interfaces:

| Interface | Method on TLM | When |
|---|---|---|
| `InterfaceC8391Ml` | `qie()` | First move past touch slop with `|dx| ≥ |dy|`: horizontal scroll starts (axis lock) |
| | `HI()` | First move past slop with `|dy| > |dx|`: vertical scroll starts |
| `InterfaceC8393n` | `xMQ(event, intercepted)` | Tap: `ACTION_UP` with no scroll, no multi-touch and press shorter than the long-press timeout |
| `InterfaceC8394w6` | `O(detector)`, `rl(detector)`, `nr(detector)` | Pinch begin, scale (a `true` result triggers `requestLayout`), end. A second pointer cancels the ongoing scroll by sending a synthetic `ACTION_CANCEL` to `RecyclerView` |
| `InterfaceC8392j` | `ty(rv, canvas)`, `az(rv, canvas)` | Draw under and over children |

The tap handler resolves what was hit and calls `onClickListener: Function5` (parameters include the pixel position `px`, `py`; the full signature is **Unknown**). `EditActivity` uses it for empty-area taps, ruler taps (bookmark creation) and bookmark taps (**Inferred**).

### 4.2 Scroll and pinch-zoom (**Inferred**, all stubs)

- `waP(dx)` and `rxp(dy)` are the `RecyclerView` scroll hooks. `scrollHorizontallyBy` updates `internalScrollX` (clamped to `[0, totalTime]` in pixels) and therefore the current frame. `scrollVerticallyBy` updates `internalScrollY` (clamped to the row stack plus `addButtonHeight`).
- `n7b(state)` tracks the `RecyclerView` scroll state (`scrollState`, with `poH(state)` giving its debug name).
- Pinch: on begin the layout manager records `scaleGesturePrevFocusX` and `scaleGestureScrollX` and sets `scaleInProgress`. On scale it multiplies `scaleFactor` by the detector factor and adjusts scroll so the time under the focus point stays put. On end it clears `scaleInProgress`.
- When the static `sPlay` flag or the `playing` property is set, the layout manager follows the player's frame through `W1c(frame)` and does not emit scroll events back.

### 4.3 Whole-scene adapter: selection and moves (`p482yc/C17986mz.java`, **Confirmed**)

Used when no single element is opened. Constructor: `(SceneHolder, SceneThumbnailMaker, getEditingKeyableProperties: () -> List<lens>)` (`:1290`). It subscribes to the `SceneHolder` and calls `notifyDataSetChanged()` whenever the `Scene` instance changes (`:1350`). Stable ids are element ids. Selection is a `Set<Long>`; callbacks `onSelectionChanged(Set)` (`xMQ`), `onMultiSelectStarted(Set)` (`gh`) and `onElementClicked(Long)` (`mUb`) are set by the activity.

**Header touch (`C17986mz.I28`, `:114-520`)**

| Gesture | Effect |
|---|---|
| Down | Arm a long-press timer at 95% of the system long-press timeout (`:495-500`) |
| Long press | Toggle the row in the multi-select set. Adding: `layerSelectionCheckmark` shown, header slides by `selectedHeaderOffset` (120 ms animation), haptic feedback. The visibility toggles of all rows hide while a multi-selection exists. Then drag-select mode starts. |
| Move after long press | Any other header under the finger is added to the selection (haptic each time) |
| Tap with multi-select active | Toggle this row |
| Tap with no multi-select, on the eye button | `sceneHolder.update(element.copy(hidden = !hidden))` |
| Tap elsewhere | `onElementClicked(id)` |

Hidden layers are dimmed: eye icon alpha 0.5 (0.9 visible), thumbnail 0.6, tag 0.5.

**Background touch:** `ACTION_UP` on a background row clears the multi-selection (`s7N`, `:1372`).

**Clip-bar touch: long-press move (`C17986mz.Ml`, `:521-1212`)**

1. Down above `timelineTopSpace` is ignored (ruler area). Otherwise remember the raw x, the original `startTime` and `endTime`, and arm a long-press timer at 95% of the timeout.
2. Long press fires (`WPU` / `m85397r`): request no intercept from the parent, scale the bar to 1.04 over 130 ms with a `sin(πt)` interpolator, raise `translationZ` to 10, open the editor's time HUD (`InterfaceC1310o`, obtained with `AbstractC1305C.m4596B(activity)`) showing the delta `+00:00:00` and the start time as `mm:ss:ff`, and set the overlay to `FrameChangeMarker`. With a multi-selection, every selected bar is lifted the same way.
3. Move: `newStart = roundToFrameStartTime(origStart + (Δx / pixelsPerSecond) · 1000, fphs)`, `newEnd = newStart + (origEnd - origStart)`. The bar's layout params are updated live. The HUD shows `+mm:ss:ff` (delta) and `mm:ss:ff` (new start). With a multi-selection, every selected element moves by the same delta, and the HUD uses the earliest start and the latest end of the group (`m85400ty`, `m85381HI`).
4. Edge auto-scroll: if the finger is within `timeline_scroll_margin` (38dp) of the left or right edge, a runnable scrolls by `scrollSpeed · speedFactor / 60` px every 16 ms, where `speedFactor = max(1, overshoot / (margin / 5))`, and compensates the drag origin by the scroll delta (`:636-660`, `:737-760`). Leaving the zone cancels it.
5. Up: restore scale and Z, dismiss the HUD, reset the overlay, `requestLayout`. If the bar was lifted and the gesture was not cancelled:
   - Single element: `sceneHolder.update(el.copy(startTime = newStart, endTime = newEnd))` when it moved.
   - Multi-selection: open an undo batch with `AbstractC1305C.m4604J2(activity)` (an `LdY` batch, see [11](11-editor-architecture.md)), `update` each moved element, then close the batch (`mo7298n()`), so the group move is one undo step.
   - A short tap without long press calls `onElementClicked(id)`.

Moves are **frame-quantised only**. No readable code snaps a moving clip to other clips' edges, the playhead or bookmarks. If such snapping exists, it is inside the PairIP layout manager (**Unknown**).

### 4.4 Selected-element adapter: trim, move, retime, keyframe drag (`p482yc/C17955cF.java`, **Confirmed**)

When one element is open for editing, the timeline shows just that element (two items: TIMELINE row at position 0, HEADER at 1, `:1285-1300`). Constructor: `(SceneHolder, SceneThumbnailMaker, elementId, getEditingKeyableProperties, getKeyablePropertiesSelected, EventLogger)` (`:1044`). It re-resolves the element by id on every `SceneHolder` change.

The row's two `ImageView` grips (`trimGripLeft`, `trimGripRight`) idle at alpha 0.2. In the speed-control edit mode (`editMode == R.id.editmode_speedctl`) they show retime icons instead of trim icons (`m85228te`).

On `ACTION_DOWN` (`:628-880`) the handler decides what the touch is about. Let `g` = trim grip size (30dp) and `w = viewWidth - 2g`:

1. Collect the times of all keyframes of the editing properties (only keyed ones). Find the keyframe time `k` whose x `g + k·w` is closest to the touch.
2. If such a keyframe exists and `|touchX - g - k·w| < g`: **keyframe drag**, armed at 90% of the long-press timeout.
3. Else if `touchX < g`: **trim start** (left grip alpha 0.3).
4. Else if `touchX > viewWidth - g`: **trim end** (right grip alpha 0.3).
5. Else: **move** (both grips alpha 0.15).

Cases 3 to 5 arm at 25% of the long-press timeout. (The decompiled branch structure is duplicated; the 25% and 90% values are read from the two branches, **Inferred** assignment.)

| Mode | During drag | On release |
|---|---|---|
| Move | Same as §4.3 step 3 for one element | `update(el.copy(startTime, endTime, inTime, outTime))` if changed |
| Trim start | `newStart = roundToFrameStartTime(origStart + Δt)`, clamped to at most `origEnd - frameDuration + 1`; `inTime = TrimmingKt.recomputeInTime(el, newStart)`; keyframe glyphs are re-projected live with `timeScaleFactor = (end - start)/(origEnd - newStart)` and `timeOffset = (start - newStart)/(origEnd - newStart)`; thumbnails follow the new `inTime`. HUD shows delta, the new media in-time and a "start" caption. | Normal mode: `copyAdjustingKeyframeTiming(el, p ↦ p·scale + offset)` so keyframes keep their absolute times, then `copy(startTime, endTime, inTime, outTime)`. Speed-control mode: keep keyframes, set new start and end, and scale every `speedMap` value by `oldDuration / newDuration` (`UserParameterKt.copyAdjustingFloatValue`). |
| Trim end | `newEnd` clamped to at least `start + frameDuration - 1`; `outTime = TrimmingKt.recomputeOutTime(el, newEnd)` | Normal: keyframes scaled by `oldDuration/newDuration` and trimmed; speed-control or zero-length: speed map scaled as above |
| Keyframe drag | `p' = clamp((roundToFrame(origAbsTime + Δt) - start) / (end - start), 0, 1)`. HUD shows `mm:ss:ff (xx.x%)` and the delta. Overlay `KeyframeMarker(frame)`. `KeyframeView.editKeyframe = p'`. | For each editing property, find the keyframe(s) at the old time and set their time to `p'` through a property lens, re-sorting the list. In the speed-control mode the speed map is edited instead (`AbstractC14242p4.m72793ck`) and more than one property is an error ("More than one property changed during speed change"). The result is committed with one `update`. |

`TrimmingKt` maths is readable (`scene/TrimmingKt.java:12-90`): `recomputeInTime`/`recomputeOutTime` map a new scene time through the element's `timeMapping` speed function ([06 §8](06-keyframes-easing-animators.md#8-speed-ramps-timemapping)). `trimStart` and `trimEnd` return `null` when the remaining length would be under 1 ms.

**Visibility toggle** on the header of this adapter fires on `ACTION_DOWN` (not up), logs the analytics event `layer_visibility` and updates `hidden`. `m85231nY()` reports "touch in progress" for 200 ms after any visibility tap, so the activity can ignore follow-up gestures.

### 4.5 Keyframe display (`widget/KeyframeView.java`, **Confirmed**)

| Property | Meaning |
|---|---|
| `keyframeTimes: List<Float>` | Local times `p` of keyframes of the properties being edited in the open panel (or empty) |
| `altKeyframeTimes: List<Float>?` | Local times of keyframes of all keyable properties of the element (`SceneElementKt.getKeyableProperties`) |
| `keyablePropertiesSelected: Int` | How many properties the panel is editing |
| `timeScaleFactor`, `timeOffset` | Live re-projection during trims |
| `editKeyframe: Float?` | Keyframe being dragged |
| `highlightIndex: Int?` | Keyframe on the current frame |

Glyph x: `width · (p · timeScaleFactor + timeOffset)`. The glyph is a closed cubic B-spline (`AbstractC3628j.m13467n()`), scaled to the row height.

- Alt keyframes not also in `keyframeTimes`: white fill at alpha 160, scale 0.4.
- Edited keyframes: white fill, black 1dp outline, scale 0.65.
- Several edited keyframes at the same time (count > 1): drawn twice, offset ±20% of the height.
- Mixed (editing several properties but fewer keyframes than properties at this time): lower copy uses colour `SolidColor.P6`.
- Highlighted (current frame matches): scale 0.85 (0.75 if stacked) with an accent-colour outline 4× the stroke width.
- Dragged keyframe: outline only.

`rl(currentTime, start, end, fphs, pps)` recomputes `highlightIndex` by comparing `frameNumberFromTime(start + p·(end-start))` with the current frame. A view with no keyframes reports `willNotDraw`.

Adding, deleting and easing keyframes happens from the property panels and the keyframe navigation buttons, not by tapping the row (see [13](13-property-panels-and-tools.md)).

### 4.6 Layer reorder (`p482yc/fhj.java`, **Confirmed**)

`fhj(recyclerView)` installs an `OnItemTouchListener` and a `GestureDetector`. States (`EnumC17968n`, `:176`): `NONE`, `PENDING`, `SCROLL`, `DRAG`, `CANCELLED`, `DONE`. Each transition is also written to the global int `nCS.C16050j.m78338t(n)` as 0..5 (NONE 0, PENDING 1, SCROLL 2, DRAG 3, CANCELLED 4, DONE 5). The ScenePlayer reads that value to know the timeline is being scrolled (§7.4).

```mermaid
stateDiagram-v2
  [*] --> NONE
  NONE --> PENDING: ACTION_DOWN
  PENDING --> SCROLL: GestureDetector.onScroll
  PENDING --> DRAG: onLongPress and canStartDrag(row)
  PENDING --> CANCELLED: onLongPress and not allowed
  DRAG --> DONE: ACTION_UP (callback from,to)
  DRAG --> CANCELLED: disallowIntercept requested
  SCROLL --> NONE: ACTION_UP
  DONE --> NONE: ACTION_UP handled
  CANCELLED --> NONE: ACTION_UP
```

- Start (`m85294ty`, `:435`): the row is the holder's row, or `Of6(y)` for empty space. The activity's predicate `canStartDrag(row)` decides. On success: remember the origin, set `draggingLayers = [row]` and clear `mainCameraLayer` on the layout manager.
- Move (`m85281XQ`, `:320`): `offset = y - startY`; `draggingLayerOffset = offset`; `target = round(row + offset / rowHeight)`. The dragged row is translated by `offset`. Rows between origin and target shift by one row height (up or down) to open a gap.
- Vertical auto-scroll (`m85291r`, `:388`): above `timelineTopSpace + margin/2` scroll up at `speed = max(1, depth / (margin/3))`; below `height - margin` scroll down at `max(1, depth/(margin/5))`. Each step scrolls `timeline_scroll_per_second · speed / 60` px every 16 ms.
- End: `DONE` calls `onReorder(fromRow, toRow)`. Every row's translation is reset. `EditActivity` applies the move to `Scene.elements` (PairIP).

Reordering of colour swatches in the colour picker uses a separate `ItemTouchHelper.Callback` (`p482yc/C17937Sw.java`), not this helper.

### 4.7 Multi-select actions

`EditActivity` keeps `multiTrimButtons`, `multiLeftExtendButtons` and `multiRightExtendButtons` (metadata field names). With a multi-selection the play bar offers group trim to the playhead and extend left or right. The logic is PairIP (**Inferred** from names). Group moves are described in §4.3.

## 5. Snapping

### 5.1 Time snapping (timeline)

Every timeline drag quantises to the frame grid with `TimeKt.roundToFrameStartTime` (moves, trims) or `roundToFrame` (keyframes) (**Confirmed**, §4.3 and §4.4). Minimum clip length is one frame (trim clamps use `100000 / fphs`). No magnetic snapping between clips, to the playhead or to bookmarks is visible in readable code (**Unknown** for the PairIP layout manager).

### 5.2 Canvas snapping (preview)

`SceneSelection.snapGuides: List<SnapGuide>` holds the guides to draw. `SnapGuide(axis: X|Y, pos: Vector2D, type, length)` (`snap/SnapGuide.java`), with `type ∈ {NORMAL, EDGE, SCREEN}` (`b1P/Wre.java`) and `length = -1` meaning an infinite line.

| Producer | Rule (**Confirmed**) |
|---|---|
| Point and handle drag (`f0P/Wqz.java:860-905`, `:1367-1400`, `:608-625`, `:3180-3225`) | Snap targets are the other control points' x and y offsets relative to the dragged point, plus sentinels at ±100000. `SR(snaps)` builds a piecewise-linear map from accumulated finger movement to output position: around each target the input range is widened by 25 units, so the output holds still at the target for 25 units of finger travel ("sticky" snap). `H6M(map, accum)` interpolates between the floor and ceiling entries. When the output equals a target and did not change this step, a `NORMAL` guide is added for that axis. |
| Size matching (`f0P/D9M.java:120-300`) | While scaling, the element's bounds size is compared with every other renderable element visible at the current time. Matches within 0.01 units on width and/or height produce `EDGE` guides along the element's left and/or bottom edges and along the matched element's edges (`b1P.I28.rl(bounds, LEFT|TOP|RIGHT|BOTTOM)`). |
| Move/Transform location drag (`snapHandler` = `tdZ`, `f0P/C14233oC.java:144-156`, `:1847-1849`, installed on the `ControlPad` at `:2125`) | XY mode `GRh` (`:939-997`) or Z mode `m72642ex` (`:1509-1545`), see the table below. |
| Size matching (`f0P/D9M.java:120-300`) | While scaling, the element's bounds size is compared with every other renderable element visible at the current time. Matches within 0.01 units on width and/or height produce `EDGE` guides along the element's left and/or bottom edges and along the matched element's edges (`b1P.I28.rl(bounds, LEFT|TOP|RIGHT|BOTTOM)`). |

**Snap candidates** are `Snap(axis, distance, guides)` objects (`b1P/C7121n.java:8-59`, `toString` "Snap(axis=…, distance=…, guides=…)"). `b1P.I28.t(axis, distance, pos, type)` (`b1P/I28.java:181-192`) makes one with a single infinite guide (`length = −1`) at `pos` on that axis. `distance = target − current`, i.e. how far the element must move to align. Move/Transform builds them with `addX(target, current = location.x, type = NORMAL)` / `addY(...)` / `addZ(...)` (`:1294-1296`, `:1328-1336`, `:1167-1175`, `:1373-1375`, `:1363-1371`, `:1755-1757`). **Confirmed.**

| Mode | Target | Current value compared | Guide type | Lines |
|---|---|---|---|---|
| XY | scene centre x = `W/2` | `location.x` | `SCREEN` | `:957-959` |
| XY | scene centre y = `H/2` | `location.y` | `SCREEN` | `:960` |
| XY | this element's location at each of its other location keyframes (camera and parenting applied; keyframes on the current frame skipped) | `location.x` / `.y` | `NORMAL` | `:961-978` |
| XY | each other element alive at the playhead, with a transform, not hidden: its location x and y (camera and parenting applied) | `location.x` / `.y` | `NORMAL` | `:979-986` |
| XY | same elements: their bounds' left and right edges | this element's left and right edges (all four pairings) | `NORMAL` | `:987-990` |
| XY | same elements: their bounds' top and bottom edges | this element's top and bottom (all four pairings) | `NORMAL` | `:991-994` |
| Z (`adjust_z` toggle) | z = 0 (the screen plane) | `location.z` | `SCREEN` | `:1532` |
| Z | the active camera's focus plane `cam.z + focusDistance` (camera preview on and focus blur enabled) | `location.z` | `SCREEN` | `:1533-1536` |
| Z | each other element's z (parenting applied) | `location.z` | `NORMAL` | `:1537-1540` |

Z candidates are put on the **Y** axis (`poH`, `:1755-1757`) because the Z drag uses vertical finger motion; their guides are horizontal lines at y = the z value, so they are only meaningful as a "snapped" signal. **Confirmed** (code), **Inferred** (intent).

**Sticky snapping and thresholds** (`widget/ControlPad.java`, **Confirmed**):

* On touch down (`qie`, `:440-484`) the pad asks `snapHandler(scene, element)`, splits candidates by axis, merges candidates with the same distance (`KN`, `:318-345`), adds sentinels at distance −100000 and +100000 (`:212-216`), and sorts them.
* `xMQ` (`:498-535`) turns the sorted list into a `TreeMap<Float, Snap>` keyed by finger travel: with `f = (number of negative distances) + (0.5 if one distance is exactly 0)`, candidate `i` occupies the travel interval `[d_i + (i − f)·T, d_i + (i + 1 − f)·T]` where `T = snapThreshold = 25` (`:210`; settable by `setSnapThreshold`, `:635-637`, no caller in readable code). So each snap target "holds" the element for 25 units of accumulated finger travel, and the plateaus are packed so that the zero-travel point stays at distance 0.
* Each move (`Ik`, `:226-316`): smoothed speed `damp = 0.65·damp + 0.35·|Δ|/dt`; with the `controlpadAccel` preference the step is multiplied by `clamp((damp/600)^1.1, 0.5, 2.5)`; with `compensateForElementTransform` it is rotated by `−rotation` and divided by scale. The accumulated travel goes through `o(map, accum)` (`:424-438`): linear interpolation between the floor and ceiling entries' distances, dividing by `max(1, ceilKey − floorKey)`. Inside a plateau both entries are the same snap, so the output is constant at that distance.
* When the output did not change on an axis this step, every candidate on that axis whose distance equals the output contributes its guides to `SceneSelection.snapGuides`; otherwise the axis shows none (`:262-296`). A haptic tick (`LEl.rl(view).n()`) fires when a new guide appears (`:300-314`).
* The units are scene pixels of the element's parent space before the camera mapping (`motionHandler` converts through `p482yc/LIz`, see [14 §8.4](14-element-types-deep-dive.md#84-editing-in-3-d)). There is no distance-in-pixels threshold: snapping is purely travel-based.

Drawing (`b1P/I28.java:97-137`, `m48762O`): red lines, width `snapGuideWidth` (0.5dp, `apktool/res/values/dimens.xml:1176`) divided by the preview zoom; `SCREEN` guides are twice as wide. Infinite guides span ±999999; finite guides are drawn 8 units off the edge. The camera transform passed in is only logged; the coordinate mapping is the identity (`:139-142`). Rendering is called from `SceneRenderingKt.java:928-931` in the overlay pass ([16 §4.2](16-rendering-pipeline.md#42-step-by-step) step 17).

**Orientation parameters.** Dragging an `<orientation>` (quaternion) effect parameter on the canvas is, by all readable evidence, a virtual-trackball gesture; the algorithm is in [14 §8.5](14-element-types-deep-dive.md#85-orientation-trackball-scenetrackballktjava) (**Inferred**, the gesture code is PairIP).

### 5.3 Outline point scroller

`OutlineScrollerView` (`edit/widgets/OutlineScrollerView.java`, used by the point editor `f0P/Wqz` through layout `APKTOOL_RENAMED_0x7f0d00c3`) is a vertical, fling-able (`OverScroller`) strip that lists a shape's outline points spaced between `outlineScrollerMinSpace` (75dp) and `outlineScrollerMaxSpace` (95dp) by path distance, with a 12dp snap margin to settle on a point. It reports selection changes through `selectionChangeListener` and supports `multiselectMode`. It is not part of the time axis.

## 6. Playhead, current time and bookmarks

- The playhead is a vertical line (`playhead_width` 1.5dp, `amPlayheadLine` colour) with the current-time label above it (`ctsBgWidth` 70dp background, 14dp text) (**Inferred** drawing, **Confirmed** dimensions).
- Time-code formats used by the HUDs: `mm:ss:ff` absolute and `+mm:ss:ff` delta through `TimeKt.formatFrameNumber(frame, fphs, pattern)` (**Confirmed** call sites).
- Skip buttons: the play bar layout (`APKTOOL_RENAMED_0x7f0d0027.xml`) contains `levelMeterView`, `buttonUndo`, `buttonRedo`, `buttonSkipBack`, `buttonPlay`, `buttonSkipFwd`, `buttonCopyPasteOverflow`, `buttonBookmark`, `buttonPreviewMode`. The skip targets (start/end, previous/next keyframe or bookmark) are PairIP (**Unknown**).
- Bookmarks: tapping the current-time label creates a bookmark at the current time; long press shows options (tooltip string). Bookmarks live in `Scene.bookmarks` ([05 §3.4](05-scene-model.md#34-scenebookmark-scenescenebookmarkjava10-15)) and are pushed to the layout manager with `GT(map)`. The first-use tooltip is gated by the preference `showBookmarkTooltip`.

## 7. Playback

### 7.1 ScenePlayer API (`p177Si/InterfaceC3029Xo.java`, `fuX.java`, **Confirmed**)

Factory: `l3D.n(contextTag, context, eventLogger, sceneHolder, flag = true)` returns `fuX` (`p177Si/l3D.java`).

| Method | Behaviour |
|---|---|
| `HI(frame, flag)` / `mUb(frame, flag)` | Seek: `previewer.seek(Time(timeFromFrameNumber(frame, fphs)))` (`fuX.java:1828`) |
| `nY(loop)` | Play. Stores `loop`. If the position is at or past the composition end, a looping play seeks to 0 first; a non-looping play emits `playState(true)` then `playState(false)` and returns. Otherwise `previewer.playUntil(Time.max)` (`:1911-1937`) |
| `pause()` | `previewer.pause()` |
| `iF(surfaceHolder)` / `rV9()` | Attach or read the output `SurfaceHolder` |
| `XQ`/`gh(listener: (Int) -> Unit)` | Add or remove a **current frame** listener |
| `ty`/`e(listener: (Boolean) -> Unit)` | Add or remove a **play state** listener |
| `fD`/`S(listener)` | Add or remove a media-coordination error listener |
| `Uo(frame): Float` | Current audio peak level (from `Active.audioPeak`), used by `LevelMeterView` |
| `wTp()` | Bump the composition `generationId` (force re-render without a scene change) |
| `aYN()` | Clear GPU texture caches (runs on the GL thread, 1.5 s timeout) |
| `r()` | Flush caches (200 ms timeout) |
| `v(after)` | Release codec instances: pause, reset the previewer, run `after` on the main dispatcher |
| `release()` | Tear down (200 ms timeout) |
| `J2()` | The `SceneHolder` it renders |
| `WPU(c)`/`dR0()` | Set or get a `cBL.C7276j` option object (**Unknown** role) |

All live players are tracked in a weak list so `AbstractC3028QJ.t()` can clear every player's texture caches at once (`AbstractC3028QJ.java`, "clearScenePlayerTexCaches").

`C3042qz` (`p177Si/C3042qz.java`) wraps a `fuX` (created with flag `false`) for previews outside the editor. It exposes `StateFlow`s for position `PlayerPosition(timeUs, frame)`, last error and `isPlaying`, and adds `s7N(startMs, endMs)`: seek to the start frame and play, then pause after more than 10 frame callbacks at or past the end frame. `nY` restarts from 0 when at the end. It also turns on the camera preview in `UserPreviewMode` when the scene has a camera. It is used by `p349gY/C14599n` (**Inferred**: preset or template preview).

### 7.2 Playback state machine

The Fellini previewer state (`Sbr/InterfaceC3020j.java`, **Confirmed**):

```mermaid
stateDiagram-v2
  [*] --> NotCreated: w6.n
  NotCreated --> Created: setComposition(composition, instruction)
  state Created {
    [*] --> Inactive: playbackState = n.C18329n (no surface)
    Inactive --> Paused: surface ready
    Paused --> Playing: playUntil(end)
    Playing --> Paused: pause() / end reached
    Paused --> Paused: seek(time)
  }
  Created --> NotCreated: reset / release
```

- `w6.j(composition, compositionInstruction, time, playbackState)` is "Created". `time` is the current composition time (ns).
- `n.j(outputSize, isPlaying, audioPeak)` is "Active". `audioPeak` is set only while playing.
- Previewer requests (`p010B7/C0113z.java` strings): `SetTime(time)`, `PlayUntil(endTime)`, `UpdateComposition(composition, compositionInstruction)`, `UpdateFrameRate(frameRate)`, plus "clear cache". Using it after release or a crash throws "Previewer cannot X after its release method has been called" / "after it crashed".
- `ScenePlayer.isPlaying` is derived from `Active.isPlaying` (`AbstractC0094QJ.J2`).
- **Looping** (`fuX.java:1065-1080`): a collector watches consecutive states. If looping is on, the previous state was active and the new time is at or past `SceneKt.getDuration(scene)`, it seeks to frame 0 and calls `nY(loop)` again. The preference `loopingPlay` ("Looping Playback") supplies `loop` (**Inferred** wiring).
- **Play state callbacks** are emitted from a flow of `isPlaying` (`fuX.C3036j.j`, `:555`). **Frame callbacks** come from a flow of `frameNumberFromPTSNanos(min(time, totalTime·10^6), fphs)` (`:960-985`), only while the playback state is active.

`EditActivity` receives both and drives the timeline (`W1c(frame)`, `VK2(playing)`), the play button and the level meter. Fields `playPending`, `lagFrames`, `lastFPSCheckTime`, `lastFPSCheckCount`, `lastEstimatedFPS`, `lagNoticePending`, `lagNoticeRunnable` and `lagFeedbackConfig` show that it measures delivered frame rate and may show the "Experiencing Preview Lag?" notice once (preferences `showedLagNotice`, `showedLagNoticeDate`) (**Inferred**).

### 7.3 Composition and frame clock

**Composition instruction.** `C3027Pl(sceneHolderState, generationId, editMode, spoidEnv, editingSerial)` ("SceneCompositionInstruction"). `AbstractC3030aC.O(sceneHolder, generationId)` snapshots the holder's scene, selection, edit mode, `UserPreviewMode` and edit category (`AbstractC3030aC.java:282`). The player holds it in a `MutableStateFlow` and replaces it on every `SceneHolder` change (`piY`, `:1693`). Each replacement also sets the previewer frame rate to `fphs / 100` (fps).

**Previewer construction** (`Sbr/AbstractC3021n.java`, **Confirmed**):

| Part | Value |
|---|---|
| Resource budget | `Fw3.Dsr(memory = 256 000 000 bytes, videoDecoders = 3)` |
| Audio output | 2 channels, 48 000 Hz, 16-bit PCM (`as.CN3(channelCount 2, sampleRate 48000)`) |
| Default frame rate | 30 (`AbstractC7104z.n(30)`) until the scene's rate is applied |
| Compositor | `fuX.C18332fuX`: for a requested time, frame = `frameNumberFromPTSNanos(min(t, totalTime·10^6), fphs)`; then render that frame (`fuX.java:485-525`) |
| Resource provider | `p108Kp.Dsr` (surface textures for video), with media assets mapped per element by `p108Kp.I28.xMQ` (video asset per `fillVideo`, audio asset per audio element; "Null audio asset for scene element ...") |
| Logger | `p108Kp.C1947w6` ("Fellini [tag] message") |

**Frame clock** (`Bn1/Dsr.java`, **Confirmed**). A ticker built on `Choreographer`:

- `n(true)` posts a `FrameCallback` that, on each vsync, emits `Indication(time = vsyncNanos, isLastFrame = false)` into a channel and re-posts itself.
- `n(false)` stops re-posting and posts one last callback that emits `Indication(time, isLastFrame = true)`.
- `t(isLast)` emits one indication at `System.nanoTime()` when not running (used for single-frame refresh after a seek).
- The default system time provider is `System.nanoTime()`.

The previewer combines the ticker's indications with the surface state (`TFv.fuX.ty(ticker.flow, surface.flow, ...)`, `C0113z.java:1532`) and, for each indication, asks the audio player for the **current composition time** and renders that time.

**Audio is the master clock** (`Bn1/C0237w6.java`, `p010B7/AbstractC0101eO.java`, `p010B7/C0095Xo.java`, **Confirmed**):

- The audio player state is `Idle` (`I28`), `Playing(timestamp)` (`CN3`) or `Stopped(timestamp)` (`Dsr`).
- `CompositionTimestamp(systemTime, compositionTime, minCompositionTime, maxCompositionTime)`.
- Current position `xMQ()`: `compositionTime + max(0, now - systemTime)`, coerced into `[min, max]` (`compositionTimeFor`). When stopped and the max is reached, the stored position is returned.
- `isPlaying` is true in `Playing`, and in `Stopped` until the computed time reaches the max.
- `playUntil(end)` (`C0113z.java:1630-1660`): `remaining = end - audio.position`. If positive and audio is not playing, stop the ticker, start audio for `remaining` (`l3D.J2(duration)`, which runs on the "AudioPlayerThread" single-thread dispatcher), emit one indication, then start the ticker.
- `seek(t)` (`C0113z.java:1780-1790`): clamp `t` into the composition range. If the clamp moved it by 1 or more units, log `IncorrectSeekTime` (also `TimeRangeDeviation`). Then set the time.

Because video frames are chosen from the same timestamp the audio player advances, picture and sound stay locked: video never runs its own clock, it samples the audio clock once per vsync. If rendering is slow, frames are dropped (the next vsync renders a later time) rather than slowing audio. **Inferred** from the structure; the exact anchoring of `systemTime` to the `AudioTrack` head position (`C0235j.java:96` reads `getPlaybackHeadPosition`) is not fully traced.

**AudioTrack** (`Bn1/I28.java:100-145`, **Confirmed**): `AudioTrack.Builder` with `ENCODING_PCM_16BIT`, the stream's sample rate, channel mask MONO (4) or STEREO (12) (other counts are rejected), streaming transfer mode, buffer size `5 × getMinBufferSize`. Errors include "Underruns are prohibited", and states Started, Paused, Stopped, Flushed, Released. The tag `FELLINI_AUDIO_TRACK` is used for logging. The audio graph that mixes element audio is `p048F6` / `p010B7.C0089C` ("audioProcessingPipeline"); mixing and resampling are in [19](19-media-decode-and-audio.md).

### 7.4 Render step and adaptive preview resolution (`fuX.xg`, `:1703-1806`, **Confirmed**)

For each render request (frame `i2`, instruction, media map), on the GL thread:

1. `adjustDivisor()` (`z`, `:1808`): keep a running average of render time in ms (`KN`). If it is above **45 ms** after more than 3 renders and the divisor is below 3, increase the divisor and halve the average. If it is below **25 ms** after more than 3 renders and the divisor is above 1, decrease it and double the average.
2. Divisor in use `d`: 1 if the frame has a drawing in progress (`SceneKt.checkDrawingAtTime(scene, frame)`) or if none of these holds: edit mode is `editmode_hidden_selection`, the timeline drag state (`nCS.C16050j`) is `SCROLL` (2), the player is playing. Otherwise `d` is the adaptive divisor (1..3). So resolution only drops **while playing or scrubbing**.
3. `lowQualityPreview` preference halves the cap (`i7 = 2`).
4. Output size: `surfaceSize / d`. In pan-and-zoom mode (`UserPreviewMode.panAndZoomMode`) the size is also capped at `sceneFitSize / lowQuality / previewScale`.
5. Visible scene rectangle: letterbox the scene into the surface, scale around the centre by `1 / previewScale`, offset by the preview pan.
6. If the output is smaller than the surface, render into an offscreen texture (`RGB_888`, `GL_NEAREST` in pan-and-zoom mode, else `GL_LINEAR`) and blit it up to the surface.
7. `SceneRenderingKt.renderWithGpu(..., renderMode = PLAY if playing else PAUSE, selection, editingSerial, editMode, spoidEnv, ...)` ([16](16-rendering-pipeline.md)).
8. Pixel grid (`UserPreviewMode` "showPixels"): when zoomed enough, draw a grid whose alpha is `smoothstep(0.11, 0.092, sceneUnitsPerPixel / gridSpacing)`, contrasting with the background.
9. Selection overlay pass (handles, guides) when edit mode is not `hidden_selection` and something is selected or hinted.
10. Swap buffers. Update frame statistics: last render time and an exponential average `(25·new + 75·old)/100` (constants de-obfuscated from the mod's XOR constants).

On `OpenGLOutOfMemoryException` (`Mx`, `:1588`): increment `oomCount`, log a memory snapshot event at most every 30 ms of uptime, wait for pending GL work, trim the texture cache and `ImageCacheKt.trimImageCacheMemory(true)`.

**Texture cache tiers** (`fuX.C3038w6.rl`, `:1480-1530`, **Confirmed**). Sized by device total RAM:

| Total RAM | 1920×1080 RGB888 budget (bytes) | 640×360 RGB565 | 320×180 RGB565 | 160×90 RGB565 |
|---|---|---|---|---|
| > 4 GiB | 37 324 800 | 41 943 040 | 26 214 400 | 26 214 400 |
| > 3 GiB | 33 177 600 | 31 457 280 | 15 728 640 | 15 728 640 |
| > 2 GiB | 24 883 200 | 20 971 520 | 10 485 760 | 10 485 760 |
| > 1.5 GiB | 20 736 000 | 15 728 640 | 8 388 608 | 8 388 608 |
| > 1 GiB | 16 588 800 | 8 388 608 | 4 194 304 | 4 194 304 |
| > 512 MiB | 12 441 600 | 5 242 880 | 3 145 728 | 3 145 728 |
| otherwise | 10 368 000 | 5 242 880 | 3 145 728 | 3 145 728 |

(The full-HD budget is 5 to 18 frames of 1920×1080×3 bytes.)

### 7.5 Preview viewport gestures (`p482yc/Kk1.java`, `nKE.java`, **Confirmed**)

`UserPreviewMode` (`nKE`) fields: `previewScale` (1), `previewPan`, `prevPreviewScale`, `prevPreviewPan`, `panAndZoomMode`, `showGrid`, `showPixels`, `gridSpacing` (40), `cameraPreviewScale`, `cameraPreviewPan`, `prevCameraPreviewScale`, `prevCameraPreviewPan`, `cameraPreview`, `hideEffects`, `selectedLayerMode` (`NORMAL`, `SOLO`, `REDUCED_OPACITY`). The play-bar and viewmode buttons (`buttonPixelMode`, `buttonGridMode`, `buttonSoloMode`, `buttonCameraMode`, `buttonCanvasZoomMode`) toggle them.

`Kk1.WPU(event)` handles preview touches when nothing is selected or pan-and-zoom mode is on:

- Two-finger drag beyond 2× touch slop pans (`previewPan += Δ / scale`). After 150 ms of panning, a synthetic cancel is sent to the pinch detector so pan and pinch do not fight.
- Pinch scales around the focus point; the whole pinch is one undo batch (`AbstractC1305C.m4614Uo`).
- Two-finger double tap: if at identity, restore the previous zoom; otherwise reset to scale 1 and pan 0. Logged as `preview_zoom_two_finger_double_tap` with `type = restore | reset`.

## 8. Threading model

| Thread or dispatcher | Owner | Work |
|---|---|---|
| Main (UI) | Android | Timeline layout, drawing and gestures; `SceneHolder` updates; ScenePlayer callbacks are delivered here (**Inferred**); `Choreographer` frame callbacks |
| ScenePlayer coroutine scope | `fuX.qie` (`AbstractC1073Lu.n(EmptyCoroutineContext)`) | Collects SceneHolder and previewer flows; `C3036j` on `Dispatchers.Default`-like `C1083OU.t()`, others on its `p0N` (Main.immediate, **Inferred**) |
| GL context thread | `p340fX.AbstractC14449w6.n(context, tag, false)` | One EGL context per player. `execute { }` runs `renderWithGpu`, texture cache trim, cache clear, swap buffers |
| AudioPlayerThread | `Bn1.C0237w6` ("AudioPlayerThread", "SingleThreadDispatcher") | Pulls mixed audio fragments and writes them to `AudioTrack` |
| Decoder threads | Fellini video decoders (max 3), surface textures from `p108Kp.Dsr` | Video decode for preview ([19](19-media-decode-and-audio.md)) |
| `naxyasync` workers | `mediacore/naxyasync/AbstractC8273o.java` | Generic single-thread worker: a `LinkedBlockingQueue` of actions, `doWork()` loop with a default 1 ms sleep, `allowSleepFor/Until/UntilCommand`, `cancelSleep`, `runInWorker`, `stopWorkerThread(Sync)`. Thread name `Worker:<class>`. Subclasses: `SceneThumbnailMaker` and `p484z/YzO` |
| Thumbnail loaders | `ThumbnailView` / `AudioThumbnailView` async fetches | Results posted back with `postInvalidateOnAnimation` |

Global mutable state shared across threads: `nCS.C16050j` (timeline drag state, read on the GL thread), `AbstractC3028QJ` render statistics (volatile longs), `C7987j.oomCount`.

## Rebuild notes

- Keep times as integer ms and quantise every timeline edit to frames with the same helpers as [06 §2.1](06-keyframes-easing-animators.md#21-timekt-pairip-scenetimektjava7-52). Move: `roundToFrameStartTime`; keyframes: `roundToFrame` within `[0, 1]`; minimum clip length one frame.
- Model each layer as four timeline cells (background, bar, header, grip) or an equivalent custom layout. Top row = last element.
- Preserve the gesture contract: long press at 95% of the system timeout to lift a clip or start multi-select, 25% for trims in the single-element view, 90% for keyframe drags; HUD with absolute and delta time codes; edge auto-scroll; whole-group moves as one undo step; trims that keep keyframes at their absolute times; edge drags in speed mode scale the speed map instead.
- A modern rebuild can use a Compose `Canvas` for the timeline and keep the data flow: `SceneHolder` state → immutable snapshot → drawing, gestures → `update(element.copy(...))`.
- Use the audio output as the master clock and sample it once per vsync for video. Drop frames, never stretch audio. A small "previewer" actor with a request queue (`SetTime`, `PlayUntil`, `UpdateComposition`, `UpdateFrameRate`) keeps the control logic simple.
- Implement adaptive preview resolution with the same thresholds (45 ms up, 25 ms down, divisor 1..3, only while playing or scrubbing, never while drawing) and the low-quality toggle.
- Size GPU caches by device RAM as in §7.4.
- Canvas snapping: use the 25-unit sticky snap map and size-match guides; draw red guides with width independent of zoom.

## Open questions

- Exact `TimelineLayoutManager` maths: zoom limits, `pixelsPerSecond` formula, tick level selection, how the playhead and scroll relate at the start and end, bookmark hit testing, and whether clip edges snap to the playhead (all PairIP).
- Signature and semantics of the timeline `onClickListener: Function5`.
- How `EditActivity` applies reorders, multi-trim and extend, skip-back and skip-forward targets, and the lag-notice thresholds.
- How the audio `CompositionTimestamp.systemTime` is anchored to `AudioTrack` playback head progress and latency.
- `cBL.C7276j` option object passed to the player.
- `AudioThumbnailView` chunking constants (hidden by the mod's integer obfuscation).
