import 'package:flutter/material.dart';

import '../model/project.dart';
import 'clip_strip.dart';

/// Keeps clip selection and actions visible above the scrolling properties.
class ClipInspectorLayout extends StatelessWidget {
  final ReelProject project;
  final int selectedIndex;
  final String summary;
  final bool importing;
  final VoidCallback onAddMedia;
  final ValueChanged<int> onSelect;
  final void Function(int index, int delta) onMove;
  final Widget? action;
  final Widget child;

  const ClipInspectorLayout({
    super.key,
    required this.project,
    required this.selectedIndex,
    required this.summary,
    required this.importing,
    required this.onAddMedia,
    required this.onSelect,
    required this.onMove,
    required this.child,
    this.action,
  });

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, bounds) {
      final clips = project.clips;
      final compact =
          bounds.maxHeight < 220 || MediaQuery.viewInsetsOf(context).bottom > 0;
      final theme = Theme.of(context);
      return Column(
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(12, 0, 4, 0),
            child: Row(
              children: [
                Expanded(
                  child: compact && clips.length > 1
                      ? DropdownButton<int>(
                          value: selectedIndex,
                          isExpanded: true,
                          underline: const SizedBox.shrink(),
                          items: [
                            for (var i = 0; i < clips.length; i++)
                              DropdownMenuItem(
                                value: i,
                                child: Text(
                                  clips[i].name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                          ],
                          onChanged: (index) => onSelect(index!),
                        )
                      : Text(
                          summary,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                ),
                if (clips.length > 1)
                  PopupMenuButton<int>(
                    tooltip: 'Clip order',
                    enabled: !importing,
                    icon: const Icon(Icons.swap_horiz, size: 20),
                    onSelected: (delta) => onMove(selectedIndex, delta),
                    itemBuilder: (_) => [
                      PopupMenuItem(
                        enabled: selectedIndex > 0,
                        value: -1,
                        child: const Text('Move earlier'),
                      ),
                      PopupMenuItem(
                        enabled: selectedIndex < clips.length - 1,
                        value: 1,
                        child: const Text('Move later'),
                      ),
                    ],
                  ),
                if (action != null) action!,
                TextButton.icon(
                  onPressed: importing ? null : onAddMedia,
                  icon: const Icon(Icons.add, size: 18),
                  label: Text(importing ? 'Importing…' : 'Add media'),
                ),
              ],
            ),
          ),
          if (!compact && clips.isNotEmpty)
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(12, 0, 7, 4),
              child: ClipStrip(
                project: project,
                selectedIndex: selectedIndex,
                onSelectClip: onSelect,
                onMoveClip: importing ? null : onMove,
              ),
            ),
          Expanded(key: const ValueKey('clip-properties'), child: child),
        ],
      );
    },
  );
}
