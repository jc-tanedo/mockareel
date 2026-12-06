import 'package:flutter/material.dart';

import 'editor_timeline.dart';
import 'studio_chrome.dart';

typedef EditorPreviewBuilder =
    Widget Function(
      double maxHeight, {
      required List<Widget> actions,
      required bool showScrubber,
    });

/// A stable preview stage and a separate scrolling inspector,
/// like a media editor.
class EditorWorkspace extends StatefulWidget {
  final EditorPreviewBuilder previewBuilder;
  final Widget inspector;
  final Widget? inspectorTabs;
  final Widget? previewAction;
  final EditorTimeline? timeline;
  final String hint;
  final bool hasPlaybackControls, keyboardVisible;
  final double previewFraction;
  const EditorWorkspace({
    super.key,
    required this.previewBuilder,
    required this.inspector,
    this.inspectorTabs,
    this.previewAction,
    this.timeline,
    this.hint = 'Preview',
    this.hasPlaybackControls = true,
    this.keyboardVisible = false,
    this.previewFraction = .37,
  });
  @override
  State<EditorWorkspace> createState() => _EditorWorkspaceState();

  static bool timelineVisibleOf(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<_TimelineVisibility>()
          ?.visible ??
      false;
}

class _TimelineVisibility extends InheritedWidget {
  final bool visible;

  const _TimelineVisibility({required this.visible, required super.child});

  @override
  bool updateShouldNotify(_TimelineVisibility oldWidget) =>
      oldWidget.visible != visible;
}

class _EditorWorkspaceState extends State<EditorWorkspace> {
  bool _expanded = false;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return SafeArea(
      top: false,
      child: LayoutBuilder(
        builder: (context, bounds) {
          final keyboard =
              widget.keyboardVisible ||
              MediaQuery.viewInsetsOf(context).bottom > 0;
          final wide = bounds.maxWidth >= 680;
          final hidePreview = keyboard || bounds.maxHeight < (wide ? 160 : 260);
          final showTimeline =
              widget.timeline != null &&
              !hidePreview &&
              !_expanded &&
              bounds.maxHeight >= (wide ? 285 : 400);
          final stageHeight = _expanded
              ? bounds.maxHeight
              : (bounds.maxHeight *
                        (showTimeline ? .32 : widget.previewFraction))
                    .clamp(150.0, 380.0);
          final actions = [
            if (widget.previewAction != null) widget.previewAction!,
            if (widget.hasPlaybackControls || !wide)
              IconButton(
                tooltip: _expanded ? 'Show editing controls' : 'Expand preview',
                iconSize: 18,
                color: colors.onSurfaceVariant,
                onPressed: () => setState(() => _expanded = !_expanded),
                icon: Icon(
                  _expanded ? Icons.close_fullscreen : Icons.open_in_full,
                ),
              ),
          ];
          Widget stage() => DecoratedBox(
            decoration: BoxDecoration(gradient: StudioGradients.well(colors)),
            child: LayoutBuilder(
              builder: (context, stageBounds) {
                final height =
                    (stageBounds.maxHeight - kMinInteractiveDimension - 4)
                        .clamp(0.0, 900.0);
                final preview = widget.previewBuilder(
                  height,
                  actions: actions,
                  showScrubber: !showTimeline,
                );
                if (widget.hasPlaybackControls) return preview;
                return Column(
                  children: [
                    DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: StudioGradients.bar(colors),
                        border: Border(
                          bottom: BorderSide(color: colors.outlineVariant),
                        ),
                      ),
                      child: SizedBox(
                        height: kMinInteractiveDimension,
                        child: Row(
                          children: [
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsetsDirectional.only(
                                  start: 8,
                                ),
                                child: Text(
                                  widget.hint,
                                  style: theme.textTheme.labelMedium,
                                ),
                              ),
                            ),
                            ...actions,
                          ],
                        ),
                      ),
                    ),
                    Expanded(child: Center(child: preview)),
                  ],
                );
              },
            ),
          );
          final sideBySide = wide && !keyboard;
          final showInspector = !_expanded || hidePreview;
          // Keep one Flex and a stable inspector element while the
          // keyboard changes orientation. Replacing Row with Column
          // recreates focused text fields.
          final panels = Flex(
            direction: sideBySide ? Axis.horizontal : Axis.vertical,
            children: [
              if (sideBySide && !hidePreview)
                Expanded(flex: 5, child: stage())
              else if (!hidePreview)
                SizedBox(height: stageHeight, child: stage()),
              if (!sideBySide && showTimeline) widget.timeline!,
              if (sideBySide && showInspector && !hidePreview)
                const VerticalDivider(width: 1)
              else if (!sideBySide && showInspector && !hidePreview)
                const Divider(height: 1),
              if (showInspector)
                Expanded(
                  key: const ValueKey('workspace-inspector'),
                  flex: sideBySide ? 4 : 1,
                  child: Column(
                    children: [
                      if (!keyboard && widget.inspectorTabs != null)
                        widget.inspectorTabs!,
                      Expanded(
                        key: const ValueKey('inspector-content'),
                        child: _TimelineVisibility(
                          visible: showTimeline,
                          child: widget.inspector,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          );
          return Column(
            children: [
              Expanded(child: panels),
              if (sideBySide && showTimeline) widget.timeline!,
            ],
          );
        },
      ),
    );
  }
}
