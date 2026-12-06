import 'package:flutter/material.dart';

import '../model/project.dart';
import 'editor_workspace.dart';
import 'studio_chrome.dart';

/// Pins clip actions and provides a picker when the timeline is hidden.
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
  Widget build(BuildContext context) {
    final clips = project.clips;
    final compact = !EditorWorkspace.timelineVisibleOf(context);
    final theme = Theme.of(context);
    final selected = clips.isEmpty ? null : clips[selectedIndex];
    final clipSummary = Text(
      summary,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: theme.textTheme.labelSmall?.copyWith(
        color: theme.colorScheme.onSurfaceVariant,
      ),
    );
    final colors = theme.colorScheme;
    return Column(
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: StudioGradients.bar(colors),
            border: Border(bottom: BorderSide(color: colors.outlineVariant)),
          ),
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(8, 0, 2, 0),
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
                          onChanged: (index) {
                            if (index != null) onSelect(index);
                          },
                        )
                      : selected == null
                      ? clipSummary
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Semantics(
                              container: true,
                              header: true,
                              excludeSemantics: true,
                              label: 'Selected clip: ${selected.name}',
                              child: Text(
                                selected.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.labelLarge,
                              ),
                            ),
                            clipSummary,
                          ],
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
        ),
        Expanded(key: const ValueKey('clip-properties'), child: child),
      ],
    );
  }
}
