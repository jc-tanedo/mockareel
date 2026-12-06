import 'package:flutter/material.dart';

/// Subtle top-to-bottom luminance slopes for Adobe-style dark studio panels.
abstract final class StudioGradients {
  static LinearGradient bar(ColorScheme colors) => LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [
      Color.lerp(colors.surfaceContainerLow, colors.surfaceBright, 0.14)!,
      colors.surfaceContainerLow,
    ],
  );

  static LinearGradient activeTab(ColorScheme colors) => LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [
      Color.lerp(colors.surfaceContainerHigh, colors.surfaceBright, 0.16)!,
      colors.surfaceContainerHigh,
    ],
  );

  static LinearGradient panel(ColorScheme colors) => LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [colors.surfaceContainerLow, colors.surface],
  );

  static LinearGradient well(ColorScheme colors) => LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [colors.surfaceDim, colors.surfaceContainerLowest],
  );
}

/// Shared studio AppBar helpers.
abstract final class StudioChrome {
  static Widget appBarBackground(ColorScheme colors) => DecoratedBox(
    decoration: BoxDecoration(gradient: StudioGradients.bar(colors)),
  );
}

/// Edge-to-edge button styles framed by 1px panel dividers with zero gaps.
abstract final class StudioButtonStyles {
  static ButtonStyle dockedFilled(BuildContext context) =>
      FilledButton.styleFrom(
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        minimumSize: const Size(0, 42),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      );

  static ButtonStyle dockedOutlined(BuildContext context) =>
      OutlinedButton.styleFrom(
        backgroundColor: Colors.transparent,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        minimumSize: const Size(0, 42),
        side: BorderSide.none,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      );
}

/// Sharp dark icon square for studio tool headers and About panels.
class StudioAppBadge extends StatelessWidget {
  final double size;

  const StudioAppBadge({super.key, this.size = 26});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: colors.surfaceContainerLowest,
        border: Border.all(color: colors.outlineVariant),
      ),
      child: Icon(
        Icons.movie_filter_rounded,
        size: size * 0.58,
        color: colors.primary,
      ),
    );
  }
}

/// Tab entry for [StudioTabStrip].
class StudioTabItem<T> {
  final T value;
  final String label;
  final Key? itemKey;

  const StudioTabItem({required this.value, required this.label, this.itemKey});
}

/// Docked horizontal panel tab bar matching [EditorNavigation].
class StudioTabStrip<T> extends StatelessWidget {
  final List<StudioTabItem<T>> items;
  final T selected;
  final ValueChanged<T> onSelected;

  const StudioTabStrip({
    super.key,
    required this.items,
    required this.selected,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Material(
      color: colors.surfaceContainerLow,
      child: Ink(
        decoration: BoxDecoration(
          gradient: StudioGradients.bar(colors),
          border: Border(bottom: BorderSide(color: colors.outlineVariant)),
        ),
        child: Row(
          children: [
            for (final item in items)
              Flexible(
                child: Semantics(
                  selected: selected == item.value,
                  button: true,
                  child: InkWell(
                    key: item.itemKey,
                    onTap: () => onSelected(item.value),
                    child: Container(
                      constraints: const BoxConstraints(
                        minHeight: 42,
                        minWidth: 68,
                      ),
                      padding: const EdgeInsets.symmetric(
                        vertical: 8,
                        horizontal: 12,
                      ),
                      decoration: BoxDecoration(
                        gradient: selected == item.value
                            ? StudioGradients.activeTab(colors)
                            : null,
                        border: Border(
                          bottom: BorderSide(
                            color: selected == item.value
                                ? colors.primary
                                : Colors.transparent,
                            width: 2,
                          ),
                        ),
                      ),
                      child: Align(
                        widthFactor: 1,
                        child: Text(
                          item.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelLarge?.copyWith(
                            fontWeight: FontWeight.w600,
                            color: selected == item.value
                                ? colors.primary
                                : colors.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Flat sidebar navigation or filter row with a left selection bar.
class StudioSidebarItem extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;
  final Color? stripeColor;
  final String? trailing;

  const StudioSidebarItem({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
    this.stripeColor,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: Colors.transparent,
        child: Ink(
          decoration: BoxDecoration(
            gradient: selected ? StudioGradients.activeTab(colors) : null,
          ),
          child: InkWell(
            onTap: onTap,
            child: Container(
              constraints: const BoxConstraints(minHeight: 38),
              padding: const EdgeInsetsDirectional.fromSTEB(10, 8, 12, 8),
              decoration: BoxDecoration(
                border: Border(
                  left: BorderSide(
                    color: selected ? colors.primary : Colors.transparent,
                    width: 2,
                  ),
                ),
              ),
              child: Row(
                children: [
                  if (stripeColor != null) ...[
                    Container(width: 3, height: 12, color: stripeColor),
                    const SizedBox(width: 8),
                  ],
                  if (icon != null) ...[
                    Icon(
                      icon,
                      size: 16,
                      color: selected
                          ? colors.primary
                          : colors.onSurfaceVariant,
                    ),
                    const SizedBox(width: 8),
                  ],
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelLarge?.copyWith(
                        fontWeight: selected
                            ? FontWeight.w600
                            : FontWeight.w500,
                        color: selected
                            ? colors.onSurface
                            : colors.onSurfaceVariant,
                      ),
                    ),
                  ),
                  if (trailing != null) ...[
                    const SizedBox(width: 8),
                    Text(
                      trailing!,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: selected
                            ? colors.primary
                            : colors.onSurfaceVariant,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Hairline-divided 2-column label/value property row.
class StudioSpecRow extends StatelessWidget {
  final String label;
  final String value;
  final Color? valueColor;

  const StudioSpecRow({
    super.key,
    required this.label,
    required this.value,
    this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: colors.outlineVariant)),
      ),
      child: Row(
        children: [
          Expanded(
            flex: 2,
            child: Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            flex: 3,
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: theme.textTheme.labelMedium?.copyWith(
                color: valueColor ?? colors.onSurface,
                fontWeight: FontWeight.w600,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Crisp uppercase Adobe panel section header bar.
class StudioSectionHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget? trailing;

  const StudioSectionHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        gradient: StudioGradients.bar(colors),
        border: Border(bottom: BorderSide(color: colors.outlineVariant)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.0,
                    color: colors.onSurfaceVariant,
                  ),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}
