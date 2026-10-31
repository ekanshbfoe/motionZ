import 'dart:convert';

import 'dart:typed_data';

import '../../src/rust/api/compose.dart' as rust_compose;
import '../../src/rust/api/effects.dart' as rust_fx;
import '../../src/rust/api/export.dart' as rust_export;
import '../../src/rust/api/fonts.dart' as rust_fonts;
import '../../src/rust/api/project.dart' as rust;
import '../../src/rust/api/script.dart' as rust_script;
import '../../src/rust/api/style.dart' as rust_style;

export '../../src/rust/api/fonts.dart' show FontFamily;
export '../../src/rust/api/project.dart'
    show
        ElementInfo,
        ElementProps,
        KeyframeEasing,
        GroupInfo,
        ProjectInfo,
        ProjectView,
        ShapeHandleInfo,
        StarterInfo;
export '../../src/rust/api/style.dart' show FontNeed, ShapeInfo, ShapeParamInfo;

/// Everything the home screen and editor ask of the engine. The real implementation calls Rust;
/// widget tests use a fake.
abstract interface class EditorBackend {
  Future<List<rust.ProjectInfo>> list();

  /// Starter projects for the home screen, and creating one.
  List<rust.StarterInfo> starters();
  Future<String> createStarter(String starterId);

  /// `.mzp` packages: a project with its media, to share or to import as a new project.
  Future<void> exportPackage(String projectId, String outPath);
  Future<String> importPackage(String path);

  /// Your templates (ADR-0022): read a package into the library, copy a project into it, or
  /// start a new project from a template. Each returns the new document's id.
  Future<String> importTemplate(String path);
  Future<String> saveAsTemplate(String projectId);
  Future<String> useTemplate(String templateId);

  /// `kind` is `project` or `element` (ADR-0020).
  Future<String> create({
    required String title,
    required int width,
    required int height,
    required double fps,
    required int durationMs,
    required int backgroundRgba,
    String kind = 'project',
  });
  Future<void> delete(String id);

  /// The library's groups (ADR-0020).
  Future<List<rust.GroupInfo>> groups();
  Future<rust.GroupInfo> createGroup(String name);
  Future<void> renameGroup(String groupId, String name);

  /// Deletes a group; its projects become ungrouped.
  Future<void> deleteGroup(String groupId);

  /// Puts a project in a group, or takes it out with null.
  Future<void> assignGroup(String projectId, String? groupId);

  /// A PNG cover for the project's card, at most `maxSide` px; returns its path.
  Future<String> thumbnail(String projectId, int maxSide);
  Future<String> duplicate(String id, String title);
  Future<void> rename(String id, String title);

  Future<rust.ProjectView> open(String id);

  /// Saves and closes `id` if it is still the open project.
  Future<void> close(String id);
  Future<bool> save();

  Future<rust.ProjectView> addShape(String kind, int atMs);
  Future<rust.ProjectView> addText(String text, int atMs);

  /// Inserts a copy of an element project as one nested layer.
  Future<rust.ProjectView> insertElement(String elementId, int atMs);
  Future<rust.ProjectView> importMedia(String path, String name, int atMs);
  rust.ProjectView select(List<String> ids);
  Future<rust.ProjectView> delete_(List<String> ids);
  Future<rust.ProjectView> duplicate_(List<String> ids);
  Future<rust.ProjectView> move(
    List<String> ids,
    int deltaMs, {
    bool gesture = false,
  });
  Future<rust.ProjectView> trim(
    String id, {
    required bool start,
    required int atMs,
    bool gesture = false,
  });
  Future<rust.ProjectView> split(String id, int atMs);

