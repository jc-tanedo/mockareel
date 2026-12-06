import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../model/project.dart';
import '../services/project_store.dart';
import '../widgets/reel_preview.dart';
import '../widgets/skeleton_loader.dart';
import '../widgets/studio_chrome.dart';
import 'feed_editor_page.dart';
import 'maps_editor_page.dart';
import 'settings_page.dart';
import 'template_picker_page.dart';
export 'template_picker_page.dart';

enum _ProjectView { grid, list }

enum _ProjectSort { recent, name, duration }

class _TemplateMeta {
  final String id;
  final String sidebarLabel;
  final String chipLabel;
  final String badgeLabel;
  final Color color;

  const _TemplateMeta({
    required this.id,
    required this.sidebarLabel,
    required this.chipLabel,
    required this.badgeLabel,
    required this.color,
  });
}

const _templateCatalog = [
  _TemplateMeta(
    id: 'maps-place',
    sidebarLabel: 'Maps story',
    chipLabel: 'Maps',
    badgeLabel: 'MAPS',
    color: Color(0xff5ea89b),
  ),
  _TemplateMeta(
    id: 'tiktok-feed',
    sidebarLabel: 'FYP scroll',
    chipLabel: 'FYP',
    badgeLabel: 'FYP',
    color: Color(0xff9d86e8),
  ),
  _TemplateMeta(
    id: 'streetview',
    sidebarLabel: 'Street View',
    chipLabel: 'Street View',
    badgeLabel: 'SV',
    color: Color(0xff59a6c8),
  ),
  _TemplateMeta(
    id: 'streetview-3d',
    sidebarLabel: 'Street View 3D',
    chipLabel: '3D',
    badgeLabel: 'SV 3D',
    color: Color(0xffd99262),
  ),
];

_TemplateMeta _metaFor(String template) {
  for (final item in _templateCatalog) {
    if (item.id == template) return item;
  }
  return _templateCatalog.first;
}

class LibraryPage extends StatefulWidget {
  final ProjectStore? store;
  const LibraryPage({super.key, this.store});

  @override
  State<LibraryPage> createState() => _LibraryPageState();
}

