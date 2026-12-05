import 'dart:math';
import 'feed.dart';
import 'feed_timeline.dart';
import 'ids.dart';
import 'place_details.dart';
import 'reel_clip.dart';
import 'streetview_data.dart';
import 'streetview_timeline.dart';
export 'ids.dart';
export 'place_details.dart';
export 'reel_clip.dart';
export 'streetview.dart';

class StoryTag {
  final String id;
  String text, style;
  double x, y, size, rotation;
  int color;
  StoryTag({
    String? id,
    this.text = 'Your text',
    this.style = 'badge',
    this.x = .5,
    this.y = .29,
    this.size = 18,
    this.rotation = 0,
    this.color = 0xffffffff,
  }) : id = id ?? newId() {
    normalize();
  }
  void normalize() {
    x = x.isFinite ? x.clamp(0, 1).toDouble() : .5;
    y = y.isFinite ? y.clamp(0, 1).toDouble() : .29;
    size = size.isFinite ? size.clamp(10, 48).toDouble() : 18;
    rotation = rotation.isFinite ? rotation.clamp(-3.14, 3.14).toDouble() : 0;
  }

  factory StoryTag.fromJson(Map<String, dynamic> j) => StoryTag(
    id: j['id'] as String?,
    text: j['text'] as String? ?? '',
    style: j['style'] as String? ?? 'badge',
    x: (j['x'] as num?)?.toDouble() ?? .5,
    y: (j['y'] as num?)?.toDouble() ?? .29,
    size: (j['size'] as num?)?.toDouble() ?? 18,
    rotation: (j['rotation'] as num?)?.toDouble() ?? 0,
    color: (j['color'] as num?)?.toInt() ?? 0xffffffff,
  );
  Map<String, dynamic> toJson() => {
    'id': id,
    'text': text,
    'style': style,
    'x': x,
    'y': y,
    'size': size,
    'rotation': rotation,
    'color': color,
  };
}

class MusicTrack {
  String path, name;
  double sourceDuration, trimStart, volume, fadeOutSeconds;
  bool loop;
  MusicTrack({
    required this.path,
    required this.name,
    required this.sourceDuration,
    this.trimStart = 0,
    this.volume = .7,
    this.loop = true,
    this.fadeOutSeconds = 0,
  }) {
    normalize();
  }
  void normalize() {
    sourceDuration = sourceDuration.isFinite ? max(0, sourceDuration) : 0;
    trimStart = trimStart.isFinite
        ? trimStart.clamp(0, max(0, sourceDuration - .1)).toDouble()
        : 0;
    volume = volume.isFinite ? volume.clamp(0, 1).toDouble() : .7;
    fadeOutSeconds = fadeOutSeconds.isFinite
        ? fadeOutSeconds.clamp(0, 5).toDouble()
        : 0;
  }

  factory MusicTrack.fromJson(Map<String, dynamic> j) => MusicTrack(
    path: j['path'] as String,
    name: j['name'] as String? ?? 'Music',
    sourceDuration: (j['sourceDuration'] as num?)?.toDouble() ?? 0,
    trimStart: (j['trimStart'] as num?)?.toDouble() ?? 0,
    volume: (j['volume'] as num?)?.toDouble() ?? .7,
    loop: j['loop'] != false,
    fadeOutSeconds: (j['fadeOutSeconds'] as num?)?.toDouble() ?? 0,
  );
  Map<String, dynamic> toJson() => {
    'path': path,
    'name': name,
    'sourceDuration': sourceDuration,
    'trimStart': trimStart,
    'volume': volume,
    'loop': loop,
    'fadeOutSeconds': fadeOutSeconds,
  };
}

class FeaturedReview {
  String author, text;
  int rating;
  bool enabled;
  FeaturedReview({
    this.author = '',
    this.text = '',
    this.rating = 5,
    this.enabled = true,
  }) {
    rating = rating.clamp(1, 5);
  }
  bool get visible => enabled && text.trim().isNotEmpty;
  factory FeaturedReview.fromJson(Map<String, dynamic> j) => FeaturedReview(
    author: j['author'] as String? ?? '',
    text: j['text'] as String? ?? '',
    rating: (j['rating'] as num?)?.toInt() ?? 5,
    enabled: j['enabled'] != false,
  );
  Map<String, dynamic> toJson() => {
    'author': author,
    'text': text,
    'rating': rating,
    'enabled': enabled,
  };
}