  /// Moves a layer to `toIndex` in the bottom-to-top layer list.
  Future<rust.ProjectView> reorder(String id, int toIndex);
  Future<rust.ProjectView> renameLayer(String id, String name);
  Future<rust.ProjectView> setHidden(String id, bool hidden);
  Future<rust.ProjectView> setText(String id, String text);
  Future<rust.ProjectView> setProperty(
    String id,
    String name,
    List<double> values,
    int atMs, {
    bool animate = false,
    bool gesture = false,
  });
  Future<rust.ProjectView> keyframe(
    String id,
    String name,
    int atMs, {
    required bool add,
  });

  /// Moves every keyframe a layer has at `fromMs` to `toMs`; a `gesture` merges into one undo
  /// step until [endGesture].
  Future<rust.ProjectView> moveKeyframes(
    String id,
    int fromMs,
    int toMs, {
    bool gesture = false,
  });

  /// A clip's sound as `count` peaks (0..1); empty until its audio is decoded.
  Future<List<double>> clipWaveform(String id, int count);

  /// `count` RGBA8 frames (`width`×`height`) across a video clip, for the filmstrip.
  Future<List<Uint8List>> clipFilmstrip(
    String id,
    int count,
    int width,
    int height,
  );

  /// Layers copied as a clipboard document (JSON), for Paste or Save as element.
  Future<String> copyLayers(List<String> ids);

  /// Pastes clipboard layers on top at `atMs`, selecting them.
  Future<rust.ProjectView> pasteLayers(String clip, int atMs);

  /// Saves clipboard layers as a new element; returns its id.
  Future<String> createElement(String clip, String title);

  /// Project settings: canvas size, frame rate and background as one undo step; `reframe` is
  /// `fit`, `fill` or `keep` (how layers follow a change of frame).
  Future<rust.ProjectView> setCanvas({
    required int width,
    required int height,
    required double fps,
    required int backgroundRgba,
    required String reframe,
  });

  /// A property's keyframes on a layer, in time order, with the easing into each; with `fx`,
  /// those of that effect's parameter `name`.
  List<rust.KeyframeEasing> keyframes(String id, String name, {String? fx});

  /// Sets the easing (document JSON) into the keyframe at `atMs`, or into all of them; with
  /// `fx`, into that effect's parameter `name`.
  Future<rust.ProjectView> setEasing(
    String id,
    String name,
    int atMs,
    Map<String, Object?> easing, {
    String? fx,
    bool all = false,
    bool gesture = false,
  });

  /// An easing's curve at `n` points over 0..1, exactly as playback uses it.
  List<double> sampleEasing(Map<String, Object?> easing, int n);

  /// The easing played backwards.
  Map<String, Object?> reversedEasing(Map<String, Object?> easing);
  Future<rust.ProjectView> undo();
  Future<rust.ProjectView> redo();
  void endGesture();
  rust.ElementProps props(String id, int atMs);

  /// The layer's frame on the canvas (scene px, x/y pairs clockwise from top-left), or null.
  List<double>? outline(String id, double atMs);

  /// The dots that reshape shape layer `id` on the canvas (scene px); empty for other layers.
  List<rust.ShapeHandleInfo> shapeHandles(String id, double atMs);

  /// The value of shape parameter `param` with its dot dragged to scene point (`x`, `y`),
  /// before clamping to the parameter's range; null when there is no such dot.
  double? shapeHandleValue(
    String id,
    String param,
    double x,
    double y,
    double atMs,
  );

  /// The layer's style in document JSON (fill, stroke, decorations, font, geometry).
  Map<String, Object?> style(String id);
  Future<rust.ProjectView> setStyle(
    String id,
    Map<String, Object?> patch, {
    bool gesture = false,
  });
  List<rust_style.ShapeInfo> shapeLibrary();

  /// The shape picker's groups, in order.
  List<String> shapeGroups();

  /// Shape `id` in a `width × height` box centred on the origin, as flat drawing commands
  /// (see `shape_outline` in the engine). Empty for an unknown shape.
  List<double> shapeOutline(String id, double width, double height);
  Future<rust.ProjectView> addLibraryShape(String shapeId, int atMs);

