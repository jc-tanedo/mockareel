import 'package:flutter/material.dart';
import '../model/project.dart';
import '../services/project_store.dart';
import 'audio_editor.dart';
import 'creation_steps.dart';
import 'maps_place_editor.dart';
import 'maps_timeline_editor.dart';
import 'place_form_controllers.dart';

class MapsEditorInspector extends StatelessWidget {
  final EditorSection section;
  final ReelProject project;
  final ProjectStore store;
  final bool importing;
  final int selectedIndex;
  final bool prioritizeHeader;
  final int locationToolRequest;
  final bool useApiHeaders;
  final String apiKey;
  final PlaceFormControllers formControllers;
  final ValueChanged<int> onSelectClip;
  final ValueChanged<int> onRemoveClip;
  final void Function(int index, int delta) onMoveClip;
  final VoidCallback onFindPlace;
  final VoidCallback onLoadMap;
  final VoidCallback onUploadMap;
  final VoidCallback onGoToTimeline;
  final ValueChanged<int?> onGoToPlaceHeader;
  final VoidCallback onPickMedia;
  final VoidCallback onPickMusic;
  final VoidCallback onSettings;
  final VoidCallback onChanged;
  final VoidCallback onPreviewUpdated;

  const MapsEditorInspector({
    super.key,
    required this.section,
    required this.project,
    required this.store,
    required this.importing,
    required this.selectedIndex,
    required this.prioritizeHeader,
    required this.locationToolRequest,
    required this.useApiHeaders,
    required this.apiKey,
    required this.formControllers,
    required this.onSelectClip,
    required this.onRemoveClip,
    required this.onMoveClip,
    required this.onFindPlace,
    required this.onLoadMap,
    required this.onUploadMap,
    required this.onGoToTimeline,
    required this.onGoToPlaceHeader,
    required this.onPickMedia,
    required this.onPickMusic,
    required this.onSettings,
    required this.onChanged,
    required this.onPreviewUpdated,
  });

  Widget _addMediaButton() => FilledButton.icon(
    onPressed: importing ? null : onPickMedia,
    icon: importing
        ? const SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        : const Icon(Icons.add_photo_alternate_outlined),
    label: Text(importing ? 'Importing media…' : 'Add media'),
  );

  @override
  Widget build(BuildContext context) {
    final addMedia = _addMediaButton();
    return switch (section) {
      EditorSection.scene => MapsPlaceEditor(
        project: project,
        prioritizeHeader: prioritizeHeader,
        importing: importing,
        useApiHeaders: useApiHeaders,
        apiKey: apiKey,
        nameController: formControllers.name,
        categoryController: formControllers.category,
        addressController: formControllers.address,
        ratingController: formControllers.rating,
        localNameController: formControllers.localName,
        reviewsController: formControllers.reviews,
        priceController: formControllers.price,
        hoursController: formControllers.hours,
        onFindPlace: onFindPlace,
        onLoadMap: onLoadMap,
        onUploadMap: onUploadMap,
        onGoToTimeline: onGoToTimeline,
        onChanged: onChanged,
        onPreviewUpdated: onPreviewUpdated,
      ),
      EditorSection.clips => MapsTimelineEditor(
        onEditLocation: () => onGoToPlaceHeader(selectedIndex),
        onSettings: onSettings,
        project: project,
        selectedIndex: selectedIndex,
        locationToolRequest: locationToolRequest,
        importing: importing,
        store: store,
        onPickMedia: onPickMedia,
        addMediaButton: addMedia,
        onSelectClip: onSelectClip,
        onRemoveClip: onRemoveClip,
        onMoveClip: onMoveClip,
        onChanged: onChanged,
        onPreviewUpdated: onPreviewUpdated,
      ),
      EditorSection.audio => AudioEditor(
        project: project,
        importing: importing,
        onPick: onPickMusic,
        onChanged: onChanged,
      ),
    };
  }
}
