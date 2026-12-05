import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
  Widget build(BuildContext context) => NavigationBar(
    selectedIndex: selected.index,
    onDestinationSelected: (index) => onSelected(EditorSection.values[index]),
    destinations: const [
      NavigationDestination(
        icon: Icon(Icons.video_library_outlined),
        label: 'Clips',
      ),
      NavigationDestination(icon: Icon(Icons.layers_outlined), label: 'Scene'),
      NavigationDestination(
        icon: Icon(Icons.music_note_outlined),
        label: 'Audio',
      ),
    ],
  );
}