  /// Turns shape layer `id` into shape `shapeId` (library id, `rectangle`, `rounded`,
  /// `ellipse`) the same size, keeping colours and animation.
  Future<rust.ProjectView> changeShape(String id, String shapeId);

  /// Turns shape layer `id` into a free path as it looks at `atMs`, to edit its points.
  Future<rust.ProjectView> shapeToPath(String id, double atMs);
  Future<rust.ProjectView> addDrawing(int atMs);

  /// Adds a pen-tool shape from document `Geometry` JSON (type `path`).
  Future<rust.ProjectView> addPath(Map<String, Object?> geometry, int atMs);
  Future<rust.ProjectView> addBrushStroke(
    String id,
    Map<String, Object?> stroke,
  );

  /// Imports a font file into the project; returns its family names.
  Future<List<String>> importFont(String path, String name);
  List<rust_fonts.FontFamily> fontFamilies();
  Future<List<String>> registerFontFile(String path, String source);
  List<rust_style.FontNeed> fontsNeeded();

  /// The effect library: `[{id, name, category}]`.
  List<Map<String, Object?>> effectsLibrary();

  /// The language effect text comes in (`es`, …); English when the engine has none.
  void setEffectLanguage(String lang);

  /// A layer's effect stack at `atMs` (parameters with values, ranges and keyframes).
  List<Map<String, Object?>> effectsOf(String id, int atMs);
  Future<rust.ProjectView> addEffect(String id, String effectId);
  Future<rust.ProjectView> removeEffect(String id, String fx);
  Future<rust.ProjectView> moveEffect(String id, String fx, int to);
  Future<rust.ProjectView> setEffectEnabled(String id, String fx, bool enabled);

  /// A copy of the effect right after it.
  Future<rust.ProjectView> duplicateEffect(String id, String fx);

  /// Only this effect on (again: all on).
  Future<rust.ProjectView> soloEffect(String id, String fx);

  /// Every setting back to its default.
  Future<rust.ProjectView> resetEffect(String id, String fx);

  /// The layer's effects `fx` (all when empty) as JSON for [pasteEffects].
  String copyEffects(String id, List<String> fx);

  /// Adds copied effects to each layer of `ids`.
  Future<rust.ProjectView> pasteEffects(List<String> ids, String json);

  /// `value` is `{type, v}` as the engine reads parameter values.
  Future<rust.ProjectView> setEffectParam(
    String id,
    String fx,
    String name,
    Map<String, Object?> value,
    int atMs, {
    bool animate = false,
    bool gesture = false,
  });
  Future<rust.ProjectView> effectKeyframe(
    String id,
    String fx,
    String name,
    int atMs, {
    required bool add,
  });

  /// Replaces effect `fx`'s settings with one of its presets (its view's `presets`).
  Future<rust.ProjectView> applyEffectPreset(
    String id,
    String fx,
    String preset,
  );
  Future<rust.ProjectView> setBlend(String id, String mode);
  Future<rust.ProjectView> setClip(String id, bool clip);
  Future<rust.ProjectView> addAdjustment(int atMs);

  /// Groups layers of one scene into a nested scene.
  Future<rust.ProjectView> group(List<String> ids);
  Future<rust.ProjectView> ungroup(String id);
  Future<rust.ProjectView> addCamera(int atMs);
  Future<rust.ProjectView> addNull(int atMs);

  /// Makes `id` follow `parent` (null detaches).
  Future<rust.ProjectView> setParent(String id, String? parent);

  /// Built-in motion: a settling shake, riding along a shape's outline, morphing into a
  /// library shape (null / zero strength turns each off).
  Future<rust.ProjectView> setShake(
    String id,
    double strength,
    double twist,
    double speed,
    double settle,
  );
  Future<rust.ProjectView> setFollow(
    String id,
    String? path, {
    bool orient = true,
  });
  Future<rust.ProjectView> morphInto(String id, String? shape);

