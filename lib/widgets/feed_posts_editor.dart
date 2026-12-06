import 'dart:io';
import 'package:flutter/material.dart';
import '../model/project.dart';
import 'editor_section_card.dart';
import 'clip_inspector_layout.dart';
import 'clip_properties.dart';

class FeedPostsEditor extends StatelessWidget {
  final ReelProject project;
  final int selectedIndex;
  final bool busy;
  final VoidCallback onPickMedia;
  final ValueChanged<int> onSelectPost;
  final VoidCallback onRemovePost;
  final void Function(int index, int delta) onMovePost;
  final ValueChanged<ReelClip> onPickAvatar;
  final VoidCallback onChanged;

  const FeedPostsEditor({
    super.key,
    required this.project,
    required this.selectedIndex,
    required this.busy,
    required this.onPickMedia,
    required this.onSelectPost,
    required this.onRemovePost,
    required this.onMovePost,
    required this.onPickAvatar,
    required this.onChanged,
  });

  TextStyle? _mutedStyle(BuildContext context) {
    final theme = Theme.of(context);
    return theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
  }

  Widget _field(
    String label,
    String value,
    ValueChanged<String> change, {
    int lines = 1,
    int max = 180,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextFormField(
      key: ValueKey('feed-post-$label-$selectedIndex-${project.id}'),
      initialValue: value,
      maxLength: max,
      maxLines: lines,
      decoration: InputDecoration(labelText: label, counterText: ''),
      onChanged: (v) {
        change(v);
        onChanged();
      },
    ),
  );

  List<Widget> _postFields(BuildContext context, ReelClip c, int tool) {
    final colors = Theme.of(context).colorScheme;
    final post = c.post;
    return switch (tool) {
      0 => [
        _field('Username', post.username, (v) => post.username = v, max: 40),
        Row(
          children: [
            CircleAvatar(
              radius: 24,
              backgroundColor: colors.secondaryContainer,
              foregroundColor: colors.onSecondaryContainer,
              backgroundImage: post.avatarPath != null
                  ? FileImage(File(post.avatarPath!))
                  : null,
              child: post.avatarPath == null ? const Icon(Icons.person) : null,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: OutlinedButton(
                onPressed: busy ? null : () => onPickAvatar(c),
                child: const Text('Choose profile photo'),
              ),
            ),
            if (post.avatarPath != null)
              IconButton(
                tooltip: 'Remove profile photo',
                onPressed: () {
                  post.avatarPath = null;
                  onChanged();
                },
                icon: const Icon(Icons.close),
              ),
          ],
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Verified badge'),
          value: post.verified,
          onChanged: (v) {
            post.verified = v;
            onChanged();
          },
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Already following'),
          subtitle: const Text('Hide the follow plus on the profile photo.'),
          value: post.following,
          onChanged: (v) {
            post.following = v;
            onChanged();
          },
        ),
      ],
      1 => [
        _field(
          'Post title',
          post.title,
          (v) => post.title = v,
          lines: 2,
          max: 100,
        ),
        _field(
          'Caption & hashtags',
          post.caption,
          (v) => post.caption = v,
          lines: 4,
          max: 400,
        ),
        _field('Sound label', post.sound, (v) => post.sound = v, max: 80),
        Text(
          'The sound label is decorative. '
          'Choose actual background music in Audio.',
          style: _mutedStyle(context),
        ),
      ],
      _ => [
        _field('Likes', post.likes, (v) => post.likes = v, max: 12),
        _field('Comments', post.comments, (v) => post.comments = v, max: 12),
        _field('Saves', post.saves, (v) => post.saves = v, max: 12),
        _field('Shares', post.shares, (v) => post.shares = v, max: 12),
      ],
    };
  }

  @override
  Widget build(BuildContext context) {
    return ClipInspectorLayout(
      project: project,
      selectedIndex: selectedIndex,
      summary: '${project.clips.length} posts',
      importing: busy,
      onAddMedia: onPickMedia,
      onSelect: onSelectPost,
      onMove: onMovePost,
      action: project.clips.isEmpty
          ? null
          : IconButton(
              onPressed: busy ? null : onRemovePost,
              tooltip: 'Remove post',
              icon: const Icon(Icons.delete_outline),
            ),
      child: project.clips.isEmpty
          ? const Center(child: Text('One post per photo or video'))
          : KeyedSubtree(
              key: ValueKey(project.clips[selectedIndex].id),
              child: ListView(
                key: const ValueKey('feed-clip-controls'),
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                children: [
                  ClipProperties(
                    clip: project.clips[selectedIndex],
                    durationLabel: 'Post duration',
                    onChanged: onChanged,
                  ),
                  for (final (tool, title) in [
                    (0, 'Post identity'),
                    (1, 'Caption'),
                    (2, 'Post stats'),
                  ])
                    EditorDisclosure(
                      key: ValueKey((project.clips[selectedIndex].id, tool)),
                      title: title,
                      children: _postFields(
                        context,
                        project.clips[selectedIndex],
                        tool,
                      ),
                    ),
                ],
              ),
            ),
    );
  }
}
