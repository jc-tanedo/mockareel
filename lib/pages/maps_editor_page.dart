import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../features/streetview_3d/data/open_orbit_map.dart';
import '../features/streetview_3d/data/orbit_geometry.dart';
import '../features/streetview_3d/data/orbit_location_defaults.dart';
import '../features/streetview_3d/data/orbit_scene_loader.dart';
import '../features/streetview_3d/model/orbit_scene.dart';
import '../features/streetview_3d/model/orbit_wall_placement.dart';
import '../features/streetview_3d/presentation/orbit_locations_editor.dart';
import '../features/streetview_3d/presentation/orbit_map.dart';
import '../features/streetview_3d/presentation/orbit_wall_picker.dart';
import '../model/project.dart';
import '../model/streetview_timeline.dart';
import '../model/template_layout.dart';
import '../services/editor_session.dart';
import '../services/export_runner.dart';
import '../services/maps_export_pipeline.dart';
import '../services/media_importer.dart';
import '../services/native_renderer.dart';
import '../services/project_store.dart';
import '../services/static_map.dart';
import '../widgets/creation_steps.dart';
import '../widgets/feed_export_panel.dart';
import '../widgets/text_editor.dart';
import '../widgets/maps_editor_scaffold.dart';
import '../widgets/maps_editor_inspector.dart';
import '../widgets/maps_key_dialog.dart';
import '../widgets/offscreen_capture_stage.dart';
import '../widgets/place_form_controllers.dart';
import '../widgets/reel_preview.dart';
import '../widgets/editor_timeline.dart';
import 'exported_video_page.dart';
import 'maps_editor_actions.dart';

class MapsEditorPage extends StatefulWidget {
  final ProjectStore? store;
  final ReelProject? initialProject;
  final Future<String> Function(double, double) fetchGeometry;
  const MapsEditorPage({
    super.key,
    this.store,
    this.initialProject,
    this.fetchGeometry = OpenOrbitMap.fetch,
  });
  @override
  State<MapsEditorPage> createState() => _MapsEditorPageState();
}