  /// Imports a `.cube` colour table; returns its media id for a LUT parameter.
  Future<String> importLut(String path, String name);

  /// The effect on a sample image, top-down RGBA8.
  Future<Uint8List> effectThumbnail(String effectId, int width, int height);

  /// Expected size and time of an export (`options` as the engine reads them).
  rust_export.ExportEstimate exportEstimate(Map<String, Object?> options);

  /// Starts a background export of the open project; poll [exportStatus].
  void exportStart(Map<String, Object?> options, String outPath);
  rust_export.ExportStatus exportStatus();
  void exportCancel();

  /// The newest small copy of the frame being exported, if newer than `after` (its `seq`).
  rust_export.ExportPreview? exportPreview(int after);

  /// How tall live previews should be; 0 stops them (Turbo).
  void exportSetPreview(int maxHeight);

  /// Same project and options → same key (names the file, for reuse and resuming).
  String exportKey(Map<String, Object?> options);

  /// Expressions: computed values for a property or an effect parameter (empty removes).
  Future<rust.ProjectView> setExpression(String id, String prop, String source);
  String? expression(String id, String prop);
  Future<rust.ProjectView> setEffectExpression(
    String id,
    String fx,
    String name,
    String source,
  );

  /// Runs an expression once on `value`: the result, or the error message.
  (List<double>?, String?) checkExpression(String source, List<double> value);
}

/// The engine-backed implementation.
class EngineBackend implements EditorBackend {
  const EngineBackend();

  @override
  Future<List<rust.ProjectInfo>> list() => rust.projectsList();

  @override
  List<rust.StarterInfo> starters() => rust.projectsStarters();

  @override
  Future<String> createStarter(String starterId) =>
      rust.projectsCreateStarter(starterId: starterId);

  @override
  Future<void> exportPackage(String projectId, String outPath) =>
      rust.projectsExportPackage(projectId: projectId, outPath: outPath);

  @override
  Future<String> importPackage(String path) =>
      rust.projectsImportPackage(path: path);

  @override
  Future<String> importTemplate(String path) =>
      rust.templatesImport(path: path);

  @override
  Future<String> saveAsTemplate(String projectId) =>
      rust.templatesSaveProject(projectId: projectId);

  @override
  Future<String> useTemplate(String templateId) =>
      rust.templatesUse(templateId: templateId);

  @override
  Future<String> create({
    required String title,
    required int width,
    required int height,
    required double fps,
    required int durationMs,
    required int backgroundRgba,
    String kind = 'project',
  }) => rust.projectsCreate(
    title: title,
    width: width,
    height: height,
    fps: fps,
    durationMs: durationMs,
    backgroundRgba: backgroundRgba,
    kind: kind,
  );

  @override
  Future<void> delete(String id) => rust.projectsDelete(projectId: id);

  @override
  Future<List<rust.GroupInfo>> groups() => rust.libraryGroups();

  @override
  Future<rust.GroupInfo> createGroup(String name) =>
      rust.libraryCreateGroup(name: name);

  @override
  Future<void> renameGroup(String groupId, String name) =>
      rust.libraryRenameGroup(groupId: groupId, name: name);

  @override
  Future<void> deleteGroup(String groupId) =>
      rust.libraryDeleteGroup(groupId: groupId);

  @override
  Future<void> assignGroup(String projectId, String? groupId) =>
      rust.libraryAssignGroup(projectId: projectId, groupId: groupId);

  @override
  Future<String> thumbnail(String projectId, int maxSide) =>
      rust.projectThumbnail(projectId: projectId, maxSide: maxSide);

  @override
  Future<String> duplicate(String id, String title) =>
      rust.projectsDuplicate(projectId: id, title: title);

  @override
  Future<void> rename(String id, String title) =>
      rust.projectsRename(projectId: id, title: title);

  @override
  Future<rust.ProjectView> open(String id) =>
      rust.projectOpen(projectId: id, undoBudgetMb: 64);

