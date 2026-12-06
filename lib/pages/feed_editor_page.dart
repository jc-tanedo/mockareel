import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../model/project.dart';
import '../services/editor_session.dart';
import '../services/export_runner.dart';
import '../services/feed_export_pipeline.dart';
import '../services/media_importer.dart';
import '../services/native_renderer.dart';
import '../services/project_store.dart';
import '../widgets/audio_editor.dart';
import '../widgets/creation_steps.dart';
import '../widgets/editor_app_bar.dart';
import '../widgets/editor_export_overlay.dart';
import '../widgets/editor_workspace.dart';
import '../widgets/editor_timeline.dart';
import '../widgets/feed_canvas.dart';
import '../widgets/feed_export_panel.dart';
import '../widgets/feed_posts_editor.dart';
import '../widgets/feed_sequence_editor.dart';
import '../widgets/offscreen_capture_stage.dart';
import '../widgets/project_name_dialog.dart';
import '../widgets/reel_preview.dart';
import 'exported_video_page.dart';

class FeedEditorPage extends StatefulWidget {
  final ProjectStore store;
  final ReelProject project;
  const FeedEditorPage({super.key, required this.store, required this.project});
  @override
  State<FeedEditorPage> createState() => _FeedEditorPageState();
}

class _FeedEditorPageState extends State<FeedEditorPage>
    with WidgetsBindingObserver {
  late final _session = EditorSession(
    project: widget.project,
    saveProject: (project) => widget.store.save(project),
    onChanged: () {
      if (mounted) setState(() {});
    },
    onSaveError: () => _toast('Could not save project. Check device storage.'),
  );
  int get _selected => _session.selected;
  set _selected(int value) => _session.selected = value;
  ReelProject get p => _session.project;
  final _renderer = NativeRenderer(), _captureKey = GlobalKey();
  final _playhead = PreviewPlayhead();
  late final _exportRunner = ExportRunner(
    onChanged: () {
      if (mounted) setState(() {});
    },
    cancelNative: _renderer.cancel,
  );
  EditorSection _section = EditorSection.clips;
  int _sectionRevision = 0;
  bool _busy = false;
  double _captureTime = 0;
  bool _overlayOnly = false;
  Map<String, String> _posters = {};
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_restoreSection());
  }

  @override
  void didUpdateWidget(FeedEditorPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.project != widget.project) {
      _session.open(widget.project);
      _section = EditorSection.clips;
      unawaited(_restoreSection());
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed && _session.dirty) {
      unawaited(_save());
    }
  }

  Future<void> _restoreSection() async {
    final revision = ++_sectionRevision;
    final section = await EditorNavigation.restore(p.id);
    if (mounted && revision == _sectionRevision) {
      setState(() => _section = section);
    }
  }

  void _selectSection(EditorSection section) {
    _sectionRevision++;
    setState(() => _section = section);
    unawaited(EditorNavigation.remember(p.id, section));
  }

  void _change() => _session.markDirty();

  Future<bool> _save() => _session.save();

  void _toast(String message) {
    if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    }
  }

  Future<void> _back() async {
    if (await _save() &&
        mounted &&
        !_exportRunner.running &&
        ModalRoute.of(context)?.isCurrent == true) {
      Navigator.of(context).pop();
    }
  }

  Future<void> _rename() async {
    final title = await ProjectNameDialog.show(context, p.title);
    if (title != null && title.isNotEmpty && mounted) {
      p.title = title;
      _change();
    }
  }

  Future<void> _backup() async {
    try {
      if (!await _save()) return;
      await MediaImporter.shareProjectBackup(p, widget.store);
    } catch (_) {
      _toast('Could not share the project backup.');
    }
  }

  Future<void> _pickMedia() async {
    setState(() => _busy = true);
    try {
      final result = await MediaImporter.pickMultipleClips(
        store: widget.store,
        renderer: _renderer,
        defaultDuration: 5,
        cardWidth: 1,
      );
      if (!mounted) return;
      if (result.clips.isNotEmpty) {
        p.clips.addAll(result.clips);
        _selected = p.clips.length - 1;
        _change();
      }
      if (result.failures > 0) {
        _toast(
          '${result.failures} files could not be opened. Try JPG/PNG or MP4.',
        );
      }
    } catch (_) {
      _toast('Could not open the media picker.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pickHome() async {
    setState(() => _busy = true);
    try {
      final file = await ImagePicker().pickMedia();
      if (file == null) return;
      final c = await MediaImporter.retainClip(
        file,
        store: widget.store,
        renderer: _renderer,
        defaultDuration: 5,
        cardWidth: 1,
      );
      if (mounted) {
        p.feed.homeMedia = c;
        _change();
      }
    } catch (_) {
      _toast('Could not open this home-screen media.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pickAvatar(ReelClip clip) async {
    setState(() => _busy = true);
    try {
      final file = await ImagePicker().pickImage(source: ImageSource.gallery);
      if (file == null) return;
      final path = await widget.store.retainMedia(file.path, file.name);
      if (mounted) {
        clip.post.avatarPath = path;
        _change();
      }
    } catch (_) {
      _toast('Could not open this profile photo.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pickMusic() async {
    setState(() => _busy = true);
    try {
      final track = await MediaImporter.pickMusicTrack(
        store: widget.store,
        renderer: _renderer,
      );
      if (track != null && mounted) {
        p.music = track;
        _change();
      }
    } catch (_) {
      _toast('Choose an audio file your device can play.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _move(int index, int delta) {
    if (_session.moveClip(index, delta)) _change();
  }

  void _selectTimelinePost(int index) {
    setState(() => _selected = index);
    _selectSection(EditorSection.clips);
  }

  void _removePost() {
    if (_busy || p.clips.isEmpty) return;
    FocusManager.instance.primaryFocus?.unfocus();
    final index = _selected;
    final clip = _session.removeClip(index);
    _change();
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text('Removed “${clip.name}”'),
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () {
            if (!mounted || p.clips.contains(clip)) return;
            _selected = min(index, p.clips.length);
            p.clips.insert(_selected, clip);
            _change();
          },
        ),
      ),
    );
  }

  @override
  void dispose() {
    _playhead.dispose();
    WidgetsBinding.instance.removeObserver(this);
    _session.dispose();
    _exportRunner.detach();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final keyboard = MediaQuery.viewInsetsOf(context).bottom > 0;
    return PopScope(
      canPop: !_exportRunner.running && !_session.dirty,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && !_exportRunner.running && _session.dirty) {
          unawaited(_back());
        }
      },
      child: Stack(
        children: [
          OffscreenCaptureStage(
            captureKey: _captureKey,
            child: FeedCanvas(
              project: p,
              position: _captureTime,
              overlayOnly: _overlayOnly,
              posterOnly: true,
              posters: _posters,
            ),
          ),
          Scaffold(
            appBar: EditorAppBar(
              title: p.title,
              saveFailed: _session.saveFailed,
              onExport: () => showEditorExportSheet(
                context,
                project: p,
                busy: _busy,
                onExport: _export,
              ),
              dirty: _session.dirty,
              exporting: _exportRunner.running,
              onBack: _back,
              onSave: _save,
              onMenuSelected: (s) {
                if (s == 'rename') _rename();
                if (s == 'backup') _backup();
              },
              menuItems: EditorAppBar.standardMenuItems(),
            ),
            body: _exportRunner.running
                ? const SizedBox.expand()
                : EditorWorkspace(
                    keyboardVisible: keyboard,
                    timeline: p.clips.isEmpty
                        ? null
                        : EditorTimeline(
                            project: p,
                            playhead: _playhead,
                            selectedIndex: _selected,
                            onSelect: _selectTimelinePost,
                            onMove: _busy
                                ? null
                                : (index, delta) {
                                    _move(index, delta);
                                    _selectSection(EditorSection.clips);
                                  },
                          ),
                    inspectorTabs: EditorNavigation(
                      selected: _section,
                      onSelected: _selectSection,
                    ),
                    previewBuilder:
                        (height, {required actions, required showScrubber}) =>
                            TimelinePreview(
                              key: ValueKey((p.id, _section, _selected)),
                              project: p,
                              playhead: _playhead,
                              selected: _section == EditorSection.clips
                                  ? _selected
                                  : 0,
                              startAtBeginning: _section != EditorSection.clips,
                              maxHeight: height,
                              editorActions: actions,
                              showScrubber: showScrubber,
                            ),
                    inspector: KeyedSubtree(
                      key: ValueKey(_section),
                      child: switch (_section) {
                        EditorSection.scene => FeedSequenceEditor(
                          project: p,
                          busy: _busy,
                          onPickHome: _pickHome,
                          onChanged: _change,
                        ),
                        EditorSection.clips => FeedPostsEditor(
                          project: p,
                          selectedIndex: _selected,
                          busy: _busy,
                          onPickMedia: _pickMedia,
                          onSelectPost: (i) => setState(() => _selected = i),
                          onRemovePost: _removePost,
                          onMovePost: _move,
                          onPickAvatar: _pickAvatar,
                          onChanged: _change,
                        ),
                        EditorSection.audio => AudioEditor(
                          project: p,
                          importing: _busy,
                          onPick: _pickMusic,
                          onChanged: _change,
                        ),
                      },
                    ),
                  ),
          ),
          if (_exportRunner.running)
            EditorExportOverlay(
              title: p.title,
              status: _exportRunner.status,
              phase: _exportRunner.phase,
              progress: _exportRunner.progress,
              position: _exportRunner.position,
              duration: p.duration,
              preview: FeedCanvas(
                project: p,
                position: _exportRunner.position,
                posterOnly: true,
                posters: _posters,
              ),
              cancelled: _exportRunner.cancelled,
              onCancel: _exportRunner.cancel,
            ),
        ],
      ),
    );
  }

  Future<void> _precache(String path) async {
    if (!mounted) return;
    await MediaImporter.precacheMediaImage(path, context);
  }

  Future<String> _capture(
    Directory dir,
    String name,
    double time, {
    bool overlay = false,
  }) async {
    if (_exportRunner.cancelled || !mounted) {
      throw const FormatException('Export cancelled');
    }
    setState(() {
      _captureTime = time;
      _overlayOnly = overlay;
    });
    _exportRunner.seek(time);
    final bytes = await OffscreenCaptureStage.capturePng(
      _captureKey,
      pixelRatio: 3,
      settleFrames: 2,
    );
    final file = File('${dir.path}/$name.png');
    await file.writeAsBytes(bytes);
    return file.path;
  }

  Future<void> _export() async {
    if (_exportRunner.running || p.clips.isEmpty) return;
    try {
      await _exportRunner.run(
        title: p.title,
        initialStatus: 'Preparing media…',
        prepare: _save,
        onNotificationsDisabled: () => _toast(
          'Enable notifications in Android settings to see export progress.',
        ),
        export: () => FeedExportPipeline(
          project: p,
          store: widget.store,
          renderer: _renderer,
          runner: _exportRunner,
          onPrecache: _precache,
          onCapture: _capture,
          onPosters: (posters) {
            if (mounted) setState(() => _posters = posters);
          },
        ).run(),
        onComplete: (path) async {
          if (!mounted) return;
          await Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) =>
                  ExportedVideoPage(path: path, renderer: _renderer),
            ),
          );
        },
      );
    } catch (e) {
      _toast(e.toString().replaceFirst('FormatException: ', ''));
    } finally {
      if (mounted) setState(() => _posters = {});
    }
  }
}
