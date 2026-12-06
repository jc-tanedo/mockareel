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
class EditorDisclosure extends StatelessWidget {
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
  Widget build(BuildContext context) {
    final border = _sectionDivider(context);
    return ExpansionTile(
      title: Text(title, style: Theme.of(context).textTheme.labelLarge),
      tilePadding: EdgeInsets.zero,
      childrenPadding: const EdgeInsets.only(bottom: 8),
      minTileHeight: 48,
      shape: border,
      collapsedShape: border,
      expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
      initiallyExpanded: initiallyExpanded,
      children: children,
    );
  }
}

Border _sectionDivider(BuildContext context) => Border(
  top: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
);