  @override
  Future<void> close(String id) => rust.projectCloseIfOpen(projectId: id);

  @override
  Future<bool> save() => rust.projectSave();

  @override
  Future<rust.ProjectView> addShape(String kind, int atMs) =>
      rust.editAddShape(kind: kind, atMs: atMs);

  @override
  Future<rust.ProjectView> addText(String text, int atMs) =>
      rust.editAddText(text: text, atMs: atMs);

  @override
  Future<rust.ProjectView> insertElement(String elementId, int atMs) =>
      rust.editInsertElement(elementId: elementId, atMs: atMs);

  @override
  Future<rust.ProjectView> importMedia(String path, String name, int atMs) =>
      rust.editImportMedia(path: path, name: name, atMs: atMs);

  @override
  rust.ProjectView select(List<String> ids) => rust.editSelect(elementIds: ids);

  @override
  Future<rust.ProjectView> delete_(List<String> ids) =>
      rust.editDelete(elementIds: ids);

  @override
  Future<rust.ProjectView> duplicate_(List<String> ids) =>
      rust.editDuplicate(elementIds: ids);

  @override
  Future<rust.ProjectView> move(
    List<String> ids,
    int deltaMs, {
    bool gesture = false,
  }) => rust.editMove(elementIds: ids, deltaMs: deltaMs, gesture: gesture);

  @override
  Future<rust.ProjectView> trim(
    String id, {
    required bool start,
    required int atMs,
    bool gesture = false,
  }) =>
      rust.editTrim(elementId: id, start: start, atMs: atMs, gesture: gesture);

  @override
  Future<rust.ProjectView> split(String id, int atMs) =>
      rust.editSplit(elementId: id, atMs: atMs);

  @override
  Future<rust.ProjectView> reorder(String id, int toIndex) =>
      rust.editReorder(elementId: id, toIndex: toIndex);

  @override
  Future<rust.ProjectView> renameLayer(String id, String name) =>
      rust.editRename(elementId: id, name: name);

  @override
  Future<rust.ProjectView> setHidden(String id, bool hidden) =>
      rust.editSetHidden(elementId: id, hidden: hidden);

  @override
  Future<rust.ProjectView> setText(String id, String text) =>
      rust.editSetText(elementId: id, text: text);

  @override
  Future<rust.ProjectView> setProperty(
    String id,
    String name,
    List<double> values,
    int atMs, {
    bool animate = false,
    bool gesture = false,
  }) => rust.editSetProperty(
    elementId: id,
    name: name,
    values: values,
    atMs: atMs,
    animate: animate,
    gesture: gesture,
  );

  @override
  Future<rust.ProjectView> keyframe(
    String id,
    String name,
    int atMs, {
    required bool add,
  }) => rust.editKeyframe(elementId: id, name: name, atMs: atMs, add: add);

  @override
  Future<rust.ProjectView> moveKeyframes(
    String id,
    int fromMs,
    int toMs, {
    bool gesture = false,
  }) => rust.editMoveKeyframes(
    elementId: id,
    fromMs: fromMs,
    toMs: toMs,
    gesture: gesture,
  );

  @override
  Future<List<double>> clipWaveform(String id, int count) async =>
      (await rust.clipWaveform(elementId: id, count: count)).toList();

  @override
  Future<List<Uint8List>> clipFilmstrip(
    String id,
    int count,
    int width,
    int height,
  ) => rust.clipFilmstrip(
    elementId: id,
    count: count,
    width: width,
    height: height,
  );

  @override
  Future<String> copyLayers(List<String> ids) =>
      rust.editCopyLayers(elementIds: ids);

  @override
  Future<rust.ProjectView> pasteLayers(String clip, int atMs) =>
      rust.editPasteLayers(clipJson: clip, atMs: atMs);

  @override
  Future<String> createElement(String clip, String title) =>
      rust.projectsCreateElement(clipJson: clip, title: title);

