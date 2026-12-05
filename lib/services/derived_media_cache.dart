import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';

/// Serializes preparations in one cache. The encoder queue is shared across
/// caches, so an edited GIF can await its conversion before taking the encoder.
class DerivedMediaCache {
  final Directory directory;
  final Set<String> extensions;
  final int maxBytes;
  final Duration delay;
  final Object Function() cancelled;
  final _pending = <(String, int), _Preparation>{};
  Future<void> _tail = Future.value();
  int _generation = 0;

  DerivedMediaCache({
    required this.directory,
    required this.extensions,
    required this.maxBytes,
    required this.cancelled,
    this.delay = Duration.zero,
  });

  int get generation => _generation;

  Future<String> prepare({
    required String signature,
    required String extension,
    required int generation,
    required Future<String> Function(File target) create,
    bool Function()? stillNeeded,
  }) async {
    final key = sha256.convert(utf8.encode(signature)).toString();
    final target = File('${directory.path}/$key.$extension');
    final pendingKey = (target.path, generation);
    final consumer = stillNeeded ?? () => true;
    await directory.create(recursive: true);
    if (await _touch(target)) return target.path;

    final pending = _pending[pendingKey];
    if (pending != null) {
      pending.consumers.add(consumer);
      return pending.result;
    }

    final preparation = _Preparation(consumer);
    final result = _tail.then((_) async {
      if (delay != Duration.zero) await Future<void>.delayed(delay);
      if (generation != _generation ||
          !preparation.consumers.any((needsResult) => needsResult())) {
        throw cancelled();
      }
      if (await _touch(target)) return target.path;
      await _prune(target);
      return create(target);
    });
    preparation.result = result;
    _pending[pendingKey] = preparation;
    _tail = result.then<void>((_) {}, onError: (Object _, StackTrace __) {});
    try {
      return await result;
    } finally {
      _pending.remove(pendingKey);
    }
  }

  Future<bool> _touch(File target) async {
    if (!await target.exists() || await target.length() == 0) return false;
    await target.setLastModified(DateTime.now());
    return true;
  }

  Future<void> _prune(File target) async {
    final files = <(File, FileStat)>[];
    var bytes = 0;
    await for (final entry in directory.list()) {
      if (entry is! File || entry.path == target.path) continue;
      if (!extensions.contains(entry.path.split('.').last)) continue;
      final stat = await entry.stat();
      files.add((entry, stat));
      bytes += stat.size;
    }
    files.sort((a, b) => a.$2.modified.compareTo(b.$2.modified));
    final expires = DateTime.now().subtract(const Duration(hours: 48));
    for (final (file, stat) in files) {
      if (bytes > maxBytes || stat.modified.isBefore(expires)) {
        await file.delete();
        bytes -= stat.size;
      }
    }
  }

  Future<void> cancel(Future<void> Function() cancelNative) async {
    _generation++;
    if (_pending.isNotEmpty) await cancelNative();
  }
}

class _Preparation {
  final List<bool Function()> consumers;
  late final Future<String> result;
  _Preparation(bool Function() consumer) : consumers = [consumer];
}
