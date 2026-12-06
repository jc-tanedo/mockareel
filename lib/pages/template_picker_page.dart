import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../widgets/studio_chrome.dart';

class _TemplateSpec {
  final String id;
  final String title;
  final String subtitle;
  final String badgeLabel;
  final Color stripeColor;
  final IconData icon;
  final Color accent;

  const _TemplateSpec({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.badgeLabel,
    required this.stripeColor,
    required this.icon,
    required this.accent,
  });
}

const _templates = [
  _TemplateSpec(
    id: 'maps-place',
    title: 'Maps place story',
    subtitle: 'Pins, places & memories',
    badgeLabel: 'MAPS',
    stripeColor: Color(0xff5ea89b),
    icon: Icons.map_outlined,
    accent: Color(0xffb2d7cb),
  ),
  _TemplateSpec(
    id: 'tiktok-feed',
    title: 'TikTok FYP scroll',
    subtitle: 'Search, swipe & tell a story',
    badgeLabel: 'FYP',
    stripeColor: Color(0xff9d86e8),
    icon: Icons.swipe_up_outlined,
    accent: mint,
  ),
  _TemplateSpec(
    id: 'streetview-3d',
    title: 'Streetview 3D',
    subtitle: 'Building orbits & photo walks',
    badgeLabel: 'SV 3D',
    stripeColor: Color(0xffd99262),
    icon: Icons.view_in_ar,
    accent: Color(0xffefb58f),
  ),
  _TemplateSpec(
    id: 'streetview',
    title: 'Streetview journey',
    subtitle: 'Maps, moments & movement',
    badgeLabel: 'SV',
    stripeColor: Color(0xff59a6c8),
    icon: Icons.streetview,
    accent: Color(0xff8bd3dd),
  ),
];

