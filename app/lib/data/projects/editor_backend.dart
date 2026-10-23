import '../../src/rust/api/project.dart' as rust;

export '../../src/rust/api/project.dart'
    show ElementInfo, ElementProps, ProjectInfo, ProjectView;

/// Everything the home screen and editor ask of the engine. The real implementation calls Rust;
/// widget tests use a fake.
abstract interface class EditorBackend {
  Future<List<rust.ProjectInfo>> list();
  Future<String> create({
    required String title,
    required int width,
    required int height,
    required double fps,
    required int durationMs,
    required int backgroundRgba,
  });
  Future<void> delete(String id);
  Future<String> duplicate(String id, String title);
  Future<void> rename(String id, String title);

  Future<rust.ProjectView> open(String id);
  Future<void> close();
  Future<bool> save();

  Future<rust.ProjectView> addShape(String kind, int atMs);
  Future<rust.ProjectView> addText(String text, int atMs);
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
  Future<rust.ProjectView> undo();
  Future<rust.ProjectView> redo();
  void endGesture();
  rust.ElementProps props(String id, int atMs);
}

/// The engine-backed implementation.
class EngineBackend implements EditorBackend {
  const EngineBackend();

  @override
  Future<List<rust.ProjectInfo>> list() => rust.projectsList();

  @override
  Future<String> create({
    required String title,
    required int width,
    required int height,
    required double fps,
    required int durationMs,
    required int backgroundRgba,
  }) => rust.projectsCreate(
    title: title,
    width: width,
    height: height,
    fps: fps,
    durationMs: durationMs,
    backgroundRgba: backgroundRgba,
  );

  @override
  Future<void> delete(String id) => rust.projectsDelete(projectId: id);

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
  Future<void> close() => rust.projectClose();

  @override
  Future<bool> save() => rust.projectSave();

  @override
  Future<rust.ProjectView> addShape(String kind, int atMs) =>
      rust.editAddShape(kind: kind, atMs: atMs);

  @override
  Future<rust.ProjectView> addText(String text, int atMs) =>
      rust.editAddText(text: text, atMs: atMs);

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
  Future<rust.ProjectView> undo() => rust.editUndo();

  @override
  Future<rust.ProjectView> redo() => rust.editRedo();

  @override
  void endGesture() => rust.editEndGesture();

  @override
  rust.ElementProps props(String id, int atMs) =>
      rust.projectElementProps(elementId: id, atMs: atMs);
}
