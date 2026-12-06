import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../model/project.dart';
import 'media_frame.dart';

/// Reorderable clip blocks scaled to the same ruler as playback.
class ClipStrip extends StatelessWidget {
  final ReelProject project;
  final ScrollController controller;
  final List<double> starts;
  final double pixelsPerSecond;
  final int selectedIndex;
  final ValueChanged<int> onSelectClip;
  final void Function(int index, int delta)? onMoveClip;

  const ClipStrip({
    super.key,
    required this.project,
    required this.controller,
    required this.starts,
    required this.pixelsPerSecond,
    required this.selectedIndex,
    required this.onSelectClip,
    required this.onMoveClip,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final label = Theme.of(context).textTheme.labelSmall;
    final duration = project.duration;
    Widget gap(double seconds, String name) {
      final width = math.max(0.0, seconds) * pixelsPerSecond;
      return SizedBox(
        width: width,
        child: width < 68
            ? null
            : Center(
                child: Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: label?.copyWith(color: colors.onSurfaceVariant),
                ),
              ),
      );
    }

    return ReorderableListView.builder(
      key: PageStorageKey('clip-strip-${project.id}'),
      scrollController: controller,
      scrollDirection: Axis.horizontal,
      buildDefaultDragHandles: false,
      header: gap(starts.first, 'Opening'),
      onReorderItem: (from, to) {
        if (from != to) onMoveClip?.call(from, to - from);
      },
      itemCount: project.clips.length,
      itemBuilder: (_, index) {
        final clip = project.clips[index];
        final active = index == selectedIndex;
        final width = clip.duration * pixelsPerSecond;
        final last = index == project.clips.length - 1;
        final nextStart = last ? duration : starts[index + 1];
        final clipDuration =
            '${clip.duration.toStringAsFixed(clip.isGif ? 2 : 1)}s';
        final canDrag =
            width >= 70 && onMoveClip != null && project.clips.length > 1;
        return Row(
          key: ValueKey(clip.id),
          children: [
            SizedBox(
              width: width,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Material(
                  color: active
                      ? colors.primaryContainer
                      : colors.surfaceContainerHigh,
                  shape: RoundedRectangleBorder(
                    side: BorderSide(
                      color: active ? colors.primary : colors.outlineVariant,
                    ),
                  ),
                  clipBehavior: Clip.hardEdge,
                  child: Row(
                    children: [
                      Expanded(
                        child: Semantics(
                          label:
                              'Clip ${index + 1}: ${clip.name}, $clipDuration',
                          selected: active,
                          button: true,
                          onTap: () => onSelectClip(index),
                          excludeSemantics: true,
                          child: Tooltip(
                            message: clip.name,
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                if (width >= 52)
                                  Row(
                                    children: [
                                      SizedBox(
                                        width: 27,
                                        height: double.infinity,
                                        child: ClipPoster(clip: clip),
                                      ),
                                      Expanded(
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 6,
                                          ),
                                          child: Text(
                                            clip.name,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: label?.copyWith(
                                              color: active
                                                  ? colors.onPrimaryContainer
                                                  : colors.onSurface,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                Material(
                                  type: MaterialType.transparency,
                                  child: InkWell(
                                    onTap: () => onSelectClip(index),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      if (canDrag)
                        ReorderableDragStartListener(
                          index: index,
                          child: Tooltip(
                            message: 'Reorder ${clip.name}',
                            child: Container(
                              width: 40,
                              height: double.infinity,
                              color: Colors.transparent,
                              child: Icon(
                                Icons.drag_indicator,
                                size: 16,
                                color: active
                                    ? colors.onPrimaryContainer
                                    : colors.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            gap(
              nextStart - starts[index] - clip.duration,
              last ? 'Ending' : 'Transition',
            ),
          ],
        );
      },
    );
  }
}
