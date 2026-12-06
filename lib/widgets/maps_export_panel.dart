import 'package:flutter/material.dart';

import '../model/project.dart';
import '../services/export_maps.dart';
import 'editor_section_card.dart';
import 'studio_chrome.dart';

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
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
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
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsetsDirectional.fromSTEB(12, 2, 4, 2),
              decoration: BoxDecoration(
                gradient: StudioGradients.bar(colors),
                border: Border(
                  bottom: BorderSide(color: colors.outlineVariant),
                ),
              ),
              child: Row(
                children: [
                  Text(
                    'Export',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: colors.onSurface,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    'RENDER SETTINGS',
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontSize: 10,
                      letterSpacing: 0.9,
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    visualDensity: VisualDensity.compact,
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close, size: 18),
                  ),
                ],
              ),
            ),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: StudioGradients.panel(colors),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const StudioSpecRow(label: 'Format', value: 'H.264 · MP4'),
                  const StudioSpecRow(
                    label: 'Resolution',
                    value: '1080 × 1920 (9:16)',
                  ),
                  const StudioSpecRow(label: 'Frame rate', value: '60 fps'),
                  StudioSpecRow(
                    label: 'Duration',
                    value: '${project.duration.toStringAsFixed(1)} s',
                    valueColor: colors.primary,
                  ),
                ],
              ),
            ),
            if (!hasClips || needsMap)
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: colors.surfaceContainerLow,
                  border: Border(
                    left: BorderSide(color: colors.error, width: 2),
                    bottom: BorderSide(color: colors.outlineVariant),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (!hasClips)
                      Text(
                        'Add at least one clip to export a video.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.onSurface,
                        ),
                      ),
                    if (needsMap) ...[
                      if (!hasClips) const SizedBox(height: 8),
                      Text(
                        missingClip == null
                            ? 'Your map header needs an image.'
                            : '${project.clips[missingClip].name} needs a map capture.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.onSurface,
                        ),
                      ),
                      const SizedBox(height: 8),
                      OutlinedButton(
                        onPressed: () => finish(() => onSetup!(missingClip)),
                        child: Text(
                          missingClip == null
                              ? 'Set up header'
                              : 'Set location',
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            FilledButton.icon(
              style: StudioButtonStyles.dockedFilled(context),
              onPressed: !hasClips || busy || needsMap
                  ? null
                  : () => finish(onExport),
              icon: const Icon(Icons.download_outlined, size: 18),
              label: const Text('Export video'),
            ),
            if (onExportPng != null)
              EditorDisclosure(
                title: 'More formats',
                children: [
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: colors.surfaceContainerLowest,
                      border: Border(
                        top: BorderSide(color: colors.outlineVariant),
                      ),
                    ),
                    child: Column(
                      children: [
                        _FormatRow(
                          label: 'Transparent template PNG',
                          tag: 'RGBA · PNG',
                          enabled: !busy && !needsMap,
                          onTap: () => finish(() => onExportPng!(false)),
                        ),
                        _FormatRow(
                          label: 'Full snapshot PNG',
                          tag: 'RGB · PNG',
                          enabled: !busy && !needsMap && hasClips,
                          onTap: () => finish(() => onExportPng!(true)),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _FormatRow extends StatelessWidget {
  final String label;
  final String tag;
  final bool enabled;
  final VoidCallback onTap;

  const _FormatRow({
    required this.label,
    required this.tag,
    required this.enabled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: enabled ? onTap : null,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: colors.outlineVariant)),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: enabled
                        ? colors.onSurface
                        : colors.onSurfaceVariant.withValues(alpha: 0.5),
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                tag,
                style: theme.textTheme.labelSmall?.copyWith(
                  fontSize: 10,
                  color: enabled
                      ? colors.onSurfaceVariant
                      : colors.onSurfaceVariant.withValues(alpha: 0.4),
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
