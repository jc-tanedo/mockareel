import 'dart:async';
import 'dart:math';
import '../model/project.dart';

/// Owns the editable project and tracks which revision has reached storage.
class EditorSession {
  final Future<void> Function(ReelProject) saveProject;
  final void Function() onChanged;
  final void Function() onSaveError;
  final Future<void> Function()? beforeSave;
  ReelProject _project;
  Timer? _autosave;
  int _revision = 0;
  bool _dirty = false, _disposed = false;
  bool _saveFailed = false;
  int selected = 0;

  EditorSession({
    required ReelProject project,
    required this.saveProject,
    required this.onChanged,
    required this.onSaveError,
    this.beforeSave,
  }) : _project = project;

  ReelProject get project => _project;
  bool get dirty => _dirty;
  bool get saveFailed => _saveFailed;

  void open(ReelProject project) {
    _autosave?.cancel();
    _revision++;
    _project = project;
    selected = 0;
    _dirty = false;
    _saveFailed = false;
  }

  bool moveClip(int index, int delta) {
    final next = index + delta;
    if (next < 0 || next >= project.clips.length) return false;
    final clip = project.clips.removeAt(index);
    project.clips.insert(next, clip);
    selected = next;
    return true;
  }

  ReelClip removeClip(int index) {
    final clip = project.clips.removeAt(index);
    selected = min(index, max(0, project.clips.length - 1));
    return clip;
  }

  void markDirty() {
    if (_disposed) return;
    _revision++;
    _dirty = true;
    _autosave?.cancel();
    _autosave = Timer(const Duration(milliseconds: 700), save);
    onChanged();
  }

  Future<bool> save() async {
    if (_disposed) return false;
    _autosave?.cancel();
    final project = _project;
    try {
      if (beforeSave case final prepare?) await prepare();
      if (_disposed || !identical(project, _project)) return false;
      _autosave?.cancel();
      final revision = _revision;
      await saveProject(project);
      if (_disposed || revision != _revision) return false;
      _dirty = false;
      _saveFailed = false;
      onChanged();
      return true;
    } catch (_) {
      if (!_disposed && identical(project, _project)) {
        _dirty = true;
        _saveFailed = true;
        onChanged();
        onSaveError();
      }
      return false;
    }
  }

  void dispose() {
    _disposed = true;
    _autosave?.cancel();
  }
}