class _MapsEditorPageState extends State<MapsEditorPage>
    with WidgetsBindingObserver {
  late final ProjectStore _store = widget.store ?? ProjectStore();
  final _renderer = NativeRenderer(), _captureKey = GlobalKey();
  final _form = PlaceFormControllers();
  late final _exportRunner = ExportRunner(
    onChanged: () {
      if (mounted) setState(() {});
    },
    cancelNative: _renderer.cancel,
  );
  late final _session = EditorSession(
    project: ReelProject(),
    saveProject: _store.save,
    onChanged: () {
      if (mounted) setState(() {});
    },
    onSaveError: () => _toast('Could not save project. Check device storage.'),
    beforeSave: _prepareWalls,
  );
  int get _selected => _session.selected;
  set _selected(int value) => _session.selected = value;
  ReelProject get _project => _session.project;
  bool _prioritizeHeader = false;
  int _locationToolRequest = 0;
  EditorSection _section = EditorSection.clips;
  int _captureIndex = 0;
  bool _ready = false,
      _importing = false,
      _useApiHeaders = false,
      _captureSnapshot = false;
  double? _capturePosition;
  String _exportFormat = 'H.264 · 1080 × 1920 · 60 fps';
  String _key = '', _storageStatus = '', _previewRevision = 'initial';
  String? _captureHeroPath;
  OrbitExportScenes? _exportScenes;
  Map<String, String> _capturePosters = {};
  OrbitLocation? _location;
  late final _geometry = OrbitGeometry(
    project: () => _project,
    isActive: () => mounted && _ready,
    fetchGeometry: (lat, lng) => widget.fetchGeometry(lat, lng),
    writeMapAsset: _store.writeMapAsset,
    fetchOverview: (place) async =>
        _useApiHeaders && _key.isNotEmpty ? _fetchGoogleOverview(place) : null,
    onProgress: () => setState(() {}),
    onResolved: _markDirty,
    onCaptured: _change,
  );
  final _wallPlacement = OrbitWallPlacement();
  String? _wallPreviewRevision;

  Future<void> _prepareWalls() async {
    final project = _project;
    if (!project.isStreetview3d) return;
    final changed = await _wallPlacement.prepare(
      project.clips,
      load: OrbitSceneLoader.load,
      isCurrent: () => mounted && identical(project, _project),
    );
    if (changed && mounted && identical(project, _project)) {
      _previewRevision = newId();
      _markDirty();
    }
  }

  void _shuffleWall(OrbitScene scene) {
    final clip = _project.clips[_selected];
    if (_wallPlacement.shuffle(clip, _project.clips, scene)) _wallChanged();
  }

  void _selectWall(OrbitScene scene, String wallId) {
    final clip = _project.clips[_selected];
    if (_wallPlacement.select(clip, _project.clips, scene, wallId)) {
      _wallChanged();
    }
  }

  void _wallChanged() {
    _wallPreviewRevision = _previewRevision = newId();
    _change();
  }

  Future<File?> _fetchGoogleOverview(PlaceDetails place) async {
    final service = StaticMapService();
    try {
      final bytes = await service.load(place, _key, portrait: true);
      return await _store.writeMapAsset('overview-${newId()}.png', bytes);
    } on Exception {
      return null;
    } finally {
      service.dispose();
    }
  }

  static const _buildKey = String.fromEnvironment('MAPS_API_KEY');

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initialize();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_ready && _session.dirty && state != AppLifecycleState.resumed) {
      unawaited(_save(silent: true));
    }
  }

  Future<void> _initialize() async {
    try {
      await _store.initialize();
      final project = widget.initialProject ?? await _store.restore();
      final settings = await MapsAdvancedSettings.load(defaultKey: _buildKey);
      if (!mounted) return;
      _key = settings.key;
      _useApiHeaders = settings.useApiHeaders;
      var located = false;
      if (project.isStreetview3d) {
        located = await OrbitLocationDefaults.read(
          project.clips,
          _renderer.mediaCoordinates,
        );
        located = OrbitLocationDefaults.inherit(project.clips) || located;
        located =
            project.streetview.adoptClipLocations(project.clips) || located;
        if (!mounted) return;
      }
      final section = await EditorNavigation.restore(project.id);
      if (!mounted) return;
      _setProject(project);
      setState(() {
        _section = section;
        _ready = true;
      });
      if (located) _change();
      unawaited(_prepareWalls());
      unawaited(_geometry.fetchMissing());
      // File checks may take a while on restored projects. Show the editor
      // immediately and repair only references that still match the saved path.
      for (final l in List.of(project.streetview.locations)) {
        final overview = l.overviewPath, map = l.mapPath;
        if (overview != null &&
            !await File(overview).exists() &&
            l.overviewPath == overview) {
          if (!mounted) return;
          l.overviewPath = null;
          _change();
        }
        if (map != null && !await File(map).exists() && l.mapPath == map) {
          if (!mounted) return;
          l.mapPath = null;
          for (final c in project.clips.where(
            (c) =>
                c.streetview.locationId == l.id && c.streetview.mapPath == map,
          )) {
            c.streetview.mapPath = null;
          }
          _change();
        }
      }
      // Older projects may keep a stale clip-specific copy of a valid
      // location capture. Restore only broken links after checking the files.
      if (project.isStreetview3d) {
        final checked = <String, bool>{};
        for (final clip in List.of(project.clips)) {
          final location = project.streetview.locationFor(clip);
          final path = clip.streetview.mapPath;
          if (location == null || path == null || path == location.mapPath) {
            continue;
          }
          final exists = checked[path] ??= await File(path).exists();
          if (!mounted) return;
          if (!exists &&
              clip.streetview.mapPath == path &&
              clip.streetview.locationId == location.id) {
            clip.streetview.mapPath = location.mapPath;
            _change();
          }
        }
      }
    } catch (e) {
      if (mounted) setState(() => _storageStatus = 'Storage error: $e');
    }
  }

  void _setProject(ReelProject project) {
    _session.open(project);
    _location = project.streetview.locations.firstOrNull;
    _captureIndex = 0;
    _captureHeroPath = _capturePosition = null;
    _captureSnapshot = false;
    _capturePosters = {};
    _form.populate(project.place);
    _previewRevision = newId();
  }

  void _change() {
    if (!mounted) return;
    _form.saveTo(_project.place);
    unawaited(_prepareWalls());
    unawaited(_geometry.fetchMissing());
    _markDirty();
  }

  void _markDirty() => _session.markDirty();

  Future<bool> _save({bool silent = false}) async {
    final saved = await _session.save();
    if (saved && !silent) _toast('Project and media saved on this device');
    return saved;
  }

  void _toast(String text) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
    }
  }

  Future<void> _runImport(Future<void> Function() action) async {
    if (_importing) return;
    setState(() => _importing = true);
    try {
      await action();
    } catch (e) {
      _toast(MapsEditorActions.formatError(e));
    } finally {
      if (mounted) setState(() => _importing = false);
    }
  }

  void _applyMapHeader(String path, String source) {
    _project.mapHeaderPath = path;
    _project.mapSource = source;
    _project.headerMode = 'map';
    _previewRevision = newId();
    _change();
  }

  Future<void> _loadMap() => _runImport(_loadMapHeader);

  // The place-import operation already holds the import guard when it requests
  // its automatic header. Share the work without acquiring that guard twice.
  Future<void> _loadMapHeader() => MapsEditorActions.loadMap(
    project: _project,
    store: _store,
    useApiHeaders: _useApiHeaders,
    apiKey: _key,
    context: context,
    precache: _precache,
    onApplyHeader: _applyMapHeader,
  );

  Future<void> _uploadMap() => _runImport(
    () => MapsEditorActions.uploadMap(
      isActive: () => mounted,
      store: _store,
      precache: _precache,
      onApplyHeader: _applyMapHeader,
    ),
  );

  Future<void> _pickMusic() => _runImport(
    () => MapsEditorActions.pickMusic(
      isActive: () => mounted,
      project: _project,
      store: _store,
      renderer: _renderer,
      onChanged: () {
        _previewRevision = newId();
        _change();
      },
    ),
  );

  Future<void> _importClips([OrbitLocation? target]) => _runImport(
    () => MapsEditorActions.pickMedia(
      isActive: () => mounted,
      project: _project,
      store: _store,
      renderer: _renderer,
      location: target,
      onAdded: (index) {
        _selected = index;
        if (_project.isStreetview3d) {
          _project.streetview.adoptClipLocations(_project.clips);
          _location =
              _project.streetview.locationFor(_project.clips[index]) ??
              _location;
          _selectSection(EditorSection.clips);
        }
        _previewRevision = newId();
        _change();
      },
      onToast: _toast,
    ),
  );

  Future<void> _settings() async {
    final value = await MapsAdvancedSettings.show(
      context,
      initialKey: _key,
      useApiHeaders: _useApiHeaders,
    );
    if (value != null) {
      await value.save();
      if (mounted) {
        setState(() {
          _key = value.key;
          _useApiHeaders = value.useApiHeaders;
        });
      }
    }
  }

  Future<void> _findPlace() => _runImport(
    () => MapsEditorActions.findPlace(
      context: context,
      project: _project,
      form: _form,
      getApiKey: () => _key,
      getUseApiHeaders: () => _useApiHeaders,
      onRequestApiKey: _settings,
      onLoadMap: _loadMapHeader,
      onChanged: _change,
    ),
  );

  Future<void> _rename() => MapsEditorActions.renameProject(
    context: context,
    project: _project,
    onChanged: _change,
  );

  Future<void> _backup() async {
    try {
      await MapsEditorActions.shareBackup(
        project: _project,
        store: _store,
        onSave: () => _save(silent: true),
      );
    } catch (e) {
      _toast('Could not share backup: ${MapsEditorActions.formatError(e)}');
    }
  }

  Future<void> _precache(String path) async {
    if (!mounted) return;
    await MediaImporter.precacheMediaImage(path, context);
  }

  Future<Uint8List> _capturePng() async {
    if (_exportRunner.cancelled || !mounted) {
      throw const FormatException('Export cancelled');
    }
    return OffscreenCaptureStage.capturePng(
      _captureKey,
      pixelRatio: TemplateLayout.exportScale,
    );
  }

  void _updateState(VoidCallback fn) {
    if (mounted) setState(fn);
  }

  MapsExportPipeline _createPipeline() => MapsExportPipeline(
    project: _project,
    store: _store,
    renderer: _renderer,
    runner: _exportRunner,
    orbitScenes: _exportScenes!,
    onPrecache: _precache,
    onCapturePng: _capturePng,
    onCaptureIndex: (i) => _updateState(() => _captureIndex = i),
    onCapturePosition: (p) => _updateState(() => _capturePosition = p),
    onCaptureSnapshot: (s) => _updateState(() => _captureSnapshot = s),
    onCapturePosters: (p) => _updateState(() => _capturePosters = p),
    onCaptureHeroPath: (h) => _updateState(() => _captureHeroPath = h),
  );

  Future<void> _runExport<T>({
    required String format,
    required String initialStatus,
    required Future<T> Function(MapsExportPipeline pipeline) action,
    Future<void> Function(T)? onComplete,
  }) async {
    if (_exportRunner.running) return;
    _exportFormat = format;
    _exportScenes = OrbitExportScenes();
    _previewRevision = newId();
    try {
      await _exportRunner.run(
        title: _project.title,
        initialStatus: initialStatus,
        prepare: () => _save(silent: true),
        onNotificationsDisabled: () => _toast(
          'Enable notifications in Android settings to see export progress.',
        ),
        export: () => action(_createPipeline()),
        onComplete: onComplete,
      );
    } catch (e) {
      _toast(MapsEditorActions.formatError(e));
    } finally {
      _updateState(() {
        _exportScenes = null;
        _capturePosition = null;
        _captureSnapshot = false;
        _capturePosters = {};
      });
    }
  }

  Future<void> _exportPng(bool snapshot) => _runExport(
    format: 'PNG · 1080 × 1920',
    initialStatus: 'Preparing image…',
    action: (p) => p.runExportPng(snapshot: snapshot, selectedIndex: _selected),
  );

  Future<void> _export() async {
    if (_project.clips.isEmpty) return;
    await _runExport(
      format: 'H.264 · 1080 × 1920 · 60 fps',
      initialStatus: 'Preparing media…',
      action: (pipeline) => pipeline.runExport(),
      onComplete: (path) async {
        if (!mounted) return;
        await Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => ExportedVideoPage(path: path, renderer: _renderer),
          ),
        );
      },
    );
  }

  void _removeClip(int i) {
    _session.removeClip(i);
    _captureIndex = 0;
    _previewRevision = newId();
    _change();
  }

  void _selectClip(int i) => setState(() {
    _selected = i;
    _locationToolRequest = 0;
    _previewRevision = newId();
  });

  void _goToPlaceHeader(int? missingClip) {
    if (missingClip == null) {
      _prioritizeHeader = true;
    } else {
      _selected = missingClip;
      if (!_project.isStreetview3d) {
        _locationToolRequest++;
        _selectSection(EditorSection.clips);
        return;
      }
    }
    if (_project.isStreetview3d && missingClip != null) {
      final target = _project.streetview.locationFor(
        _project.clips[missingClip],
      );
      if (target == null) {
        _locationToolRequest++;
        _selectSection(EditorSection.clips);
        return;
      }
      _location = target;
    }
    _selectSection(EditorSection.scene);
  }

  void _updatePreview() => _previewRevision = newId();

  Future<void> _back() async {
    if (await _save(silent: true) &&
        mounted &&
        !_exportRunner.running &&
        ModalRoute.of(context)?.isCurrent == true) {
      Navigator.of(context).pop();
    }
  }

  void _onMenuSelected(String action) {
    if (action == 'settings') _settings();
    if (action == 'rename') _rename();
    if (action == 'backup') _backup();
  }

  Widget _captureCanvas() {
    final canvas = _previewCanvas();
    final scenes = _exportScenes;
    return scenes == null
        ? canvas
        : OrbitSceneScope(scenes: scenes, child: canvas);
  }

  Widget _previewCanvas({double? position}) => ReelCanvas(
    project: _project,
    position:
        position ??
        _capturePosition ??
        _project.startOf(_captureIndex) +
            TemplateLayout.transitionDuration(_project, _captureIndex),
    animateIntro: _capturePosition != null,
    overlayOnly: !_captureSnapshot,
    posterOnly: true,
    heroPath: _captureHeroPath,
    posters: _capturePosters,
  );

  @override
  void dispose() {
    _playhead.dispose();
    WidgetsBinding.instance.removeObserver(this);
    _session.dispose();
    _exportRunner.detach();
    _form.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready) {
      return Scaffold(
        body: Center(
          child: _storageStatus.isEmpty
              ? const CircularProgressIndicator()
              : Text(_storageStatus),
        ),
      );
    }
    final locationsEditor =
        _project.isStreetview3d && _section == EditorSection.scene
        ? OrbitLocationsEditor(
            fetchGeometry: widget.fetchGeometry,
            project: _project,
            store: _store,
            selected: _location ?? _project.streetview.locations.firstOrNull,
            googleConfigured: _key.isNotEmpty,
            fetchingGeometry: _geometry.fetching,
            failedGeometry: _geometry.failed,
            retryGeometry: _geometry.retry,
            onUseGps: () => _importClips(),
            importing: _importing,
            onSelect: (location) => setState(() => _location = location),
            onChanged: _change,
            onSettings: _settings,
            onPickClips: _importClips,
          )
        : null;
    final inspector =
        locationsEditor ??
        MapsEditorInspector(
          onSettings: _settings,
          section: _section,
          project: _project,
          store: _store,
          importing: _importing,
          selectedIndex: _selected,
          prioritizeHeader: _prioritizeHeader,
          locationToolRequest: _locationToolRequest,
          useApiHeaders: _useApiHeaders,
          apiKey: _key,
          formControllers: _form,
          onSelectClip: _selectClip,
          onRemoveClip: _removeClip,
          onMoveClip: _move,
          onFindPlace: _findPlace,
          onLoadMap: _loadMap,
          onUploadMap: _uploadMap,
          onGoToTimeline: () => _selectSection(EditorSection.clips),
          onGoToPlaceHeader: _goToPlaceHeader,
          onPickMedia: _importClips,
          onPickMusic: _pickMusic,
          onChanged: _change,
          onPreviewUpdated: _updatePreview,
        );
    return MapsEditorScaffold(
      timeline: _project.clips.isEmpty
          ? null
          : EditorTimeline(
              project: _project,
              playhead: _playhead,
              selectedIndex: _selected,
              onSelect: (index) {
                _selectClip(index);
                if (_section != EditorSection.clips) {
                  _selectSection(EditorSection.clips);
                }
              },
              onMove: _importing
                  ? null
                  : (index, delta) {
                      _move(index, delta);
                      if (_section != EditorSection.clips) {
                        _selectSection(EditorSection.clips);
                      }
                    },
            ),
      inspector: _section == EditorSection.scene
          ? Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.text_fields_outlined),
                  title: const Text('Text overlays'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: _openTextEditor,
                ),
                Expanded(child: inspector),
              ],
            )
          : inspector,
      section: _section,
      previewAction: _wallControls(),
      saveFailed: _session.saveFailed,
      onExport: () => showEditorExportSheet(
        context,
        project: _project,
        busy: _importing,
        onExport: _export,
        onSetup: _goToPlaceHeader,
        onExportPng: _exportPng,
      ),
      project: _project,
      dirty: _session.dirty,
      exporting: _exportRunner.running,
      status: _exportRunner.status,
      exportPhase: _exportRunner.phase,
      progress: _exportRunner.progress,
      exportPosition: _exportRunner.position,
      exportFormat: _exportFormat,
      cancelled: _exportRunner.cancelled,
      onCancelExport: _exportRunner.cancel,
      onBack: _back,
      onSave: _save,
      onMenuSelected: _onMenuSelected,
      onSectionSelected: _selectSection,
      previewBuilder: _preview,
      captureStage: OffscreenCaptureStage(
        captureKey: _captureKey,
        child: _captureCanvas(),
      ),
      exportPreview: _previewCanvas(position: _exportRunner.position),
    );
  }

  Widget? _wallControls() {
    if (!_project.isStreetview3d ||
        _section != EditorSection.clips ||
        _project.clips.isEmpty) {
      return null;
    }
    final clip = _project.clips[_selected];
    return OrbitSceneBuilder(
      path: clip.streetview.mapPath,
      builder: (scene, _) {
        if (scene == null || scene.walls.length < 2) {
          return const SizedBox.shrink();
        }
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextButton(
              child: const Text('Pick wall'),
              onPressed: () {
                final siblings = <String, int>{};
                for (var i = 0; i < _project.clips.length; i++) {
                  final other = _project.clips[i];
                  final wall = other.streetview.wallId;
                  if (other != clip &&
                      wall != null &&
                      OrbitWallPlacement.samePin(
                        other.streetview,
                        clip.streetview,
                      )) {
                    siblings.putIfAbsent(wall, () => i + 1);
                  }
                }
                showOrbitWallPicker(
                  context: context,
                  scene: scene,
                  selectedWallId: clip.streetview.wallId,
                  siblingWalls: siblings,
                  dark: _project.darkOutput,
                  onSelected: (id) => _selectWall(scene, id),
                );
              },
            ),
            IconButton(
              tooltip: 'Shuffle wall',
              icon: const Icon(Icons.shuffle),
              onPressed: () => _shuffleWall(scene),
            ),
          ],
        );
      },
    );
  }

  void _openTextEditor() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => Scaffold(
          appBar: AppBar(title: const Text('Text overlays')),
          body: TextEditor(
            project: _project,
            selectedClip: _selected,
            keyboardVisible: MediaQuery.viewInsetsOf(context).bottom > 0,
            onChanged: _change,
          ),
        ),
      ),
    );
  }

  final _playhead = PreviewPlayhead();

  Widget _preview(
    double maxHeight, {
    required List<Widget> actions,
    required bool showScrubber,
  }) => _exportRunner.running
      ? SizedBox(height: maxHeight)
      : TimelinePreview(
          key: ValueKey(_previewRevision),
          project: _project,
          playhead: _playhead,
          selected: _selected,
          initialPosition:
              _previewRevision == _wallPreviewRevision &&
                  _project.clips.isNotEmpty
              ? StreetviewTimeline.mediaStart(_project, _selected) +
                    _project.clips[_selected].duration * .85
              : null,
          startAtBeginning: _project.isStreetview && _selected == 0,
          maxHeight: maxHeight,
          editorActions: actions,
          showScrubber: showScrubber,
        );

  void _selectSection(EditorSection section) {
    if (_section == section) {
      setState(() => _previewRevision = newId());
      return;
    }
    setState(() {
      _section = section;
      _previewRevision = newId();
    });
    unawaited(EditorNavigation.remember(_project.id, section));
  }

  void _move(int index, int delta) {
    if (!_session.moveClip(index, delta)) return;
    _previewRevision = newId();
    _change();
  }
}
