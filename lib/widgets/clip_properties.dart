import 'package:flutter/material.dart';

import '../model/project.dart';
import 'editor_number_field.dart';
import 'editor_section_card.dart';

/// Timing and framing shared by every template's selected clip.
class ClipProperties extends StatelessWidget {
  final ReelClip clip;
  final VoidCallback onChanged;
  final String durationLabel;
  final bool showCardSize;
  final Widget? caption;

  const ClipProperties({
    super.key,
    required this.clip,
    required this.onChanged,
    this.durationLabel = 'Duration',
    this.showCardSize = false,
    this.caption,
  });

  @override
  Widget build(BuildContext context) {
    final timeDigits = clip.isGif ? 2 : 1;
    final canTrim = clip.isTimed && clip.maxTrimStart > .001;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        EditorNumberField(
          label: durationLabel,
          unit: 's',
          digits: timeDigits,
          value: clip.duration,
          min: clip.minDuration,
          max: clip.maxDuration,
          onChanged: (value) {
            clip.duration = value;
            clip.normalize();
            onChanged();
          },
        ),
        if (caption != null)
          Padding(padding: const EdgeInsets.only(bottom: 8), child: caption!),
        if (clip.isGif || canTrim)
          EditorDisclosure(
            title: 'Timing',
            children: [
              if (clip.isGif)
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Loop GIF'),
                  subtitle: const Text('Repeat to fill the clip duration'),
                  value: clip.loopGif,
                  onChanged: (value) {
                    clip.setGifLoop(value);
                    onChanged();
                  },
                ),
              if (canTrim)
                EditorNumberField(
                  label: 'Trim start',
                  unit: 's',
                  digits: timeDigits,
                  value: clip.trimStart,
                  min: 0,
                  max: clip.maxTrimStart,
                  onChanged: (value) {
                    clip.trimStart = value;
                    clip.normalize();
                    onChanged();
                  },
                ),
            ],
          ),
        EditorDisclosure(
          title: 'Framing',
          children: [
            if (showCardSize) ...[
              EditorNumberField(
                label: 'Card width',
                unit: ' px',
                scale: 328,
                digits: 0,
                value: clip.cardWidth,
                min: .45,
                max: 1,
                onChanged: (value) {
                  clip.cardWidth = value;
                  onChanged();
                },
              ),
              EditorNumberField(
                label: 'Card height',
                unit: ' px',
                scale: 250,
                digits: 0,
                value: clip.cardHeight,
                min: .55,
                max: 1,
                onChanged: (value) {
                  clip.cardHeight = value;
                  onChanged();
                },
              ),
            ],
            EditorNumberField(
              label: 'Zoom',
              unit: '×',
              digits: 2,
              value: clip.zoom,
              min: 1,
              max: 3,
              onChanged: (value) {
                clip.zoom = value;
                onChanged();
              },
            ),
            EditorNumberField(
              label: 'Horizontal crop',
              unit: '%',
              scale: 100,
              digits: 0,
              value: clip.panX,
              min: -1,
              max: 1,
              onChanged: (value) {
                clip.panX = value;
                onChanged();
              },
            ),
          ],
        ),
      ],
    );
  }
}
