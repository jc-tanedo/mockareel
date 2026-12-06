import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'studio_chrome.dart';

enum EditorSection { clips, scene, audio }

class EditorNavigation extends StatelessWidget {
  final EditorSection selected;
  final ValueChanged<EditorSection> onSelected;

  const EditorNavigation({
    super.key,
    required this.selected,
    required this.onSelected,
  });

  static Future<EditorSection> restore(String projectId) async {
    final prefs = await SharedPreferences.getInstance();
    final section = prefs.getString('editor-section-$projectId');
    return EditorSection.values
            .where((value) => value.name == section)
            .firstOrNull ??
        EditorSection.clips;
  }

  static Future<void> remember(String projectId, EditorSection section) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('editor-section-$projectId', section.name);
  }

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
            for (final section in EditorSection.values)
              Flexible(
                child: Semantics(
                  selected: selected == section,
                  child: InkWell(
                    onTap: () => onSelected(section),
                    child: Container(
                      constraints: const BoxConstraints(
                        minHeight: 44,
                        minWidth: 68,
                      ),
                      padding: const EdgeInsets.symmetric(
                        vertical: 8,
                        horizontal: 12,
                      ),
                      decoration: BoxDecoration(
                        gradient: selected == section
                            ? StudioGradients.activeTab(colors)
                            : null,
                        border: Border(
                          bottom: BorderSide(
                            color: selected == section
                                ? colors.primary
                                : Colors.transparent,
                            width: 2,
                          ),
                        ),
                      ),
                      child: Align(
                        widthFactor: 1,
                        child: Text(
                          switch (section) {
                            EditorSection.clips => 'Clips',
                            EditorSection.scene => 'Scene',
                            EditorSection.audio => 'Audio',
                          },
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: selected == section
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
