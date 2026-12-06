import 'package:flutter/material.dart';
import '../model/project.dart';
import 'media_frame.dart';

class ClipStrip extends StatelessWidget {
  final ReelProject project;
  final int selectedIndex;
  final ValueChanged<int> onSelectClip;
  final void Function(int index, int delta)? onMoveClip;

  const ClipStrip({
    super.key,
    required this.project,
    required this.selectedIndex,
    required this.onSelectClip,
    this.onMoveClip,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return SizedBox(
      height: 60,
      child: ReorderableListView.builder(
        key: PageStorageKey('clip-strip-${project.id}'),
        scrollDirection: Axis.horizontal,
        buildDefaultDragHandles: false,
        onReorderItem: (from, to) {
          if (from != to) onMoveClip?.call(from, to - from);
        },
        itemCount: project.clips.length,
        itemBuilder: (_, i) {
          final clip = project.clips[i];
          final active = i == selectedIndex;
          final duration =
              '${clip.duration.toStringAsFixed(clip.isGif ? 2 : 1)}s';
          return Padding(
            key: ValueKey(clip.id),
            padding: const EdgeInsetsDirectional.only(end: 5),
            child: SizedBox(
              width: 110,
              child: Material(
                color: active
                    ? colors.secondaryContainer
                    : colors.surfaceContainerHigh,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(5),
                  side: BorderSide(
                    color: active ? colors.primary : colors.outlineVariant,
                  ),
                ),
                borderOnForeground: true,
                clipBehavior: Clip.antiAlias,
                child: Row(
                  children: [
                    Expanded(
                      child: Semantics(
                        label: 'Clip ${i + 1}: ${clip.name}, $duration',
                        selected: active,
                        button: true,
                        onTap: () => onSelectClip(i),
                        excludeSemantics: true,
                        child: Tooltip(
                          message: clip.name,
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              ClipPoster(clip: clip),
                              PositionedDirectional(
                                start: 5,
                                bottom: 5,
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    color: Colors.black87,
                                    borderRadius: BorderRadius.circular(3),
                                  ),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 3,
                                    ),
                                    child: Text(
                                      duration,
                                      style: const TextStyle(
                                        fontSize: 11,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              Material(
                                type: MaterialType.transparency,
                                child: InkWell(onTap: () => onSelectClip(i)),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    if (onMoveClip != null && project.clips.length > 1)
                      ReorderableDragStartListener(
                        index: i,
                        child: Tooltip(
                          message: 'Reorder ${clip.name}',
                          child: Container(
                            width: 48,
                            height: double.infinity,
                            color: Colors.transparent,
                            child: Icon(
                              Icons.drag_indicator,
                              size: 18,
                              color: active
                                  ? colors.onSecondaryContainer
                                  : colors.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
