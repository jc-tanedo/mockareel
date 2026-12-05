import 'dart:async';
import 'dart:io';
import '../model/export_phase.dart';
import '../model/ids.dart';
import 'export_background_session.dart';

/// Coordinates one editor's export from preparation through result display.
class ExportRunner {
  final void Function() onChanged;
  final Future<void> Function() cancelNative;
  final _session = ExportBackgroundSession();
  bool _running = false, _cancelled = false, _detached = false;
  String _status = '';
  double? _progress;
  double _position = 0;
  ExportPhase _phase = ExportPhase.preparing;
  Future<void>? _nativeCancellation;

  ExportRunner({required this.onChanged, required this.cancelNative});

  bool get running => _running;
  bool get cancelled => _cancelled;
  String get status => _status;
  double? get progress => _progress;
  double get position => _position;
  ExportPhase get phase => _phase;

  Future<void> run<T>({
    required String title,
    required String initialStatus,
    required Future<bool> Function() prepare,
    required Future<T> Function() export,
    void Function()? onNotificationsDisabled,
    Future<void> Function(T)? onComplete,
  }) async {
    if (_running || _detached) return;
    _running = true;
    _cancelled = false;
    _status = initialStatus;
    _progress = null;
    _position = 0;
    _phase = ExportPhase.preparing;
    _notify();
    try {
      if (await _session.start(title) == false && !_cancelled) {
        onNotificationsDisabled?.call();
      }
      if (_cancelled) return;
      final prepared = await prepare();
      if (!prepared || _cancelled) return;
      final result = await export();
      if (_cancelled) return;
      await _session.finish(complete: true);
      if (_cancelled) return;
      if (onComplete != null) {
        _phase = ExportPhase.finishing;
        _status = 'Export complete';
        _progress = 1;
        _notify();
        await onComplete(result);
      }
    } finally {
      try {
        await _session.finish(complete: false);
      } finally {
        try {
          await _nativeCancellation;
        } finally {
          _nativeCancellation = null;
          _running = false;
          _progress = null;
          _notify();
        }
      }
    }
  }

  void updateStatus(String status) {
    if (_cancelled) return;
    _status = status;
    _notify();
    unawaited(_session.update(_status, _progress));
  }

  void updateProgress(double? progress) {
    if (_cancelled) return;
    _progress = progress;
    _notify();
    unawaited(_session.update(_status, _progress));
  }

  void updatePhase(ExportPhase phase) {
    if (_cancelled) return;
    _phase = phase;
    _notify();
  }

  void seek(double position) {
    if (_cancelled) return;
    _position = position;
    _notify();
  }

  Future<void> cancel() async {
    if (!_running || _cancelled) return;
    _cancelled = true;
    _status = 'Cancelling export…';
    _notify();
    final cancellation = Future<void>.sync(cancelNative);
    _nativeCancellation = cancellation;
    await cancellation;
  }

  void detach() {
    _detached = true;
    unawaited(cancel());
  }

  void _notify() {
    if (!_detached) onChanged();
  }
}

/// Scope for captured frames and native progress subscriptions for one encode.
class ExportWorkspace {
  final Directory directory;
  StreamSubscription<double>? _progress;
  ExportWorkspace._(this.directory);

  static Future<T> run<T>(
    Directory root,
    String prefix,
    Future<T> Function(ExportWorkspace workspace) export,
  ) async {
    final directory = await Directory(
      '${root.path}/exports/${prefix}_${newId()}',
    ).create();
    final workspace = ExportWorkspace._(directory);
    try {
      return await export(workspace);
    } finally {
      try {
        await workspace._progress?.cancel();
      } finally {
        if (await directory.exists()) await directory.delete(recursive: true);
      }
    }
  }

  void watchProgress(
    Stream<double> progress,
    void Function(double) onProgress,
  ) {
    _progress = progress.listen(onProgress);
  }
}
