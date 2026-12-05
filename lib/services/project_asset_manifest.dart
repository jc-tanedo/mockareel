/// The file references stored in the version 2 project document.
class ProjectAssetManifest {
  final Map<String, dynamic> document;
  const ProjectAssetManifest(this.document);

  List<Map> get _clips => (document['clips'] as List).cast<Map>();

  Iterable<ProjectAsset> clipMedia({bool includeHome = false}) sync* {
    final clips = _clips;
    for (var i = 0; i < clips.length; i++) {
      final clip = clips[i];
      yield _field(
        clip,
        'path',
        clip['id'] as String? ?? 'clip-$i',
        mediaName: clip['name'] as String? ?? 'Clip',
      );
    }
    if (includeHome) {
      final home = _homeMedia;
      if (home != null) yield home;
    }
  }

  ProjectAsset? get _homeMedia {
    final home = (document['feed'] as Map?)?['homeMedia'] as Map?;
    if (home == null) return null;
    return _field(
      home,
      'path',
      'home',
      mediaName: home['name'] as String? ?? 'Home media',
    );
  }

  Iterable<ProjectAsset> get assets sync* {
    yield* clipMedia();
    final clips = _clips;
    final music = document['music'] as Map?;
    if (music != null) {
      yield _field(music, 'path', 'music');
    }
    if (document['mapHeaderPath'] != null) {
      yield _field(document, 'mapHeaderPath', 'map-header');
    }
    for (var i = 0; i < clips.length; i++) {
      final post = clips[i]['post'] as Map?;
      if (post?['avatarPath'] != null) {
        yield _field(post!, 'avatarPath', 'avatar-$i');
      }
      final streetview = clips[i]['streetview'] as Map?;
      final layers = streetview?['walkLayers'];
      if (layers == null) continue;
      if (layers is! List || layers.length != 3) {
        throw const FormatException('Invalid photo walk layers.');
      }
      final rewritten = List.of(layers);
      for (var j = 0; j < layers.length; j++) {
        yield ProjectAsset(layers[j] as String, 'walk-$i-$j', (path) {
          rewritten[j] = path;
          streetview!['walkLayers'] = rewritten;
        }, extension: 'png');
      }
    }
    for (final fields in [
      for (final clip in clips) ?(clip['streetview'] as Map?),
      ...?((document['streetview'] as Map?)?['locations'] as List?)
          ?.cast<Map>(),
    ]) {
      for (final key in ['mapPath', 'overviewPath']) {
        if (fields[key] != null) yield _field(fields, key, null);
      }
    }
    if (_homeMedia case final home?) yield home;
  }

  ProjectAsset _field(
    Map fields,
    String key,
    String? stem, {
    String? mediaName,
  }) => ProjectAsset(
    fields[key] as String,
    stem,
    (path) => fields[key] = path,
    mediaName: mediaName,
  );
}

class ProjectAsset {
  final String path;
  final String? archiveStem, mediaName;
  final String? extension;
  final void Function(String) updatePath;
  const ProjectAsset(
    this.path,
    this.archiveStem,
    this.updatePath, {
    this.extension,
    this.mediaName,
  });

  bool get sharesArchiveEntry => archiveStem == null;
}
