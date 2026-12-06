import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../model/m3_motion.dart';
import '../theme/app_theme.dart';
import '../widgets/maps_key_dialog.dart';
import '../widgets/studio_chrome.dart';

enum _SettingsCategory { appearance, integrations, about }

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  final Future<String?> _version = const MethodChannel(
    'dev.mockareel/export-session',
  ).invokeMethod<String>('version').catchError((Object _) => null);

  _SettingsCategory _category = _SettingsCategory.appearance;
  MapsAdvancedSettings? _mapsSettings;

  @override
  void initState() {
    super.initState();
    _loadMapsSettings();
  }

  Future<void> _loadMapsSettings() async {
    final loaded = await MapsAdvancedSettings.load().catchError(
      (Object _) => const MapsAdvancedSettings(''),
    );
    if (!mounted) return;
    setState(() => _mapsSettings = loaded);
  }

  Future<void> _openMapsSettings() async {
    final current = await MapsAdvancedSettings.load().catchError(
      (Object _) => const MapsAdvancedSettings(''),
    );
    if (!mounted) return;
    final updated = await MapsAdvancedSettings.show(
      context,
      initialKey: current.key,
      useApiHeaders: current.useApiHeaders,
    );
    if (updated != null) {
      await updated.save();
      if (!mounted) return;
      setState(() => _mapsSettings = updated);
    }
  }

  String get _paneTitle => switch (_category) {
    _SettingsCategory.appearance => 'Interface & Accent',
    _SettingsCategory.integrations => 'Google Maps API',
    _SettingsCategory.about => 'About Mockareel',
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: kMinInteractiveDimension,
        flexibleSpace: StudioChrome.appBarBackground(colors),
        title: const Text('Settings'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 14),
            child: Text(
              'PREFERENCES',
              style: theme.textTheme.labelSmall?.copyWith(
                fontSize: 10,
                letterSpacing: 0.9,
                color: colors.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
      body: ValueListenableBuilder<AppThemePreset>(
        valueListenable: AppThemeController.instance,
        builder: (context, activePreset, _) {
          return LayoutBuilder(
            builder: (context, bounds) {
              final wide = bounds.maxWidth >= 680;
              if (wide) {
                return Row(
                  children: [
                    SizedBox(width: 192, child: _buildSidebar(theme, colors)),
                    const VerticalDivider(width: 1),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _buildPaneHeader(theme, colors),
                          Expanded(
                            child: _buildActivePane(
                              theme,
                              colors,
                              activePreset,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  StudioTabStrip<_SettingsCategory>(
                    selected: _category,
                    onSelected: (value) => setState(() => _category = value),
                    items: const [
                      StudioTabItem(
                        value: _SettingsCategory.appearance,
                        label: 'Appearance',
                        itemKey: ValueKey('settings-nav-appearance'),
                      ),
                      StudioTabItem(
                        value: _SettingsCategory.integrations,
                        label: 'Integrations',
                        itemKey: ValueKey('settings-nav-integrations'),
                      ),
                      StudioTabItem(
                        value: _SettingsCategory.about,
                        label: 'About',
                        itemKey: ValueKey('settings-nav-about'),
                      ),
                    ],
                  ),
                  Expanded(
                    child: _buildActivePane(theme, colors, activePreset),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildSidebar(ThemeData theme, ColorScheme colors) {
    return DecoratedBox(
      decoration: BoxDecoration(gradient: StudioGradients.panel(colors)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const StudioSectionHeader(title: 'Categories'),
          Expanded(
            child: ListView(
              padding: EdgeInsets.zero,
              children: [
                StudioSidebarItem(
                  key: const ValueKey('settings-nav-appearance'),
                  label: 'Appearance',
                  icon: Icons.palette_outlined,
                  selected: _category == _SettingsCategory.appearance,
                  onTap: () =>
                      setState(() => _category = _SettingsCategory.appearance),
                ),
                StudioSidebarItem(
                  key: const ValueKey('settings-nav-integrations'),
                  label: 'Integrations',
                  icon: Icons.extension_outlined,
                  selected: _category == _SettingsCategory.integrations,
                  onTap: () => setState(
                    () => _category = _SettingsCategory.integrations,
                  ),
                ),
                StudioSidebarItem(
                  key: const ValueKey('settings-nav-about'),
                  label: 'About',
                  icon: Icons.info_outline,
                  selected: _category == _SettingsCategory.about,
                  onTap: () =>
                      setState(() => _category = _SettingsCategory.about),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'BUILD',
                  style: theme.textTheme.labelSmall?.copyWith(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.0,
                    color: colors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 2),
                FutureBuilder<String?>(
                  future: _version,
                  builder: (context, snapshot) => Text(
                    snapshot.data == null ? 'Local build' : 'v${snapshot.data}',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: colors.onSurface,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPaneHeader(ThemeData theme, ColorScheme colors) {
    return Container(
      height: 40,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      alignment: Alignment.centerLeft,
      decoration: BoxDecoration(
        gradient: StudioGradients.bar(colors),
        border: Border(bottom: BorderSide(color: colors.outlineVariant)),
      ),
      child: Text(
        _paneTitle,
        style: theme.textTheme.titleSmall?.copyWith(
          fontWeight: FontWeight.w600,
          color: colors.onSurface,
        ),
      ),
    );
  }

  Widget _buildActivePane(
    ThemeData theme,
    ColorScheme colors,
    AppThemePreset activePreset,
  ) {
    return ListView(
      padding: EdgeInsets.zero,
      children: switch (_category) {
        _SettingsCategory.appearance => _buildAppearancePane(
          theme,
          colors,
          activePreset,
        ),
        _SettingsCategory.integrations => _buildIntegrationsPane(theme, colors),
        _SettingsCategory.about => _buildAboutPane(theme, colors),
      },
    );
  }

  List<Widget> _buildAppearancePane(
    ThemeData theme,
    ColorScheme colors,
    AppThemePreset activePreset,
  ) {
    return [
      _MiniWorkspacePreview(colors: colors, theme: theme),
      const StudioSectionHeader(title: 'Color theme'),
      DecoratedBox(
        decoration: BoxDecoration(gradient: StudioGradients.panel(colors)),
        child: Column(
          children: [
            for (final preset in AppThemePreset.values) ...[
              _ThemePresetRow(
                preset: preset,
                selected: preset == activePreset,
                onSelect: () => AppThemeController.instance.setPreset(preset),
              ),
              Divider(height: 1, color: colors.outlineVariant),
            ],
          ],
        ),
      ),
      const StudioSectionHeader(title: 'Interface tokens'),
      DecoratedBox(
        decoration: BoxDecoration(gradient: StudioGradients.panel(colors)),
        child: Column(
          children: [
            const StudioSpecRow(label: 'Workspace', value: 'Neutral Dark'),
            StudioSpecRow(
              label: 'Accent hex',
              value: _formatHex(activePreset.primary),
              valueColor: colors.primary,
            ),
            const StudioSpecRow(label: 'Corner geometry', value: 'Sharp 0 px'),
          ],
        ),
      ),
    ];
  }

  List<Widget> _buildIntegrationsPane(ThemeData theme, ColorScheme colors) {
    final hasKey = _mapsSettings?.key.trim().isNotEmpty ?? false;
    final usesApiHeaders = hasKey && (_mapsSettings?.useApiHeaders ?? false);
    return [
      const StudioSectionHeader(title: 'Google Maps connection'),
      DecoratedBox(
        decoration: BoxDecoration(gradient: StudioGradients.panel(colors)),
        child: Column(
          children: [
            StudioSpecRow(
              label: 'API key',
              value: hasKey ? 'Configured' : 'Not set',
              valueColor: hasKey ? colors.primary : colors.onSurfaceVariant,
            ),
            StudioSpecRow(
              label: 'Map headers',
              value: usesApiHeaders ? 'Static Maps API' : 'Browser capture',
            ),
            const StudioSpecRow(
              label: 'Supported APIs',
              value: 'Places (New), Maps Static, Map Tiles',
            ),
          ],
        ),
      ),
      Container(
        decoration: BoxDecoration(
          gradient: StudioGradients.bar(colors),
          border: Border(bottom: BorderSide(color: colors.outlineVariant)),
        ),
        child: OutlinedButton.icon(
          style: StudioButtonStyles.dockedOutlined(context),
          onPressed: _openMapsSettings,
          icon: const Icon(Icons.key_outlined, size: 17),
          label: const Text('Configure Google Maps API'),
        ),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Text(
          'Keys are stored in app-private preferences on this device only and '
          'are excluded from project backups.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: colors.onSurfaceVariant,
            height: 1.45,
          ),
        ),
      ),
    ];
  }

  List<Widget> _buildAboutPane(ThemeData theme, ColorScheme colors) {
    return [
      Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          gradient: StudioGradients.panel(colors),
          border: Border(bottom: BorderSide(color: colors.outlineVariant)),
        ),
        child: Row(
          children: [
            const StudioAppBadge(size: 40),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Mockareel',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: colors.onSurface,
                    ),
                  ),
                  const SizedBox(height: 2),
                  FutureBuilder<String?>(
                    future: _version,
                    builder: (context, snapshot) => Text(
                      snapshot.data == null
                          ? 'Local build'
                          : 'Version ${snapshot.data}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      DecoratedBox(
        decoration: BoxDecoration(gradient: StudioGradients.panel(colors)),
        child: const Column(
          children: [
            StudioSpecRow(
              label: 'Export rate',
              value: '${M3Motion.exportFps} fps',
            ),
            StudioSpecRow(
              label: 'Archive format',
              value: 'Version 2 (.mockareel)',
            ),
            StudioSpecRow(
              label: 'Templates',
              value: 'Maps, Feed, Street View, 3D',
            ),
          ],
        ),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Text(
          'Create vertical reels featuring Google Maps places, Street View '
          'journeys, 3D building orbits, and mobile feed stories.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: colors.onSurfaceVariant,
            height: 1.45,
          ),
        ),
      ),
    ];
  }
}

class _MiniWorkspacePreview extends StatelessWidget {
  final ColorScheme colors;
  final ThemeData theme;

  const _MiniWorkspacePreview({required this.colors, required this.theme});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 50,
      decoration: BoxDecoration(
        gradient: StudioGradients.well(colors),
        border: Border(bottom: BorderSide(color: colors.outlineVariant)),
      ),
      child: Row(
        children: [
          Container(
            height: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              gradient: StudioGradients.activeTab(colors),
              border: Border(
                right: BorderSide(color: colors.outlineVariant),
                bottom: BorderSide(color: colors.primary, width: 2),
              ),
            ),
            child: Text(
              'Preview',
              style: theme.textTheme.labelSmall?.copyWith(
                fontWeight: FontWeight.w600,
                color: colors.primary,
              ),
            ),
          ),
          Expanded(
            child: ClipRect(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const NeverScrollableScrollPhysics(),
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '00:00:02:30',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: colors.primary,
                        fontWeight: FontWeight.w600,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Container(
                      width: 44,
                      height: 20,
                      decoration: BoxDecoration(
                        color: colors.primaryContainer,
                        border: Border.all(color: colors.primary),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Container(
                      width: 32,
                      height: 20,
                      decoration: BoxDecoration(
                        color: colors.surfaceContainerHigh,
                        border: Border.all(color: colors.outlineVariant),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Container(
            margin: const EdgeInsets.only(right: 10),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: colors.surfaceContainerLow,
              border: Border.all(color: colors.outline),
            ),
            child: Text(
              '3.5s',
              style: theme.textTheme.labelSmall?.copyWith(
                color: colors.primary,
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

class _ThemePresetRow extends StatelessWidget {
  final AppThemePreset preset;
  final bool selected;
  final VoidCallback onSelect;

  const _ThemePresetRow({
    required this.preset,
    required this.selected,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Material(
      color: Colors.transparent,
      child: Ink(
        decoration: BoxDecoration(
          gradient: selected ? StudioGradients.activeTab(colors) : null,
        ),
        child: InkWell(
          onTap: onSelect,
          child: Container(
            constraints: const BoxConstraints(minHeight: 50),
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
                Container(
                  decoration: BoxDecoration(
                    border: Border.all(color: colors.outline),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(width: 18, height: 18, color: preset.primary),
                      Container(width: 10, height: 18, color: preset.secondary),
                      Container(width: 10, height: 18, color: preset.tertiary),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        preset.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w600,
                          color: selected ? colors.primary : colors.onSurface,
                        ),
                      ),
                      Text(
                        preset.subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  width: 18,
                  height: 18,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: selected
                        ? colors.primary
                        : colors.surfaceContainerLowest,
                    border: Border.all(
                      color: selected ? colors.primary : colors.outline,
                    ),
                  ),
                  child: selected
                      ? Icon(Icons.check, size: 13, color: colors.onPrimary)
                      : null,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

String _formatHex(Color color) {
  final rgb = color.toARGB32() & 0xffffff;
  return '#${rgb.toRadixString(16).padLeft(6, '0').toUpperCase()}';
}