class ReelProject implements StreetviewJourney {
  final String id;
  String title, storyBadge;
  final String template;
  FeedSettings feed;
  @override
  StreetviewSettings streetview;
  bool get isStreetview3d => template == 'streetview-3d';
  bool get isStreetview => isStreetview3d || template == 'streetview';
  bool get isFeed => template == 'tiktok-feed';
  String? heroClipId;
  bool storyChromeClose;
  bool storyChromeText;
  bool storyChromeStickers;
  bool storyChromeMusic;
  bool storyChromeEffects;
  bool storyChromeLike;
  bool get storyChrome =>
      storyChromeClose ||
      storyChromeText ||
      storyChromeStickers ||
      storyChromeMusic ||
      storyChromeEffects ||
      storyChromeLike;
  set storyChrome(bool val) {
    storyChromeClose = val;
    storyChromeText = val;
    storyChromeStickers = val;
    storyChromeMusic = val;
    storyChromeEffects = val;
    storyChromeLike = val;
  }

  bool darkOutput;
  double slideSeconds, sheetIntroSeconds;
  String headerMode;
  String? mapHeaderPath;
  String mapSource;
  int mapZoom;
  FeaturedReview review;
  PlaceDetails place;
  @override
  final List<ReelClip> clips;
  final List<StoryTag> tags;
  MusicTrack? music;
  double clipAudioVolume;
  DateTime updatedAt;
  ReelProject({
    String? id,
    this.title = 'Untitled reel',
    this.template = 'maps-place',
    FeedSettings? feed,
    StreetviewSettings? streetview,
    this.storyBadge = '',
    bool? storyChrome,
    bool? storyChromeClose,
    bool? storyChromeText,
    bool? storyChromeStickers,
    bool? storyChromeMusic,
    bool? storyChromeEffects,
    bool? storyChromeLike,
    this.darkOutput = false,
    this.heroClipId,
    this.headerMode = 'map',
    this.mapHeaderPath,
    this.mapSource = 'upload',
    this.mapZoom = 15,
    double sheetIntroSeconds = .65,
    FeaturedReview? review,
    double slideSeconds = .48,
    PlaceDetails? place,
    List<ReelClip>? clips,
    List<StoryTag>? tags,
    this.music,
    double clipAudioVolume = 0,
    DateTime? updatedAt,
  }) : storyChromeClose = storyChromeClose ?? (storyChrome ?? false),
       storyChromeText = storyChromeText ?? (storyChrome ?? false),
       storyChromeStickers = storyChromeStickers ?? (storyChrome ?? false),
       storyChromeMusic = storyChromeMusic ?? (storyChrome ?? false),
       storyChromeEffects = storyChromeEffects ?? (storyChrome ?? false),
       storyChromeLike = storyChromeLike ?? (storyChrome ?? false),
       streetview = streetview ?? StreetviewSettings(),
       feed = feed ?? FeedSettings(),
       sheetIntroSeconds = sheetIntroSeconds.isFinite
           ? sheetIntroSeconds.clamp(0, 2).toDouble()
           : .65,
       review = review ?? FeaturedReview(),
       slideSeconds = slideSeconds.isFinite
           ? slideSeconds.clamp(.15, .8).toDouble()
           : .48,
       clipAudioVolume = clipAudioVolume.isFinite
           ? clipAudioVolume.clamp(0, 1).toDouble()
           : 0,
       id = id ?? newId(),
       place = place ?? PlaceDetails(),
       clips = clips ?? [],
       tags =
           tags ??
           [
             if (storyBadge.isNotEmpty)
               StoryTag(text: storyBadge, size: 11, x: .7, y: .3),
           ],
       updatedAt = updatedAt ?? DateTime.now();
  ReelClip? get heroClip {
    for (final clip in clips) {
      if (clip.id == heroClipId) return clip;
    }
    return clips.isEmpty ? null : clips.first;
  }

  double get duration {
    if (isFeed) return FeedTimeline.duration(this);
    if (isStreetview) return StreetviewTimeline.duration(this);
    return clips.fold(0, (sum, clip) => sum + clip.duration);
  }

  int clipAt(double seconds) {
    if (clips.isEmpty) return -1;
    if (isFeed) return FeedTimeline.at(this, seconds).postIndex;
    if (isStreetview) {
      return StreetviewTimeline.at(this, seconds).mediaIndex;
    }
    var end = 0.0;
    for (var i = 0; i < clips.length; i++) {
      end += clips[i].duration;
      if (seconds < end) return i;
    }
    return clips.length - 1;
  }

