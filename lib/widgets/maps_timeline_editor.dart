import 'package:flutter/material.dart';
import '../features/streetview_3d/presentation/orbit_location_picker.dart';
import '../model/project.dart';
import '../services/project_store.dart';
import 'clip_inspector_layout.dart';
import 'clip_properties.dart';
import 'editor_section_card.dart';
import 'empty_placeholder.dart';
import 'streetview_inspector.dart';

class MapsTimelineEditor extends StatelessWidget {
  final ReelProject project;
  final int selectedIndex;
  final int locationToolRequest;
  final bool importing;
  final ProjectStore store;
  final VoidCallback onPickMedia;
  final ValueChanged<int> onSelectClip;
  final ValueChanged<int> onRemoveClip;
  final void Function(int index, int delta) onMoveClip;
  final VoidCallback onSettings, onEditLocation;
  final VoidCallback onChanged;
  final VoidCallback onPreviewUpdated;

  const MapsTimelineEditor({
    super.key,
    required this.project,
    required this.selectedIndex,
    required this.locationToolRequest,
    required this.importing,
    required this.store,
    required this.onPickMedia,
    required this.onSelectClip,
    required this.onRemoveClip,
    required this.onMoveClip,
    required this.onSettings,
    required this.onEditLocation,
    required this.onChanged,
    required this.onPreviewUpdated,
  });

  Widget _clipProperties(ReelClip clip) => ClipProperties(
    key: ValueKey(clip.id),
    clip: clip,
    showCardSize: !project.isStreetview,
    onChanged: onChanged,
    caption: TextFormField(
      key: ValueKey('caption-${clip.id}'),
      initialValue: clip.caption,
      maxLength: 120,
      decoration: const InputDecoration(
        labelText: 'Caption (optional)',
        counterText: '',
      ),
      onChanged: (value) {
        clip.caption = value;
        onChanged();
      },
    ),
  );

  Widget _streetviewSettings() => EditorDisclosure(
    initiallyExpanded: locationToolRequest > 0,
    title: 'Street View settings',
    children: [
      StreetviewInspector(
        onSettings: onSettings,
        project: project,
        clip: project.clips[selectedIndex],
        store: store,
        onChanged: onChanged,
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final duration = project.duration.toStringAsFixed(
      project.isStreetview ? 2 : 1,
    );
    return ClipInspectorLayout(
      project: project,
      selectedIndex: selectedIndex,
      summary: '${project.clips.length} clips · $duration seconds',
      importing: importing,
      onAddMedia: onPickMedia,
      onSelect: onSelectClip,
      onMove: onMoveClip,
      child: project.clips.isNotEmpty
          ? ListView(
              key: ValueKey((
                project.clips[selectedIndex].id,
                locationToolRequest,
              )),
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
              children: [
                if (project.isStreetview3d &&
                    project.streetview.locations.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Row(
                      children: [
                        Expanded(
                          child: OrbitLocationPicker(
                            locations: project.streetview.locations,
                            selected: project.streetview.locationFor(
                              project.clips[selectedIndex],
                            ),
                            label: 'Clip location',
                            onChanged: (location) {
                              location.assign(project.clips[selectedIndex]);
                              onPreviewUpdated();
                              onChanged();
                            },
                          ),
                        ),
                        IconButton(
                          onPressed: onEditLocation,
                          tooltip: 'Edit locations',
                          icon: const Icon(Icons.edit_location_alt_outlined),
                        ),
                      ],
                    ),
                  ),
                if (project.isStreetview &&
                    project.clips[selectedIndex].streetview.mapPath == null)
                  OutlinedButton.icon(
                    onPressed: onEditLocation,
                    icon: const Icon(Icons.location_on_outlined),
                    label: const Text('Set location'),
                  ),
                if (project.isStreetview && locationToolRequest > 0)
                  _streetviewSettings(),
                _clipProperties(project.clips[selectedIndex]),
                if (project.isStreetview && locationToolRequest == 0)
                  _streetviewSettings(),
                TextButton.icon(
                  key: ValueKey('remove-clip-$selectedIndex'),
                  icon: const Icon(Icons.delete_outline),
                  label: const Text('Remove clip'),
                  onPressed: () => onRemoveClip(selectedIndex),
                ),
              ],
            )
          : ListView(
              padding: const EdgeInsets.all(24),
              children: [
                EmptyPlaceholder(
                  icon: Icons.video_collection_outlined,
                  title: project.isStreetview3d
                      ? 'Add clips to a location'
                      : 'Start with your photos & videos',
                  description: project.isStreetview3d
                      ? 'Choose where the clips should appear, then select photos or videos.'
                      : 'Add media, tap a clip to edit it, '
                            'then set the pace.',
                ),
              ],
            ),
    );
  }
}
