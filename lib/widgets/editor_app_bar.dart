import 'package:flutter/material.dart';

import 'studio_chrome.dart';

class EditorAppBar extends StatelessWidget implements PreferredSizeWidget {
  final String title;
  final bool saveFailed;
  final VoidCallback onExport;
  final bool dirty;
  final bool exporting;
  final VoidCallback? onBack;
  final VoidCallback? onSave;
  final List<PopupMenuEntry<String>> menuItems;
  final PopupMenuItemSelected<String>? onMenuSelected;

  const EditorAppBar({
    super.key,
    required this.title,
    required this.saveFailed,
    required this.onExport,
    required this.dirty,
    required this.exporting,
    this.onBack,
    this.onSave,
    this.menuItems = const [],
    this.onMenuSelected,
  });

  static List<PopupMenuEntry<String>> standardMenuItems({
    bool hasBackup = true,
    List<PopupMenuEntry<String>> extra = const [],
  }) => [
    const PopupMenuItem(
      value: 'rename',
      child: ListTile(
        dense: true,
        contentPadding: EdgeInsets.zero,
        leading: Icon(Icons.drive_file_rename_outline),
        title: Text('Rename project'),
      ),
    ),
    if (hasBackup)
      const PopupMenuItem(
        value: 'backup',
        child: ListTile(
          dense: true,
          contentPadding: EdgeInsets.zero,
          leading: Icon(Icons.ios_share_outlined),
          title: Text('Share project backup'),
        ),
      ),
    ...extra,
  ];

  @override
  Size get preferredSize => const Size.fromHeight(kMinInteractiveDimension);

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return AppBar(
      toolbarHeight: preferredSize.height,
      flexibleSpace: StudioChrome.appBarBackground(colors),
      leadingWidth: kMinInteractiveDimension,
      titleSpacing: 0,
      leading: IconButton(
        tooltip: 'Back to projects',
        onPressed: exporting ? null : onBack,
        icon: const Icon(Icons.arrow_back),
      ),
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: textTheme.titleMedium,
          ),
          Text(
            saveFailed
                ? 'Save failed'
                : dirty
                ? 'Changes pending'
                : 'Saved on this device',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: textTheme.labelSmall?.copyWith(
              color: saveFailed ? colors.error : colors.onSurfaceVariant,
            ),
          ),
        ],
      ),
      actions: [
        if (saveFailed)
          TextButton(
            onPressed: exporting ? null : onSave,
            child: const Text('Retry'),
          ),
        TextButton(
          onPressed: exporting ? null : onExport,
          child: const Text('Export'),
        ),
        if (menuItems.isNotEmpty)
          PopupMenuButton<String>(
            tooltip: 'More project options',
            icon: const Icon(Icons.more_vert),
            onSelected: onMenuSelected,
            itemBuilder: (_) => menuItems,
          ),
      ],
    );
  }
}
