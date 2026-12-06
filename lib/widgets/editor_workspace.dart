import 'package:flutter/material.dart';

/// A stable preview stage and a separate scrolling inspector,
/// like a media editor.
class EditorWorkspace extends StatefulWidget {
  final Widget Function(double maxHeight) previewBuilder;
  final Widget inspector;
  final Widget? inspectorTabs;
  final Widget? previewAction;
  final String hint;
  final bool hasPlaybackControls, keyboardVisible;
  final double previewFraction;
  const EditorWorkspace({
    super.key,
    required this.previewBuilder,
    required this.inspector,
    this.inspectorTabs,
    this.previewAction,
    this.hint = 'Preview',
    this.hasPlaybackControls = true,
    this.keyboardVisible = false,
    this.previewFraction = .37,
  });
  @override
  State<EditorWorkspace> createState() => _EditorWorkspaceState();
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
          final hidePreview = keyboard || (!wide && bounds.maxHeight < 260);
          final stageHeight = wide
              ? bounds.maxHeight
              : _expanded
              ? bounds.maxHeight
              : (bounds.maxHeight * widget.previewFraction).clamp(150.0, 380.0);
          Widget stage() => ColoredBox(
            color: colors.surfaceContainerLowest,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 2, 12, 4),
              child: Column(
                children: [
                  SizedBox(
                    height: 48,
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            widget.hint,
                            style: theme.textTheme.labelLarge,
                          ),
                        ),
                        if (widget.previewAction != null) widget.previewAction!,
                        if (!wide)
                          IconButton(
                            tooltip: _expanded
                                ? 'Show editing controls'
                                : 'Expand preview',
                            padding: EdgeInsets.zero,
                            iconSize: 18,
                            color: colors.onSurfaceVariant,
                            onPressed: () =>
                                setState(() => _expanded = !_expanded),
                            icon: Icon(
                              _expanded
                                  ? Icons.close_fullscreen
                                  : Icons.open_in_full,
                            ),
                          ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Center(
                      child: widget.previewBuilder(
                        (stageHeight - (widget.hasPlaybackControls ? 108 : 56))
                            .clamp(0.0, 900.0),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
          final sideBySide = wide && !keyboard;
          // Keep one Flex and a stable inspector element while the
          // keyboard changes orientation. Replacing Row with Column
          // recreates focused text fields.
          return Flex(
            direction: sideBySide ? Axis.horizontal : Axis.vertical,
            children: [
              if (sideBySide)
                Expanded(flex: 5, child: stage())
              else if (!hidePreview)
                SizedBox(height: stageHeight, child: stage()),
              if (sideBySide)
                const VerticalDivider(width: 1)
              else if (!_expanded || hidePreview)
                const Divider(height: 1),
              if (sideBySide || !_expanded || hidePreview)
                Expanded(
                  key: const ValueKey('workspace-inspector'),
                  flex: sideBySide ? 4 : 1,
                  child: Column(
                    children: [
                      if (!keyboard && widget.inspectorTabs != null)
                        widget.inspectorTabs!,
                      Expanded(
                        key: const ValueKey('inspector-content'),
                        child: widget.inspector,
                      ),
                    ],
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
