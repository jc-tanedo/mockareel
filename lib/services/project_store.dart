import 'dart:convert';
import 'dart:io';
import 'package:archive/archive_io.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../model/project.dart';
import 'gif_media.dart';
import 'project_archive.dart';
import 'project_asset_manifest.dart';
export 'project_archive.dart' show BackupLimits;

class ProjectStore {
  Directory? root;
  Future<void> _writes = Future.value();
  final BackupLimits backupLimits;
  ProjectStore({this.root, this.backupLimits = const BackupLimits()});
  Future<void> initialize() async {
    root ??= Directory(
      '${(await getApplicationDocumentsDirectory()).path}/mockareel',
    );
    for (final name in ['projects', 'media', 'exports']) {
      await Directory('${root!.path}/$name').create(recursive: true);
    }
  }

  Future<File> writeMapAsset(String name, List<int> bytes) async {
    final file = File('${root!.path}/media/$name');
    try {
      return await file.writeAsBytes(bytes, flush: true);
    } catch (_) {
      if (await file.exists()) await file.delete();
      rethrow;
    }
  }

  Future<String> retainMedia(String source, String name) async {
    final ext = name.contains('.')
        ? name.split('.').last.toLowerCase().replaceAll(RegExp('[^a-z0-9]'), '')
        : 'bin';
    final target = '${root!.path}/media/${newId()}.$ext';
    await File(source).copy(target);
    return target;
  }

  Future<void> save(ReelProject project) {
    project.updatedAt = DateTime.now();
    final data = jsonEncode(project.toJson());
    final target = '${root!.path}/projects/${project.id}.json';
    final next = _writes.catchError((_) {}).then((_) async {
      final temp = File('$target.tmp');
      await temp.writeAsString(data, flush: true);
      await temp.rename(target);
      await (await SharedPreferences.getInstance()).setString(
        'currentProject',
        project.id,
      );
    });
    _writes = next;
    return next;
  }

  Future<List<ReelProject>> projects() async {
    await _writes.catchError((_) {});
    final results = <ReelProject>[];
    await for (final entry in Directory('${root!.path}/projects').list()) {
      if (entry is! File || !entry.path.endsWith('.json')) continue;
      try {
        final project = ReelProject.fromJson(
          jsonDecode(await entry.readAsString()) as Map<String, dynamic>,
        );
        await GifMedia.hydrateProject(project);
        results.add(project);
      } on FormatException {
        /* Keep other projects accessible if one file is damaged. */
      } on TypeError {
        /* A valid JSON document may still contain an invalid project schema. */
      }
    }
    results.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return results;
  }

  Future<ReelProject> restore() async {
    final prefs = await SharedPreferences.getInstance();
    final id = prefs.getString('currentProject');
    final all = await projects();
    for (final p in all) {
      if (p.id == id) return p;
    }
    final old = prefs.getString('draft');
    if (old != null && all.isEmpty) {
      try {
        final data = jsonDecode(old) as Map<String, dynamic>;
        final p = ReelProject(
          place: PlaceDetails.fromJson(
            Map<String, dynamic>.from(data['place'] as Map? ?? data),
          ),
        );
        final durations =
            (data['clipDurationsSeconds'] ?? data['durations']) as List? ?? [];
        for (final path in data['media'] as List? ?? []) {
          if (path is! String || !await File(path).exists()) continue;
          final name = path.split('/').last;
          p.clips.add(
            ReelClip(
              id: newId(),
              path: await retainMedia(path, name),
              name: name,
              isVideo: RegExp(
                r'\.(mp4|mov|m4v|webm|mkv)$',
                caseSensitive: false,
              ).hasMatch(name),
              duration: durations.isEmpty
                  ? 3.5
                  : (durations[p.clips.length % durations.length] as num)
                        .toDouble(),
            ),
          );
        }
        await GifMedia.hydrateProject(p);
        await save(p);
        return p;
      } on FormatException {
        /* Start a new project if the legacy draft is invalid. */
      }
    }
    return all.isNotEmpty ? all.first : ReelProject();
  }

  Future<String> backup(ReelProject project) async {
    final output = '${root!.path}/exports/${newId()}.mockareel';
    final data = project.toJson();
    final encoder = ZipFileEncoder();
    encoder.create(output);
    try {
      final maps = <String, String>{};
      for (final asset in ProjectAssetManifest(data).assets) {
        final existing = asset.sharesArchiveEntry ? maps[asset.path] : null;
        final stem = asset.archiveStem ?? 'streetview-map-${maps.length}';
        final ext = asset.extension ?? asset.path.split('.').last;
        final relative = existing ?? 'media/$stem.$ext';
        if (existing == null) {
          await encoder.addFile(File(asset.path), relative);
          if (asset.sharesArchiveEntry) maps[asset.path] = relative;
        }
        asset.updatePath(relative);
      }
      final bytes = utf8.encode(jsonEncode(data));
      encoder.addArchiveFile(ArchiveFile('project.json', bytes.length, bytes));
    } finally {
      encoder.close();
    }
    return output;
  }

  Future<ReelProject> importBackup(String path) async {
    final archive = await ProjectArchive.open(path, backupLimits);
    try {
      final json = archive.manifest();
      if (json['version'] != 2) {
        throw const FormatException('Unsupported project version.');
      }
      json['id'] = newId();
      final clips = json['clips'] as List;
      if (clips.length > backupLimits.clips) {
        throw const FormatException('This project contains too many clips.');
      }
      final written = <File>[];
      try {
        final restoredMaps = <String, String>{};
        for (final asset in ProjectAssetManifest(json).assets) {
          final existing = asset.sharesArchiveEntry
              ? restoredMaps[asset.path]
              : null;
          if (existing != null) {
            asset.updatePath(existing);
            continue;
          }
          // Archive paths never become destination paths.
          final ext = asset.path
              .split('.')
              .last
              .replaceAll(RegExp('[^a-zA-Z0-9]'), '');
          final file = File('${root!.path}/media/${newId()}.$ext');
          written.add(file);
          archive.extract(asset.path, file.path);
          asset.updatePath(file.path);
          if (asset.sharesArchiveEntry) restoredMaps[asset.path] = file.path;
        }
        for (final clip in clips) {
          if (!clip.containsKey('id')) continue;
          final replacementId = newId();
          if (json['heroClipId'] == clip['id']) {
            json['heroClipId'] = replacementId;
          }
          clip['id'] = replacementId;
        }
        final home = (json['feed'] as Map?)?['homeMedia'] as Map?;
        if (home != null) home['id'] = newId();
        final p = ReelProject.fromJson(json);
        await GifMedia.hydrateProject(p);
        await save(p);
        return p;
      } catch (_) {
        for (final file in written) {
          if (await file.exists()) await file.delete();
        }
        rethrow;
      }
    } on TypeError {
      throw const FormatException('Invalid project backup fields.');
    } finally {
      archive.close();
    }
  }
}
