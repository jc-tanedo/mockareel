import 'dart:math';
import 'm3_motion.dart';
import 'project.dart';

/// The same scene plan drives scrubbing, playback and native export.
class FeedScene {
  final String kind;
  final int postIndex;
  final double start, duration;
  const FeedScene(this.kind, this.postIndex, this.start, this.duration);
}

abstract final class FeedTimeline {
  static List<FeedScene> scenes(ReelProject p) {
    final result = <FeedScene>[];
    var start = 0.0;
    void add(String kind, int index, double seconds) {
      result.add(FeedScene(kind, index, start, seconds));
      start += seconds;
    }

    if (p.feed.introDuration > 0) {
      add(p.feed.hasSearch ? 'search' : 'home-open', 0, p.feed.introDuration);
    }
    for (var i = 0; i < p.clips.length; i++) {
      add('post', i, p.clips[i].duration);
    }
    if (p.feed.closeToHome) {
      add('home-close', max(0, p.clips.length - 1), p.feed.outroDuration);
    }
    return result;
  }

  static double duration(ReelProject p) =>
      scenes(p).fold(0, (n, s) => n + s.duration);

  static FeedScene at(ReelProject p, double time) {
    final all = scenes(p);
    return all.firstWhere(
      (s) => time < s.start + s.duration,
      orElse: () => all.isEmpty ? const FeedScene('post', 0, 0, 0) : all.last,
    );
  }

  static double postStart(ReelProject p, int index) => p.clips
      .take(index)
      .fold(
        max(0.0, p.feed.introDuration),
        (start, clip) => start + clip.duration,
      );

  static double transition(ReelProject p, int index) =>
      index == 0 ? 0 : min(p.slideSeconds, p.clips[index].duration * .45);

  static double searchExitDuration(ReelProject p) =>
      p.feed.hasSearch && p.clips.isNotEmpty
      ? min(0.28, p.clips.first.duration * 0.35)
      : 0.0;

  static double entry(ReelProject p, int index, double elapsed) =>
      entryOffset(elapsed, transition(p, index));

  static double entryOffset(double elapsed, double d) {
    if (d <= 0 || elapsed >= d) return 0;
    final q = M3Motion.quantize(elapsed, d);
    return 640.0 * (1.0 - M3Motion.defaultSpatial.at(q, d));
  }

  static double searchEnterScale(double progress) =>
      M3Motion.lerp(0.94, 1.0, M3Motion.defaultSpatial.eval(progress));
}