class TemplatePickerPage extends StatelessWidget {
  const TemplatePickerPage({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: kMinInteractiveDimension,
        flexibleSpace: StudioChrome.appBarBackground(colors),
        title: const Text('Choose a template'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 14),
            child: Text(
              'PRESETS',
              style: theme.textTheme.labelSmall?.copyWith(
                fontSize: 10,
                letterSpacing: 0.9,
                color: colors.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            decoration: BoxDecoration(
              gradient: StudioGradients.bar(colors),
              border: Border(bottom: BorderSide(color: colors.outlineVariant)),
            ),
            child: Row(
              children: [
                Container(
                  constraints: const BoxConstraints(minHeight: 40),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    gradient: StudioGradients.activeTab(colors),
                    border: Border(
                      right: BorderSide(color: colors.outlineVariant),
                      bottom: BorderSide(color: colors.primary, width: 2),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Templates',
                        style: theme.textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.w600,
                          color: colors.onSurface,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 1,
                        ),
                        decoration: BoxDecoration(
                          color: colors.surfaceContainerLowest,
                          border: Border.all(color: colors.outlineVariant),
                        ),
                        child: Text(
                          '${_templates.length}',
                          style: theme.textTheme.labelSmall?.copyWith(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: colors.primary,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Text(
                      '1080 × 1920 · 60 fps',
                      textAlign: TextAlign.end,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall?.copyWith(
                        fontSize: 11,
                        color: colors.onSurfaceVariant,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: DecoratedBox(
              decoration: BoxDecoration(gradient: StudioGradients.well(colors)),
              child: LayoutBuilder(
                builder: (context, bounds) {
                  final cols = bounds.maxWidth >= 1000
                      ? 4
                      : bounds.maxWidth >= 650
                      ? 3
                      : 2;
                  return GridView.count(
                    padding: EdgeInsets.zero,
                    crossAxisCount: cols,
                    crossAxisSpacing: 1,
                    mainAxisSpacing: 1,
                    childAspectRatio: bounds.maxWidth >= 650 ? 0.68 : 0.62,
                    children: [
                      for (final spec in _templates)
                        _TemplateTile(
                          spec: spec,
                          onTap: () => Navigator.pop(context, spec.id),
                        ),
                    ],
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TemplateTile extends StatelessWidget {
  final _TemplateSpec spec;
  final VoidCallback onTap;

  const _TemplateTile({required this.spec, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final feed = spec.id == 'tiktok-feed';
    final street = spec.id.startsWith('streetview');

    return Material(
      color: Colors.transparent,
      child: Ink(
        decoration: BoxDecoration(gradient: StudioGradients.panel(colors)),
        child: InkWell(
          onTap: onTap,
          child: Container(
            decoration: BoxDecoration(
              border: Border.all(color: colors.outlineVariant),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: ClipRect(
                    child: ColoredBox(
                      color: colors.surfaceContainerLowest,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          Center(
                            child: AspectRatio(
                              aspectRatio: 9 / 16,
                              child: _MiniTemplateCanvas(
                                spec: spec,
                                feed: feed,
                                street: street,
                              ),
                            ),
                          ),
                          Positioned(
                            top: 6,
                            left: 6,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 5,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xd9090909),
                                border: Border.all(
                                  color: colors.outlineVariant,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 3,
                                    height: 10,
                                    color: spec.stripeColor,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    spec.badgeLabel,
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      fontSize: 9,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 0.6,
                                      color: colors.onSurface,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          Positioned(
                            bottom: 6,
                            right: 6,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 5,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xd9090909),
                                border: Border.all(
                                  color: colors.outlineVariant,
                                ),
                              ),
                              child: Text(
                                '9:16',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                  color: colors.primary,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                Divider(height: 1, color: colors.outlineVariant),
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 6, 8, 7),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        spec.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.w600,
                          color: colors.onSurface,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        spec.subtitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontSize: 11,
                          color: colors.onSurfaceVariant,
                          height: 1.3,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MiniTemplateCanvas extends StatelessWidget {
  final _TemplateSpec spec;
  final bool feed;
  final bool street;

  const _MiniTemplateCanvas({
    required this.spec,
    required this.feed,
    required this.street,
  });

  @override
  Widget build(BuildContext context) {
    final accent = spec.accent;
    final icon = spec.icon;
    return FittedBox(
      fit: BoxFit.contain,
      child: SizedBox(
        width: 144,
        height: 256,
        child: Stack(
          children: [
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: feed
                        ? const [Color(0xff5a3e75), Color(0xff1e3c55)]
                        : street
                        ? const [Color(0xff233a54), Color(0xff15222e)]
                        : const [Color(0xff80b5a9), Color(0xff364f54)],
                  ),
                ),
              ),
            ),
            if (feed) ...[
              const Positioned(
                top: 28,
                left: 12,
                child: Text(
                  'Following   For You',
                  style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold),
                ),
              ),
              Positioned.fill(
                child: Center(child: Icon(icon, size: 40, color: accent)),
              ),
              const Positioned(
                bottom: 36,
                left: 10,
                child: Text(
                  '@yourstory\nYour moment. Your feed.',
                  style: TextStyle(fontSize: 9, height: 1.45),
                ),
              ),
              const Positioned(
                bottom: 10,
                left: 10,
                right: 10,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Icon(Icons.home, size: 13),
                    Icon(Icons.add_box, size: 15),
                    Icon(Icons.person, size: 13),
                  ],
                ),
              ),
            ] else if (street) ...[
              Positioned(
                top: 28,
                left: 10,
                right: 10,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black45,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.threesixty, size: 11, color: Colors.white70),
                      SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          'Street View',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 9),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Positioned.fill(
                child: Center(child: Icon(icon, size: 38, color: accent)),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: 60,
                child: Container(
                  padding: const EdgeInsets.all(9),
                  decoration: const BoxDecoration(
                    color: Color(0xff18191c),
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(14),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Text(
                        'Dropped pin',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: accent,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Text(
                          'Directions',
                          style: TextStyle(
                            fontSize: 8,
                            color: Color(0xff00333c),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ] else ...[
              Positioned(
                top: 30,
                left: 20,
                child: Icon(Icons.location_on, color: accent, size: 32),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: 120,
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: const BoxDecoration(
                    color: Color(0xfff5f6f7),
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(14),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Your favorite place',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10,
                          color: Colors.black,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const Text(
                        '4.9 ★',
                        style: TextStyle(fontSize: 8, color: Colors.black54),
                      ),
                      const SizedBox(height: 7),
                      Expanded(
                        child: Row(
                          children: [
                            Expanded(
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  color: accent,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  color: const Color(0xffd0b69b),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 7),
                      const Text(
                        'A place worth sharing',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 8, color: Colors.black54),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