  @override
  Future<rust.ProjectView> setCanvas({
    required int width,
    required int height,
    required double fps,
    required int backgroundRgba,
    required String reframe,
  }) => rust.editSetCanvas(
    width: width,
    height: height,
    fps: fps,
    backgroundRgba: backgroundRgba,
    reframe: reframe,
  );

  @override
  List<rust.KeyframeEasing> keyframes(String id, String name, {String? fx}) =>
      fx == null
      ? rust.editKeyframes(elementId: id, name: name)
      : rust_fx.editEffectKeyframes(
          elementId: id,
          effectInstance: fx,
          name: name,
        );

  @override
  Future<rust.ProjectView> setEasing(
    String id,
    String name,
    int atMs,
    Map<String, Object?> easing, {
    String? fx,
    bool all = false,
    bool gesture = false,
  }) => fx != null
      ? rust_fx.editSetEffectEasing(
          elementId: id,
          effectInstance: fx,
          name: name,
          atMs: atMs,
          easingJson: jsonEncode(easing),
          all: all,
          gesture: gesture,
        )
      : rust.editSetEasing(
          elementId: id,
          name: name,
          atMs: atMs,
          easingJson: jsonEncode(easing),
          all: all,
          gesture: gesture,
        );

  @override
  List<double> sampleEasing(Map<String, Object?> easing, int n) =>
      rust.easingSample(easingJson: jsonEncode(easing), n: n);

  @override
  Map<String, Object?> reversedEasing(Map<String, Object?> easing) =>
      (jsonDecode(rust.easingReversed(easingJson: jsonEncode(easing))) as Map)
          .cast<String, Object?>();

  @override
  Future<rust.ProjectView> undo() => rust.editUndo();

  @override
  Future<rust.ProjectView> redo() => rust.editRedo();

  @override
  void endGesture() => rust.editEndGesture();

  @override
  rust.ElementProps props(String id, int atMs) =>
      rust.projectElementProps(elementId: id, atMs: atMs);

  @override
  List<double>? outline(String id, double atMs) =>
      rust.projectElementOutline(elementId: id, atMs: atMs)?.toList();

  @override
  List<rust.ShapeHandleInfo> shapeHandles(String id, double atMs) =>
      rust.projectShapeHandles(elementId: id, atMs: atMs);

  @override
  double? shapeHandleValue(
    String id,
    String param,
    double x,
    double y,
    double atMs,
  ) => rust.projectShapeHandleValue(
    elementId: id,
    param: param,
    x: x,
    y: y,
    atMs: atMs,
  );

  @override
  Map<String, Object?> style(String id) =>
      jsonDecode(rust_style.projectElementStyle(elementId: id))
          as Map<String, Object?>;

  @override
  Future<rust.ProjectView> setStyle(
    String id,
    Map<String, Object?> patch, {
    bool gesture = false,
  }) => rust_style.editSetStyle(
    elementId: id,
    patchJson: jsonEncode(patch),
    gesture: gesture,
  );

  @override
  List<rust_style.ShapeInfo> shapeLibrary() => rust_style.shapesLibrary();

  @override
  List<String> shapeGroups() => rust_style.shapesGroups();

  @override
  List<double> shapeOutline(String id, double width, double height) =>
      rust_style.shapeOutline(shapeId: id, width: width, height: height);

  @override
  Future<rust.ProjectView> changeShape(String id, String shapeId) =>
      rust_style.editChangeShape(elementId: id, shapeId: shapeId);

  @override
  Future<rust.ProjectView> shapeToPath(String id, double atMs) =>
      rust_style.editShapeToPath(elementId: id, atMs: atMs);

  @override
  Future<rust.ProjectView> addLibraryShape(String shapeId, int atMs) =>
      rust_style.editAddLibraryShape(shapeId: shapeId, atMs: atMs);

  @override
  Future<rust.ProjectView> addDrawing(int atMs) =>
      rust_style.editAddDrawing(atMs: atMs);

