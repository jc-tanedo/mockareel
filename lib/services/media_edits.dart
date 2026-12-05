import 'media_preparation_queue.dart';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/services.dart';
import '../model/project.dart';
import 'gif_videos.dart';
import 'derived_media_cache.dart';

/// Originals and edit recipes are project assets. Derived, UI-free sources are
/// disposable cache entries shared by players, thumbnails and both exporters.
class EditedMedia {
  static final instance = EditedMedia();
  static const channel = MethodChannel('dev.mockareel/render');
  final Directory? root;
  final _latest = <String, String>{};
  late final _cache = DerivedMediaCache(
    directory:
        root ??
        Directory('${Directory.systemTemp.path}/mockareel-source-edits-v3'),
    extensions: const {'mp4', 'png'},
    maxBytes: 512 * 1024 * 1024,
    // Coalesce slider and drag updates before processing intermediate edits.
    delay: const Duration(milliseconds: 350),
    cancelled: () =>
        PlatformException(code: 'CANCELLED', message: 'Media edits changed.'),
  );
  EditedMedia({this.root});

  static String stamp(ReelClip c) =>
      '${c.path}:${c.isVideo}:${c.isGif}:${c.trimStart}:${c.duration}:${c.loopGif}:${jsonEncode(c.effectiveEdits.toJson())}';

  Future<ReelClip> prepare(ReelClip clip) async {
    if (!clip.effectiveEdits.active) return clip;
    final request = ReelClip.fromJson(clip.toJson());
    request.edits = request.effectiveEdits;
    final signature = stamp(request), token = _cache.generation;
    _latest[request.id] = signature;
    final stat = await File(request.path).stat();
    if (stat.type != FileSystemEntityType.file) {
      throw const FormatException('Source media is missing.');
    }
    final path = await _cache.prepare(
      signature:
          'source-edits-v3:$signature:${stat.size}:${stat.modified.microsecondsSinceEpoch}',
      extension: request.isTimed ? 'mp4' : 'png',
      generation: token,
      stillNeeded: () => _latest[request.id] == signature,
      create: (target) => _encode(request, target, token),
    );
    return _derived(request, path);
  }

  Future<String> _encode(ReelClip request, File target, int token) async {
    final source = request.isGif
        ? await GifVideos.instance.video(request)
        : request.path;
    if (token != _cache.generation) {
      throw const FormatException('Media processing cancelled.');
    }
    final partial = File('${target.path}.${newId()}.partial');
    try {
      await MediaPreparationQueue.run(() {
        if (token != _cache.generation) {
          throw const FormatException('Media processing cancelled.');
        }
        return channel.invokeMethod<String>('processMedia', {
          'path': source,
          'isVideo': request.isTimed,
          'trimStart': request.isGif ? 0.0 : request.trimStart,
          'duration': request.duration,
          'edits': request.edits.toJson(),
          'output': partial.path,
        });
      });
      if (token != _cache.generation) {
        throw const FormatException('Media processing cancelled.');
      }
      if (!await partial.exists() || await partial.length() == 0) {
        throw const FormatException('Edited media could not be prepared.');
      }
      await partial.rename(target.path);
      return target.path;
    } finally {
      if (await partial.exists()) await partial.delete();
    }
  }

  ReelClip _derived(ReelClip c, String path) => ReelClip.fromJson({
    ...c.toJson(),
    'path': path,
    'edits': <String, dynamic>{},
    'isVideo': c.isTimed,
    'isGif': false,
    'trimStart': 0.0,
    'sourceDuration': c.isTimed ? c.duration : 0.0,
  });

  Future<void> cancel() =>
      _cache.cancel(() => channel.invokeMethod<void>('cancelMediaEdits'));
}
