import 'package:flutter/material.dart';
import '../model/project.dart';
import 'editor_number_field.dart';
import 'editor_section_card.dart';
import 'output_theme_picker.dart';
import 'place_actions_editor.dart';
import 'streetview_inspector.dart';
import 'template_content_editor.dart';

class MapsPlaceEditor extends StatelessWidget {
  final ReelProject project;
  final bool prioritizeHeader;
  final bool importing;
  final bool useApiHeaders;
  final String apiKey;
  final TextEditingController nameController;
  final TextEditingController categoryController;
  final TextEditingController addressController;
  final TextEditingController ratingController;
  final TextEditingController localNameController;
  final TextEditingController reviewsController;
  final TextEditingController priceController;
  final TextEditingController hoursController;
  final VoidCallback onFindPlace;
  final VoidCallback onLoadMap;
  final VoidCallback onUploadMap;
  final VoidCallback onGoToTimeline;
  final VoidCallback onChanged;
  final VoidCallback onPreviewUpdated;

  const MapsPlaceEditor({
    super.key,
    required this.project,
    required this.prioritizeHeader,
    required this.importing,
    required this.useApiHeaders,
    required this.apiKey,
    required this.nameController,
    required this.categoryController,
    required this.addressController,
    required this.ratingController,
    required this.localNameController,
    required this.reviewsController,
    required this.priceController,
    required this.hoursController,
    required this.onFindPlace,
    required this.onLoadMap,
    required this.onUploadMap,
    required this.onGoToTimeline,
    required this.onChanged,
    required this.onPreviewUpdated,
  });

  Widget _field(
    String name,
    TextEditingController controller, {
    TextInputType? keyboard,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        controller: controller,
        keyboardType: keyboard,
        onChanged: (_) => onChanged(),
        decoration: InputDecoration(labelText: name),
      ),
    );
  }

  Widget _heroPicker() {
    return DropdownButtonFormField<String>(
      key: ValueKey('hero-${project.id}-${project.heroClip?.id}'),
      initialValue: project.heroClip?.id,
      decoration: const InputDecoration(labelText: 'Peeking header photo'),
      isExpanded: true,
      items: project.clips
          .map(
            (c) => DropdownMenuItem(
              value: c.id,
              child: Text(c.name, maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
          )
          .toList(),
      onChanged: (id) {
        project.heroClipId = id;
        onPreviewUpdated();
        onChanged();
      },
    );
  }

  Widget _streetviewTab() => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      OutputThemePicker(project: project, onChanged: onChanged),
      StreetviewJourneyControls(project: project, onChanged: onChanged),
    ],
  );

  Widget _mapsEditTab() => ListView(
    key: ValueKey(
      prioritizeHeader ? 'place-inspector-header' : 'place-inspector-0',
    ),
    padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
    children: [
      if (prioritizeHeader) ..._fields(2),
      ..._fields(0),
      if (!prioritizeHeader) ..._fields(2),
      EditorDisclosure(
        title: 'Motion',
        children: [
          EditorNumberField(
            label: 'Reveal duration',
            unit: 's',
            value: project.sheetIntroSeconds,
            min: 0,
            max: 2,
            onChanged: (value) {
              project.sheetIntroSeconds = value < .1 ? 0 : value;
              onPreviewUpdated();
              onChanged();
            },
          ),
          EditorNumberField(
            label: 'Slide speed',
            unit: 's',
            digits: 2,
            value: project.slideSeconds,
            min: .15,
            max: .8,
            onChanged: (value) {
              project.slideSeconds = value;
              onChanged();
            },
          ),
          const Text('Slide time is included in each clip’s duration.'),
          TextButton(
            onPressed: () {
              for (final clip in project.clips) {
                clip.duration = 1.56;
                clip.normalize();
              }
              project.slideSeconds = .35;
              onPreviewUpdated();
              onChanged();
            },
            child: const Text('Use reference pace · 1.56s per card'),
          ),
        ],
      ),
      for (final (index, label) in [
        (1, 'Look'),
        (3, 'Place buttons'),
        (4, 'Featured review'),
      ])
        EditorDisclosure(title: label, children: _fields(index)),
    ],
  );

  List<Widget> _fields(int section) => switch (section) {
    0 => [
      EditorSectionCard(
        title: const Text('Place details'),
        spacing: 0,
        children: [
          FilledButton.icon(
            onPressed: onFindPlace,
            icon: const Icon(Icons.search, size: 18),
            label: const Text('Find a place on Google Maps'),
          ),
          const SizedBox(height: 16),
          _field('Place name', nameController),
          _field('Category & description', categoryController),
          _field('Address', addressController),
        ],
      ),
      EditorDisclosure(
        title: 'More place details',
        children: [
          _field(
            'Rating',
            ratingController,
            keyboard: const TextInputType.numberWithOptions(decimal: true),
          ),
          _field('Local / alternate place name', localNameController),
          _field(
            'Review count',
            reviewsController,
            keyboard: TextInputType.number,
          ),
          _field('Price / price range', priceController),
          _field('Hours / open status', hoursController),
        ],
      ),
    ],
    1 => [
      OutputThemePicker(project: project, onChanged: onChanged),
      EditorSectionCard(
        title: const Text('Story controls'),
        children: [
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Close button'),
            value: project.storyChromeClose,
            onChanged: (v) {
              project.storyChromeClose = v;
              onChanged();
            },
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Text tool (Aa)'),
            value: project.storyChromeText,
            onChanged: (v) {
              project.storyChromeText = v;
              onChanged();
            },
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Stickers & emoji'),
            value: project.storyChromeStickers,
            onChanged: (v) {
              project.storyChromeStickers = v;
              onChanged();
            },
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Music tool'),
            value: project.storyChromeMusic,
            onChanged: (v) {
              project.storyChromeMusic = v;
              onChanged();
            },
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Effects & filters'),
            value: project.storyChromeEffects,
            onChanged: (v) {
              project.storyChromeEffects = v;
              onChanged();
            },
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Like button'),
            value: project.storyChromeLike,
            onChanged: (v) {
              project.storyChromeLike = v;
              onChanged();
            },
          ),
        ],
      ),
    ],
    2 => [
      TemplateContentEditor(
        project: project,
        loading: importing,
        showReview: false,
        onChanged: onChanged,
        onLoadMap: onLoadMap,
        useApiHeaders: useApiHeaders && apiKey.isNotEmpty,
        onUploadMap: onUploadMap,
      ),
      if (project.headerMode == 'photo' && project.clips.isNotEmpty)
        _heroPicker(),
      if (project.headerMode == 'photo' && project.clips.isEmpty)
        TextButton.icon(
          onPressed: onGoToTimeline,
          icon: const Icon(Icons.add_photo_alternate_outlined),
          label: const Text('Add media in Clips'),
        ),
    ],
    3 => [
      PlaceActionsEditor(
        key: ValueKey('actions-${project.id}-${project.place.placeId}'),
        place: project.place,
        onChanged: onChanged,
      ),
    ],
    _ => [
      TemplateContentEditor(
        project: project,
        loading: importing,
        showHeader: false,
        onChanged: onChanged,
        onLoadMap: onLoadMap,
        useApiHeaders: useApiHeaders && apiKey.isNotEmpty,
        onUploadMap: onUploadMap,
      ),
    ],
  };

  @override
  Widget build(BuildContext context) {
    return project.isStreetview ? _streetviewTab() : _mapsEditTab();
  }
}