  @override
  Future<rust.ProjectView> addPath(Map<String, Object?> geometry, int atMs) =>
      rust_style.editAddPath(geometryJson: jsonEncode(geometry), atMs: atMs);

  @override
  Future<rust.ProjectView> addBrushStroke(
    String id,
    Map<String, Object?> stroke,
  ) => rust_style.editAddBrushStroke(
    elementId: id,
    strokeJson: jsonEncode(stroke),
  );

  @override
  Future<List<String>> importFont(String path, String name) =>
      rust_style.editImportFont(path: path, name: name);

  @override
  List<rust_fonts.FontFamily> fontFamilies() => rust_fonts.fontsFamilies();

  @override
  Future<List<String>> registerFontFile(String path, String source) =>
      rust_fonts.fontsRegisterFile(path: path, sourceKind: source);

  @override
  List<rust_style.FontNeed> fontsNeeded() => rust_style.projectFontsNeeded();

  static List<Map<String, Object?>> _list(String json) =>
      (jsonDecode(json) as List).cast<Map<String, Object?>>();

  @override
  List<Map<String, Object?>> effectsLibrary() =>
      _list(rust_fx.effectsLibrary());

  @override
  void setEffectLanguage(String lang) => rust_fx.setEffectLanguage(lang: lang);

  @override
  List<Map<String, Object?>> effectsOf(String id, int atMs) =>
      _list(rust_fx.projectElementEffects(elementId: id, atMs: atMs));

  @override
  Future<rust.ProjectView> addEffect(String id, String effectId) =>
      rust_fx.editAddEffect(elementId: id, effectId: effectId);

  @override
  Future<rust.ProjectView> removeEffect(String id, String fx) =>
      rust_fx.editRemoveEffect(elementId: id, effectInstance: fx);

  @override
  Future<rust.ProjectView> moveEffect(String id, String fx, int to) =>
      rust_fx.editMoveEffect(elementId: id, effectInstance: fx, to: to);

  @override
  Future<rust.ProjectView> duplicateEffect(String id, String fx) =>
      rust_fx.editDuplicateEffect(elementId: id, effectInstance: fx);

  @override
  Future<rust.ProjectView> soloEffect(String id, String fx) =>
      rust_fx.editSoloEffect(elementId: id, effectInstance: fx);

  @override
  Future<rust.ProjectView> resetEffect(String id, String fx) =>
      rust_fx.editResetEffect(elementId: id, effectInstance: fx);

  @override
  String copyEffects(String id, List<String> fx) =>
      rust_fx.projectCopyEffects(elementId: id, effectInstances: fx);

  @override
  Future<rust.ProjectView> pasteEffects(List<String> ids, String json) =>
      rust_fx.editPasteEffects(elementIds: ids, effectsJson: json);

  @override
  Future<rust.ProjectView> setEffectEnabled(
    String id,
    String fx,
    bool enabled,
  ) => rust_fx.editSetEffectEnabled(
    elementId: id,
    effectInstance: fx,
    enabled: enabled,
  );

  @override
  Future<rust.ProjectView> setEffectParam(
    String id,
    String fx,
    String name,
    Map<String, Object?> value,
    int atMs, {
    bool animate = false,
    bool gesture = false,
  }) => rust_fx.editSetEffectParam(
    elementId: id,
    effectInstance: fx,
    name: name,
    valueJson: jsonEncode(value),
    atMs: atMs,
    animate: animate,
    gesture: gesture,
  );

  @override
  Future<rust.ProjectView> effectKeyframe(
    String id,
    String fx,
    String name,
    int atMs, {
    required bool add,
  }) => rust_fx.editEffectKeyframe(
    elementId: id,
    effectInstance: fx,
    name: name,
    atMs: atMs,
    add: add,
  );

  @override
  Future<rust.ProjectView> applyEffectPreset(
    String id,
    String fx,
    String preset,
  ) => rust_fx.editApplyEffectPreset(
    elementId: id,
    effectInstance: fx,
    preset: preset,
  );

