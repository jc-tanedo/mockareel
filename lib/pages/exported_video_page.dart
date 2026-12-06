import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:video_player/video_player.dart';

import '../services/native_renderer.dart';
import '../widgets/studio_chrome.dart';

class ExportedVideoPage extends StatefulWidget {
  final String path;
  final NativeRenderer renderer;
  const ExportedVideoPage({
    super.key,
    required this.path,
    required this.renderer,
  });

  @override
  State<ExportedVideoPage> createState() => _ExportedVideoPageState();
}

class _ExportedVideoPageState extends State<ExportedVideoPage> {
  late final _controller = VideoPlayerController.file(File(widget.path));
  String? _error;
  bool _saved = false, _saving = false;

  @override
  void initState() {
    super.initState();
    _open();
  }

  Future<void> _open() async {
    try {
      await _controller.initialize();
      await _controller.setLooping(true);
      if (mounted) {
        setState(() {});
        await _controller.play();
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _error =
              'The video was exported but playback could not start. You can still share or save it.',
        );
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _share() async {
    try {
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(widget.path, mimeType: 'video/mp4')],
          subject: 'My Mockareel',
        ),
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Could not open the share sheet. Try saving to gallery.',
            ),
          ),
        );
      }
    }
  }

  Future<void> _saveToGallery() async {
    setState(() => _saving = true);
    try {
      await widget.renderer.saveToGallery(widget.path);
      if (mounted) setState(() => _saved = true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              e is PlatformException
                  ? e.message ?? 'Save failed'
                  : e.toString(),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    final shareButton = FilledButton.icon(
      style: StudioButtonStyles.dockedFilled(context),
      onPressed: _share,
      icon: const Icon(Icons.share_outlined, size: 18),
      label: const Text('Share video'),
    );
    final saveButton = OutlinedButton.icon(
      style: StudioButtonStyles.dockedOutlined(context),
      onPressed: _saving || _saved ? null : _saveToGallery,
      icon: Icon(_saved ? Icons.check : Icons.save_alt, size: 18),
      label: Text(
        _saved
            ? 'Saved to Movies/Mockareel'
            : _saving
            ? 'Saving…'
            : 'Save to gallery',
      ),
    );

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: kMinInteractiveDimension,
        flexibleSpace: StudioChrome.appBarBackground(colors),
        title: const Text('Your reel is ready'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 14),
            child: Text(
              'OUTPUT',
              style: theme.textTheme.labelSmall?.copyWith(
                fontSize: 10,
                letterSpacing: 0.9,
                color: colors.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: DecoratedBox(
              decoration: BoxDecoration(gradient: StudioGradients.well(colors)),
              child: Center(
                child: _error != null
                    ? Padding(
                        padding: const EdgeInsets.all(12),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 360),
                          child: Container(
                            decoration: BoxDecoration(
                              gradient: StudioGradients.panel(colors),
                              border: Border.all(color: colors.outlineVariant),
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(height: 2, color: colors.primary),
                                Padding(
                                  padding: const EdgeInsets.all(20),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.check_circle_outline,
                                        size: 32,
                                        color: colors.primary,
                                      ),
                                      const SizedBox(height: 12),
                                      Text(
                                        _error!,
                                        textAlign: TextAlign.center,
                                        style: theme.textTheme.bodyMedium
                                            ?.copyWith(
                                              color: colors.onSurfaceVariant,
                                              height: 1.5,
                                            ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      )
                    : !_controller.value.isInitialized
                    ? const CircularProgressIndicator()
                    : GestureDetector(
                        onTap: () {
                          setState(() {
                            _controller.value.isPlaying
                                ? _controller.pause()
                                : _controller.play();
                          });
                        },
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            border: Border.all(color: colors.outlineVariant),
                          ),
                          child: ClipRect(
                            child: AspectRatio(
                              aspectRatio: _controller.value.aspectRatio,
                              child: Stack(
                                alignment: Alignment.center,
                                children: [
                                  VideoPlayer(_controller),
                                  if (!_controller.value.isPlaying)
                                    Container(
                                      width: 48,
                                      height: 48,
                                      decoration: BoxDecoration(
                                        color: colors.surfaceContainerLowest
                                            .withValues(alpha: 0.85),
                                        border: Border.all(
                                          color: colors.outline,
                                        ),
                                      ),
                                      child: Icon(
                                        Icons.play_arrow_sharp,
                                        size: 28,
                                        color: colors.onSurface,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
              ),
            ),
          ),
          Container(
            width: double.infinity,
            decoration: BoxDecoration(
              gradient: StudioGradients.bar(colors),
              border: Border(top: BorderSide(color: colors.outlineVariant)),
            ),
            child: SafeArea(
              top: false,
              child: LayoutBuilder(
                builder: (context, bounds) {
                  if (bounds.maxWidth >= 680) {
                    return IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(child: shareButton),
                          Container(width: 1, color: colors.outlineVariant),
                          Expanded(child: saveButton),
                        ],
                      ),
                    );
                  }
                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      shareButton,
                      const Divider(height: 1),
                      saveButton,
                    ],
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}
