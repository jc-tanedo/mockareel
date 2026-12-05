import 'package:flutter/material.dart';
import '../model/project.dart';
import '../services/export_maps.dart';

class EditorExportPanel extends StatelessWidget {
  final ReelProject project;
  final bool busy;
  final VoidCallback onExport;
  final ValueChanged<int?>? onSetup;
  final ValueChanged<bool>? onExportPng;

  const EditorExportPanel({
    super.key,
    required this.project,
    required this.busy,
    required this.onExport,
    this.onSetup,
    this.onExportPng,
  });

  @override
  Widget build(BuildContext context) {
    final missingClip = project.firstMissingMapClip;
    final needsMap =
        onSetup != null && (missingClip != null || project.needsMapHeader);
    final hasClips = project.clips.isNotEmpty;
    void finish(VoidCallback action) {
      Navigator.of(context).pop();
      action();
    }

    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Export', style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 8),
            Text(
              '1080 × 1920 · MP4 · 60 fps · ${project.duration.toStringAsFixed(1)} s',
            ),
            if (!hasClips) ...[
              const SizedBox(height: 12),
              const Text('Add at least one clip to export a video.'),
            ],
            if (needsMap) ...[
              const SizedBox(height: 12),
              Text(
                missingClip == null
                    ? 'Your map header needs an image.'
                    : '${project.clips[missingClip].name} needs a map capture.',
              ),
              OutlinedButton(
                onPressed: () => finish(() => onSetup!(missingClip)),
                child: Text(
                  missingClip == null ? 'Set up header' : 'Set location',
                ),
              ),
            ],
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: !hasClips || busy || needsMap
                  ? null
                  : () => finish(onExport),
              icon: const Icon(Icons.download_outlined),
              label: const Text('Export video'),
            ),
            if (onExportPng != null)
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                title: const Text('More formats'),
                children: [
                  ListTile(
                    title: const Text('Transparent template PNG'),
                    enabled: !busy && !needsMap,
                    onTap: () => finish(() => onExportPng!(false)),
                  ),
                  ListTile(
                    title: const Text('Full snapshot PNG'),
                    enabled: !busy && !needsMap && hasClips,
                    onTap: () => finish(() => onExportPng!(true)),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