  @override
  Future<rust.ProjectView> setBlend(String id, String mode) =>
      rust_fx.editSetBlend(elementId: id, mode: mode);

  @override
  Future<rust.ProjectView> setClip(String id, bool clip) =>
      rust_fx.editSetClip(elementId: id, clip: clip);

  @override
  Future<rust.ProjectView> addAdjustment(int atMs) =>
      rust_fx.editAddAdjustment(atMs: atMs);

  @override
  Future<rust.ProjectView> group(List<String> ids) =>
      rust_compose.editGroup(elementIds: ids);

  @override
  Future<rust.ProjectView> ungroup(String id) =>
      rust_compose.editUngroup(elementId: id);

  @override
  Future<rust.ProjectView> addCamera(int atMs) =>
      rust_compose.editAddCamera(atMs: atMs);

  @override
  Future<rust.ProjectView> addNull(int atMs) =>
      rust_compose.editAddNull(atMs: atMs);

  @override
  Future<rust.ProjectView> setParent(String id, String? parent) =>
      rust_compose.editSetParent(elementId: id, parentId: parent ?? '');

  @override
  Future<rust.ProjectView> setShake(
    String id,
    double strength,
    double twist,
    double speed,
    double settle,
  ) => rust_compose.editSetShake(
    elementId: id,
    strength: strength,
    twist: twist,
    speed: speed,
    settle: settle,
  );

  @override
  Future<rust.ProjectView> setFollow(
    String id,
    String? path, {
    bool orient = true,
  }) => rust_compose.editSetFollow(
    elementId: id,
    pathId: path ?? '',
    orient: orient,
  );

  @override
  Future<rust.ProjectView> morphInto(String id, String? shape) =>
      rust_compose.editMorphInto(elementId: id, shapeId: shape ?? '');

  @override
  Future<String> importLut(String path, String name) =>
      rust_fx.editImportLut(path: path, name: name);

  @override
  Future<Uint8List> effectThumbnail(String effectId, int width, int height) =>
      rust_fx.effectThumbnail(effectId: effectId, width: width, height: height);

  @override
  rust_export.ExportEstimate exportEstimate(Map<String, Object?> options) =>
      rust_export.exportEstimate(optionsJson: jsonEncode(options));

  @override
  void exportStart(Map<String, Object?> options, String outPath) => rust_export
      .exportStart(optionsJson: jsonEncode(options), outPath: outPath);

  @override
  rust_export.ExportStatus exportStatus() => rust_export.exportStatus();

  @override
  void exportCancel() => rust_export.exportCancel();

  @override
  rust_export.ExportPreview? exportPreview(int after) =>
      rust_export.exportPreview(after: after);

  @override
  void exportSetPreview(int maxHeight) =>
      rust_export.exportSetPreview(maxHeight: maxHeight);

  @override
  String exportKey(Map<String, Object?> options) =>
      rust_export.exportKey(optionsJson: jsonEncode(options));

  @override
  Future<rust.ProjectView> setExpression(
    String id,
    String prop,
    String source,
  ) => rust_script.editSetExpression(
    elementId: id,
    propertyName: prop,
    sourceCode: source,
  );

  @override
  String? expression(String id, String prop) =>
      rust_script.projectExpression(elementId: id, propertyName: prop);

  @override
  Future<rust.ProjectView> setEffectExpression(
    String id,
    String fx,
    String name,
    String source,
  ) => rust_script.editSetEffectExpression(
    elementId: id,
    effectInstance: fx,
    name: name,
    sourceCode: source,
  );

  @override
  (List<double>?, String?) checkExpression(String source, List<double> value) {
    try {
      return (
        rust_script
            .scriptCheck(sourceCode: source, value: Float64List.fromList(value))
            .toList(),
        null,
      );
    } catch (e) {
      return (null, e is String ? e : '$e');
    }
  }
}