class _LibraryPageState extends State<LibraryPage> {
  late final ProjectStore _store = widget.store ?? ProjectStore();
  final TextEditingController _searchController = TextEditingController();
  List<ReelProject> _projects = [];
  bool _loading = true;
  String? _error;
  String? _templateFilter;
  _ProjectSort _sort = _ProjectSort.recent;
  _ProjectView _view = _ProjectView.grid;
  String _query = '';
  bool _showNarrowSearch = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      await _store.initialize();
      // Migrate any legacy draft before reading the library.
      await _store.restore();
      final list = await _store.projects();
      if (mounted) {
        setState(() {
          _projects = list;
          _loading = false;
          _error = null;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'Could not open project storage.';
        });
      }
    }
  }

  Future<void> _open(ReelProject project) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => project.isFeed
            ? FeedEditorPage(store: _store, project: project)
            : MapsEditorPage(store: _store, initialProject: project),
      ),
    );
    await _load();
  }

  Future<void> _new() async {
    final template = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => const TemplatePickerPage()),
    );
    if (template == null || !mounted) return;
    final p = ReelProject(
      template: template,
      darkOutput: template.startsWith('streetview'),
      title: template == 'tiktok-feed' ? 'Untitled feed' : 'Untitled reel',
    );
    await _store.save(p);
    if (mounted) await _open(p);
  }

  Future<void> _import() async {
    try {
      final file = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: ['mockareel'],
      );
      if (file?.path == null) return;
      final p = await _store.importBackup(file!.path!);
      if (mounted) await _open(p);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not import this project backup.'),
          ),
        );
      }
    }
  }

  void _resetFilters() {
    _searchController.clear();
    setState(() {
      _templateFilter = null;
      _query = '';
    });
  }

  List<ReelProject> get _visibleProjects {
    final normalized = _query.trim().toLowerCase();
    final filtered = _projects.where((p) {
      if (_templateFilter != null && p.template != _templateFilter) {
        return false;
      }
      if (normalized.isEmpty) return true;
      final meta = _metaFor(p.template);
      return p.title.toLowerCase().contains(normalized) ||
          meta.sidebarLabel.toLowerCase().contains(normalized) ||
          meta.badgeLabel.toLowerCase().contains(normalized) ||
          p.place.name.toLowerCase().contains(normalized);
    }).toList();

    filtered.sort((a, b) {
      switch (_sort) {
        case _ProjectSort.recent:
          return b.updatedAt.compareTo(a.updatedAt);
        case _ProjectSort.name:
          final cmp = a.title.toLowerCase().compareTo(b.title.toLowerCase());
          return cmp != 0 ? cmp : b.updatedAt.compareTo(a.updatedAt);
        case _ProjectSort.duration:
          final cmp = b.duration.compareTo(a.duration);
          return cmp != 0 ? cmp : b.updatedAt.compareTo(a.updatedAt);
      }
    });
    return filtered;
  }

  int _countForTemplate(String id) {
    var count = 0;
    for (final p in _projects) {
      if (p.template == id) count++;
    }
    return count;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final compactTitle = MediaQuery.sizeOf(context).width < 360;

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: kMinInteractiveDimension,
        flexibleSpace: StudioChrome.appBarBackground(colors),
        titleSpacing: 12,
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const StudioAppBadge(size: 26),
            const SizedBox(width: 10),
            Text(
              'Mockareel',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
                color: colors.onSurface,
              ),
            ),
            if (!compactTitle) ...[
              const SizedBox(width: 8),
              Text(
                'HOME',
                style: theme.textTheme.labelSmall?.copyWith(
                  fontSize: 10,
                  letterSpacing: 1.0,
                  color: colors.onSurfaceVariant,
                ),
              ),
            ],
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Settings',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const SettingsPage()),
            ),
            icon: const Icon(Icons.settings_outlined, size: 19),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, bounds) {
          final wide = bounds.maxWidth >= 680;
          if (wide) {
            return Row(
              children: [
                SizedBox(width: 196, child: _buildSidebar(theme, colors)),
                const VerticalDivider(width: 1),
                Expanded(child: _buildWorkspace(theme, colors, wide: true)),
              ],
            );
          }
          return Column(
            children: [
              _buildNarrowCommandBar(colors),
              Expanded(child: _buildWorkspace(theme, colors, wide: false)),
            ],
          );
        },
      ),
    );
  }

  Widget _buildSidebar(ThemeData theme, ColorScheme colors) {
    final totalClips = _projects.fold<int>(0, (sum, p) => sum + p.clips.length);
    return DecoratedBox(
      decoration: BoxDecoration(gradient: StudioGradients.panel(colors)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FilledButton.icon(
            style: StudioButtonStyles.dockedFilled(context),
            onPressed: _new,
            icon: const Icon(Icons.add, size: 18),
            label: const Text('New project'),
          ),
          const Divider(height: 1),
          Tooltip(
            message: 'Import project backup',
            child: OutlinedButton.icon(
              style: StudioButtonStyles.dockedOutlined(context),
              onPressed: _import,
              icon: const Icon(Icons.file_open_outlined, size: 17),
              label: const Text('Open backup'),
            ),
          ),
          const Divider(height: 1),
          const StudioSectionHeader(title: 'Templates'),
          Expanded(
            child: ListView(
              padding: EdgeInsets.zero,
              children: [
                StudioSidebarItem(
                  key: const ValueKey('library-filter-all'),
                  label: 'All projects',
                  icon: Icons.folder_outlined,
                  selected: _templateFilter == null,
                  trailing: '${_projects.length}',
                  onTap: () => setState(() => _templateFilter = null),
                ),
                for (final meta in _templateCatalog)
                  StudioSidebarItem(
                    key: ValueKey('library-filter-${meta.id}'),
                    label: meta.sidebarLabel,
                    stripeColor: meta.color,
                    selected: _templateFilter == meta.id,
                    trailing: '${_countForTemplate(meta.id)}',
                    onTap: () => setState(() => _templateFilter = meta.id),
                  ),
              ],
            ),
          ),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'LOCAL STORAGE',
                  style: theme.textTheme.labelSmall?.copyWith(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.0,
                    color: colors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${_projects.length} ${_projects.length == 1 ? 'project' : 'projects'} · '
                  '$totalClips ${totalClips == 1 ? 'clip' : 'clips'}',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colors.onSurface,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNarrowCommandBar(ColorScheme colors) {
    return Container(
      decoration: BoxDecoration(
        gradient: StudioGradients.bar(colors),
        border: Border(bottom: BorderSide(color: colors.outlineVariant)),
      ),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: FilledButton.icon(
                style: StudioButtonStyles.dockedFilled(context),
                onPressed: _new,
                icon: const Icon(Icons.add, size: 18),
                label: const Text('New project'),
              ),
            ),
            Container(width: 1, color: colors.outlineVariant),
            Tooltip(
              message: 'Import project backup',
              child: OutlinedButton.icon(
                style: StudioButtonStyles.dockedOutlined(context),
                onPressed: _import,
                icon: const Icon(Icons.file_open_outlined, size: 17),
                label: const Text('Open'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildWorkspace(
    ThemeData theme,
    ColorScheme colors, {
    required bool wide,
  }) {
    final visible = _visibleProjects;
    final hasFilter = _templateFilter != null || _query.trim().isNotEmpty;
    final countText = hasFilter && _projects.isNotEmpty
        ? '${visible.length}/${_projects.length}'
        : '${_projects.length}';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildPanelHeader(theme, colors, wide: wide, countText: countText),
        if (!wide && _showNarrowSearch) _buildSearchBanner(theme, colors),
        if (!wide && _projects.isNotEmpty)
          _buildNarrowFilterStrip(theme, colors),
        Expanded(
          child: DecoratedBox(
            decoration: BoxDecoration(gradient: StudioGradients.well(colors)),
            child: _buildBodyContent(theme, colors, visible, wide: wide),
          ),
        ),
      ],
    );
  }

  Widget _buildPanelHeader(
    ThemeData theme,
    ColorScheme colors, {
    required bool wide,
    required String countText,
  }) {
    return Container(
      decoration: BoxDecoration(
        gradient: StudioGradients.bar(colors),
        border: Border(bottom: BorderSide(color: colors.outlineVariant)),
      ),
      child: LayoutBuilder(
        builder: (context, bounds) {
          final searchWidth = bounds.maxWidth >= 560 ? 184.0 : 148.0;
          return Row(
            children: [
              Flexible(
                fit: wide ? FlexFit.loose : FlexFit.tight,
                child: Align(
                  alignment: Alignment.centerLeft,
                  widthFactor: wide ? 1 : null,
                  child: Container(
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
                        Flexible(
                          child: Text(
                            'Your projects',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelLarge?.copyWith(
                              fontWeight: FontWeight.w600,
                              color: colors.onSurface,
                            ),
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
                            countText,
                            style: theme.textTheme.labelSmall?.copyWith(
                              fontSize: 10,
                              color: colors.primary,
                              fontWeight: FontWeight.w600,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (wide) ...[
                const Spacer(),
                SizedBox(
                  width: searchWidth,
                  child: _buildSearchField(theme, colors),
                ),
                const SizedBox(width: 8),
              ] else
                IconButton(
                  tooltip: 'Filter projects',
                  visualDensity: VisualDensity.compact,
                  constraints: const BoxConstraints(
                    minWidth: 36,
                    minHeight: 36,
                  ),
                  color: _showNarrowSearch || _query.isNotEmpty
                      ? colors.primary
                      : colors.onSurfaceVariant,
                  onPressed: () {
                    setState(() {
                      _showNarrowSearch = !_showNarrowSearch;
                    });
                  },
                  icon: const Icon(Icons.search, size: 18),
                ),
              PopupMenuButton<_ProjectSort>(
                tooltip: 'Sort projects',
                initialValue: _sort,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                icon: Icon(
                  Icons.sort,
                  size: 18,
                  color: colors.onSurfaceVariant,
                ),
                onSelected: (value) => setState(() => _sort = value),
                itemBuilder: (_) => [
                  _sortMenuItem(_ProjectSort.recent, 'Recent', colors),
                  _sortMenuItem(_ProjectSort.name, 'Name', colors),
                  _sortMenuItem(_ProjectSort.duration, 'Duration', colors),
                ],
              ),
              const SizedBox(width: 4),
              Container(
                margin: const EdgeInsets.only(right: 8),
                decoration: BoxDecoration(
                  color: colors.surfaceContainerLowest,
                  border: Border.all(color: colors.outlineVariant),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _viewButton(
                      tooltip: 'Grid view',
                      icon: Icons.grid_view_sharp,
                      selected: _view == _ProjectView.grid,
                      colors: colors,
                      onPressed: () =>
                          setState(() => _view = _ProjectView.grid),
                    ),
                    Container(
                      width: 1,
                      height: 22,
                      color: colors.outlineVariant,
                    ),
                    _viewButton(
                      tooltip: 'List view',
                      icon: Icons.view_list_sharp,
                      selected: _view == _ProjectView.list,
                      colors: colors,
                      onPressed: () =>
                          setState(() => _view = _ProjectView.list),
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

  PopupMenuItem<_ProjectSort> _sortMenuItem(
    _ProjectSort sort,
    String label,
    ColorScheme colors,
  ) {
    final active = _sort == sort;
    return PopupMenuItem<_ProjectSort>(
      value: sort,
      child: Row(
        children: [
          Icon(
            Icons.check,
            size: 16,
            color: active ? colors.primary : Colors.transparent,
          ),
          const SizedBox(width: 8),
          Text(
            label,
            style: TextStyle(
              color: active ? colors.primary : colors.onSurface,
              fontWeight: active ? FontWeight.w600 : FontWeight.w400,
            ),
          ),
        ],
      ),
    );
  }

  Widget _viewButton({
    required String tooltip,
    required IconData icon,
    required bool selected,
    required ColorScheme colors,
    required VoidCallback onPressed,
  }) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onPressed,
        child: Container(
          width: 30,
          height: 28,
          color: selected ? colors.surfaceContainerHigh : Colors.transparent,
          child: Icon(
            icon,
            size: 16,
            color: selected ? colors.primary : colors.onSurfaceVariant,
          ),
        ),
      ),
    );
  }

  Widget _buildSearchField(ThemeData theme, ColorScheme colors) {
    return TextField(
      controller: _searchController,
      style: theme.textTheme.bodySmall?.copyWith(color: colors.onSurface),
      onChanged: (value) => setState(() => _query = value),
      decoration: InputDecoration(
        hintText: 'Filter projects',
        constraints: const BoxConstraints(minHeight: 32, maxHeight: 32),
        contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        prefixIcon: Icon(
          Icons.search,
          size: 16,
          color: colors.onSurfaceVariant,
        ),
        prefixIconConstraints: const BoxConstraints(
          minWidth: 30,
          minHeight: 30,
        ),
        suffixIcon: _query.isEmpty
            ? null
            : IconButton(
                tooltip: 'Clear filter',
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                icon: const Icon(Icons.close, size: 14),
                onPressed: () {
                  _searchController.clear();
                  setState(() => _query = '');
                },
              ),
      ),
    );
  }

  Widget _buildSearchBanner(ThemeData theme, ColorScheme colors) {
    return Container(
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        border: Border(bottom: BorderSide(color: colors.outlineVariant)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: _buildSearchField(theme, colors),
    );
  }

  Widget _buildNarrowFilterStrip(ThemeData theme, ColorScheme colors) {
    Widget segment({
      required Key key,
      required String label,
      required bool selected,
      required VoidCallback onTap,
      Color? stripeColor,
    }) {
      return Material(
        color: Colors.transparent,
        child: InkWell(
          key: key,
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              gradient: selected ? StudioGradients.activeTab(colors) : null,
              border: Border(
                right: BorderSide(color: colors.outlineVariant),
                bottom: BorderSide(
                  color: selected ? colors.primary : Colors.transparent,
                  width: 2,
                ),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (stripeColor != null) ...[
                  Container(width: 3, height: 10, color: stripeColor),
                  const SizedBox(width: 6),
                ],
                Text(
                  label,
                  style: theme.textTheme.labelSmall?.copyWith(
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    color: selected ? colors.primary : colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Container(
      height: 32,
      decoration: BoxDecoration(
        gradient: StudioGradients.bar(colors),
        border: Border(bottom: BorderSide(color: colors.outlineVariant)),
      ),
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.zero,
        children: [
          segment(
            key: const ValueKey('library-filter-all'),
            label: 'All',
            selected: _templateFilter == null,
            onTap: () => setState(() => _templateFilter = null),
          ),
          for (final meta in _templateCatalog)
            segment(
              key: ValueKey('library-filter-${meta.id}'),
              label: meta.chipLabel,
              stripeColor: meta.color,
              selected: _templateFilter == meta.id,
              onTap: () => setState(() => _templateFilter = meta.id),
            ),
        ],
      ),
    );
  }

  Widget _buildBodyContent(
    ThemeData theme,
    ColorScheme colors,
    List<ReelProject> visible, {
    required bool wide,
  }) {
    if (_loading) {
      return const LibrarySkeleton();
    }
    if (_error != null) {
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 360),
            child: Container(
              decoration: BoxDecoration(
                color: colors.surfaceContainerLow,
                border: Border.all(color: colors.outlineVariant),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(height: 2, color: colors.error),
                  Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.error_outline,
                          size: 28,
                          color: colors.error,
                        ),
                        const SizedBox(height: 10),
                        Text(
                          _error!,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: colors.onSurface,
                          ),
                        ),
                        const SizedBox(height: 16),
                        OutlinedButton.icon(
                          onPressed: _load,
                          icon: const Icon(Icons.refresh, size: 17),
                          label: const Text('Retry'),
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
    if (_projects.isEmpty) {
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 360),
            child: Container(
              decoration: BoxDecoration(
                color: colors.surfaceContainerLow,
                border: Border.all(color: colors.outlineVariant),
              ),
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: colors.surfaceContainerLowest,
                      border: Border.all(color: colors.outlineVariant),
                    ),
                    child: Icon(
                      Icons.video_library_outlined,
                      size: 20,
                      color: colors.primary,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'No projects yet',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: colors.onSurface,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Choose a template or import a backup to start editing.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: _new,
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('Create your first project'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }
    if (visible.isEmpty) {
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 340),
            child: Container(
              decoration: BoxDecoration(
                color: colors.surfaceContainerLow,
                border: Border.all(color: colors.outlineVariant),
              ),
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.filter_list_off,
                    size: 24,
                    color: colors.onSurfaceVariant,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'No matching projects',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: colors.onSurface,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Adjust the template filter or search query.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 14),
                  OutlinedButton(
                    onPressed: _resetFilters,
                    child: const Text('Reset filters'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }
    if (_view == _ProjectView.list) {
      return _buildListView(theme, colors, visible, wide: wide);
    }
    return _buildGridView(visible);
  }

  Widget _buildGridView(List<ReelProject> visible) {
    return LayoutBuilder(
      builder: (context, bounds) {
        final cols = bounds.maxWidth >= 1100
            ? 5
            : bounds.maxWidth >= 840
            ? 4
            : bounds.maxWidth >= 560
            ? 3
            : 2;
        return GridView.builder(
          padding: EdgeInsets.zero,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: cols,
            crossAxisSpacing: 1,
            mainAxisSpacing: 1,
            childAspectRatio: 0.66,
          ),
          itemCount: visible.length,
          itemBuilder: (context, index) {
            final p = visible[index];
            return _ProjectGridTile(project: p, onTap: () => _open(p));
          },
        );
      },
    );
  }

  Widget _buildListView(
    ThemeData theme,
    ColorScheme colors,
    List<ReelProject> visible, {
    required bool wide,
  }) {
    final headerStyle = theme.textTheme.labelSmall?.copyWith(
      fontSize: 10,
      fontWeight: FontWeight.w700,
      letterSpacing: 0.9,
      color: colors.onSurfaceVariant,
    );
    return Column(
      children: [
        Container(
          height: 28,
          padding: const EdgeInsetsDirectional.fromSTEB(12, 0, 12, 0),
          decoration: BoxDecoration(
            gradient: StudioGradients.bar(colors),
            border: Border(bottom: BorderSide(color: colors.outlineVariant)),
          ),
          child: Row(
            children: [
              Expanded(child: Text('NAME', style: headerStyle)),
              if (wide)
                SizedBox(width: 88, child: Text('FORMAT', style: headerStyle)),
              SizedBox(
                width: wide ? 50 : 44,
                child: Text(
                  'CLIPS',
                  textAlign: TextAlign.end,
                  style: headerStyle,
                ),
              ),
              SizedBox(
                width: wide ? 72 : 62,
                child: Text(
                  'DURATION',
                  textAlign: TextAlign.end,
                  style: headerStyle,
                ),
              ),
              if (wide)
                SizedBox(
                  width: 72,
                  child: Text(
                    'MODIFIED',
                    textAlign: TextAlign.end,
                    style: headerStyle,
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: ListView.builder(
            itemCount: visible.length,
            itemBuilder: (context, index) {
              final p = visible[index];
              return _ProjectListRow(
                project: p,
                wide: wide,
                onTap: () => _open(p),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _ProjectGridTile extends StatelessWidget {
  final ReelProject project;
  final VoidCallback onTap;

  const _ProjectGridTile({required this.project, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final p = project;
    final meta = _metaFor(p.template);
    final duration = p.duration;

    return Semantics(
      button: true,
      label: 'Open ${p.title}',
      excludeSemantics: true,
      child: Material(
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
                            _ProjectPoster(project: p),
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
                                      color: meta.color,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      meta.badgeLabel,
                                      style: theme.textTheme.labelSmall
                                          ?.copyWith(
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
                            if (duration > 0)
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
                                    _formatDuration(duration),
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
                    padding: const EdgeInsets.fromLTRB(6, 5, 6, 6),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          p.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelLarge?.copyWith(
                            fontWeight: FontWeight.w600,
                            color: colors.onSurface,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                '${p.clips.length} ${p.clips.length == 1 ? 'clip' : 'clips'}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.labelSmall?.copyWith(
                                  fontSize: 10,
                                  color: colors.onSurfaceVariant,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ),
                            Text(
                              _formatDate(p.updatedAt),
                              style: theme.textTheme.labelSmall?.copyWith(
                                fontSize: 10,
                                color: colors.onSurfaceVariant,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ProjectListRow extends StatelessWidget {
  final ReelProject project;
  final bool wide;
  final VoidCallback onTap;

  const _ProjectListRow({
    required this.project,
    required this.wide,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final p = project;
    final meta = _metaFor(p.template);
    final tabular = theme.textTheme.labelSmall?.copyWith(
      color: colors.onSurfaceVariant,
      fontFeatures: const [FontFeature.tabularFigures()],
    );

    return Semantics(
      button: true,
      label: 'Open ${p.title}',
      excludeSemantics: true,
      child: Material(
        color: colors.surfaceContainerLow,
        child: InkWell(
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 52),
            padding: const EdgeInsetsDirectional.fromSTEB(0, 6, 12, 6),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: colors.outlineVariant)),
            ),
            child: Row(
              children: [
                Container(width: 3, height: 38, color: meta.color),
                const SizedBox(width: 9),
                Container(
                  width: 26,
                  height: 40,
                  decoration: BoxDecoration(
                    color: colors.surfaceContainerLowest,
                    border: Border.all(color: colors.outlineVariant),
                  ),
                  child: ClipRect(child: _ProjectPoster(project: p)),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        p.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.w600,
                          color: colors.onSurface,
                        ),
                      ),
                      if (!wide) ...[
                        const SizedBox(height: 2),
                        Text(
                          '${meta.badgeLabel} · ${_formatDate(p.updatedAt)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelSmall?.copyWith(
                            fontSize: 10,
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (wide)
                  SizedBox(
                    width: 88,
                    child: Text(
                      meta.badgeLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: colors.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                SizedBox(
                  width: wide ? 50 : 44,
                  child: Text(
                    '${p.clips.length}',
                    textAlign: TextAlign.end,
                    style: tabular,
                  ),
                ),
                SizedBox(
                  width: wide ? 72 : 62,
                  child: Text(
                    _formatDuration(p.duration),
                    textAlign: TextAlign.end,
                    style: tabular?.copyWith(
                      color: colors.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                if (wide)
                  SizedBox(
                    width: 72,
                    child: Text(
                      _formatDate(p.updatedAt),
                      textAlign: TextAlign.end,
                      style: tabular,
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

class _ProjectPoster extends StatelessWidget {
  final ReelProject project;

  const _ProjectPoster({required this.project});

  @override
  Widget build(BuildContext context) {
    return SizedBox.expand(
      child: ReelCanvas(
        project: project,
        position: project.isFeed
            ? project.startOf(0)
            : project.sheetIntroSeconds,
        posterOnly: true,
        animateIntro: false,
        heroPath: project.headerMode == 'map'
            ? project.mapHeaderPath
            : project.heroClip?.isVideo == false
            ? project.heroClip?.path
            : null,
      ),
    );
  }
}

String _formatDuration(double seconds) {
  final totalTenths = (seconds * 10).round().clamp(0, 999999);
  final mins = totalTenths ~/ 600;
  final secs = (totalTenths % 600) ~/ 10;
  final tenths = totalTenths % 10;
  return '${mins.toString().padLeft(2, '0')}:'
      '${secs.toString().padLeft(2, '0')}.$tenths';
}

const _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

String _formatDate(DateTime date) => '${_months[date.month - 1]} ${date.day}';
