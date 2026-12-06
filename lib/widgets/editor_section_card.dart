import 'package:flutter/material.dart';

/// A flat inspector section with the same inset and divider as its peers.
class EditorSectionCard extends StatelessWidget {
  final Widget title;
  final Widget? subtitle;
  final List<Widget> children;
  final double spacing;
  final bool embedded;

  const EditorSectionCard({
    super.key,
    required this.title,
    this.subtitle,
    required this.children,
    this.spacing = 4,
    this.embedded = false,
  });

  @override
  Widget build(BuildContext context) {
    final group = EditorControlGroup(
      title: Semantics(header: true, child: title),
      subtitle: subtitle,
      spacing: spacing,
      children: children,
    );
    if (embedded) return group;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(border: _sectionDivider(context)),
      child: group,
    );
  }
}

/// A subordinate group within a section.
class EditorControlGroup extends StatelessWidget {
  final Widget title;
  final Widget? subtitle;
  final List<Widget> children;
  final double spacing;

  const EditorControlGroup({
    super.key,
    required this.title,
    this.subtitle,
    required this.children,
    this.spacing = 4,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        DefaultTextStyle.merge(
          style: theme.textTheme.labelLarge!.copyWith(
            fontWeight: FontWeight.w600,
          ),
          child: title,
        ),
        if (subtitle != null)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: DefaultTextStyle.merge(
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
              child: subtitle!,
            ),
          ),
        const SizedBox(height: 6),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          spacing: spacing,
          children: children,
        ),
      ],
    );
  }
}

/// Secondary inspector properties grouped under a descriptive header.
class EditorDisclosure extends StatefulWidget {
  final String title;
  final List<Widget> children;
  final bool initiallyExpanded;

  const EditorDisclosure({
    super.key,
    required this.title,
    required this.children,
    this.initiallyExpanded = false,
  });

  @override
  State<EditorDisclosure> createState() => _EditorDisclosureState();
}

class _EditorDisclosureState extends State<EditorDisclosure> {
  final _expansion = ExpansibleController();

  @override
  void dispose() {
    _expansion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final border = _sectionDivider(context);
    return ListTileTheme.merge(
      minLeadingWidth: 18,
      horizontalTitleGap: 6,
      child: ExpansionTile(
        controller: _expansion,
        title: Text(widget.title, style: theme.textTheme.labelLarge),
        leading: ListenableBuilder(
          listenable: _expansion,
          builder: (context, child) => AnimatedRotation(
            duration: const Duration(milliseconds: 150),
            turns: _expansion.isExpanded ? .25 : 0,
            child: child,
          ),
          child: const Icon(Icons.arrow_right, size: 18),
        ),
        tilePadding: const EdgeInsetsDirectional.only(start: 6, end: 8),
        // Keep indented properties on the same value column as their peers.
        childrenPadding: const EdgeInsetsDirectional.only(
          start: 30,
          end: 20,
          bottom: 6,
        ),
        controlAffinity: ListTileControlAffinity.leading,
        minTileHeight: 44,
        backgroundColor: colors.surfaceContainerLow,
        collapsedBackgroundColor: colors.surfaceContainerLow,
        shape: border,
        collapsedShape: border,
        expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
        initiallyExpanded: widget.initiallyExpanded,
        children: widget.children,
      ),
    );
  }
}

Border _sectionDivider(BuildContext context) => Border(
  top: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
);