  double startOf(int index) {
    if (isFeed) return FeedTimeline.postStart(this, index);
    if (isStreetview) return StreetviewTimeline.mediaStart(this, index);
    return clips.take(index).fold(0, (sum, c) => sum + c.duration);
  }

  factory ReelProject.fromJson(Map<String, dynamic> json) => ReelProject(
    id: json['id'] as String?,
    title: json['title'] as String? ?? 'My place reel',
    template:
        const {
          'tiktok-feed',
          'streetview',
          'streetview-3d',
        }.contains(json['template'])
        ? json['template'] as String
        : 'maps-place',
    streetview: StreetviewSettings.fromJson(
      Map<String, dynamic>.from(json['streetview'] as Map? ?? {}),
    ),
    feed: FeedSettings.fromJson(
      Map<String, dynamic>.from(json['feed'] as Map? ?? {}),
    ),
    storyBadge: json['storyBadge'] as String? ?? '',
    tags:
        (json['tags'] as List?)
            ?.map((e) => StoryTag.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList() ??
        [
          if ((json['storyBadge'] as String? ?? '').isNotEmpty)
            StoryTag(
              text: json['storyBadge'] as String,
              size: 11,
              x: .7,
              y: .3,
            ),
        ],
    music: json['music'] == null
        ? null
        : MusicTrack.fromJson(Map<String, dynamic>.from(json['music'] as Map)),
    clipAudioVolume: (json['clipAudioVolume'] as num?)?.toDouble() ?? 0,
    storyChromeClose:
        json['storyChromeClose'] as bool? ?? (json['storyChrome'] == true),
    storyChromeText:
        json['storyChromeText'] as bool? ?? (json['storyChrome'] == true),
    storyChromeStickers:
        json['storyChromeStickers'] as bool? ?? (json['storyChrome'] == true),
    storyChromeMusic:
        json['storyChromeMusic'] as bool? ?? (json['storyChrome'] == true),
    storyChromeEffects:
        json['storyChromeEffects'] as bool? ?? (json['storyChrome'] == true),
    storyChromeLike:
        json['storyChromeLike'] as bool? ?? (json['storyChrome'] == true),
    darkOutput: json['darkOutput'] == true,
    heroClipId: json['heroClipId'] as String?,
    headerMode: json['headerMode'] as String? ?? 'photo',
    mapHeaderPath: json['mapHeaderPath'] as String?,
    mapSource: json['mapSource'] as String? ?? 'upload',
    mapZoom: (json['mapZoom'] as num?)?.toInt() ?? 15,
    sheetIntroSeconds: (json['sheetIntroSeconds'] as num?)?.toDouble() ?? 0,
    review: FeaturedReview.fromJson(
      Map<String, dynamic>.from(json['review'] as Map? ?? {}),
    ),
    slideSeconds: (json['slideSeconds'] as num?)?.toDouble() ?? .48,
    place: PlaceDetails.fromJson(
      Map<String, dynamic>.from(json['place'] as Map? ?? {}),
    ),
    clips: (json['clips'] as List? ?? [])
        .map((e) => ReelClip.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList(),
    updatedAt: DateTime.tryParse(json['updatedAt'] as String? ?? ''),
  );
  Map<String, dynamic> toJson() => {
    'version': 2,
    'id': id,
    'title': title,
    'storyBadge': storyBadge,
    'tags': tags.map((t) => t.toJson()).toList(),
    'music': music?.toJson(),
    'clipAudioVolume': clipAudioVolume,
    'storyChrome': storyChrome,
    'storyChromeClose': storyChromeClose,
    'storyChromeText': storyChromeText,
    'storyChromeStickers': storyChromeStickers,
    'storyChromeMusic': storyChromeMusic,
    'storyChromeEffects': storyChromeEffects,
    'storyChromeLike': storyChromeLike,
    'darkOutput': darkOutput,
    'heroClipId': heroClipId,
    'headerMode': headerMode,
    'mapHeaderPath': mapHeaderPath,
    'mapSource': mapSource,
    'mapZoom': mapZoom,
    'sheetIntroSeconds': sheetIntroSeconds,
    'review': review.toJson(),
    'slideSeconds': slideSeconds,
    'template': template,
    'feed': feed.toJson(),
    'streetview': streetview.toJson(),
    'place': place.toJson(),
    'clips': clips.map((e) => e.toJson()).toList(),
    'updatedAt': updatedAt.toIso8601String(),
  };
}
