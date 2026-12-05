import '../../../model/reel_clip.dart';
import 'orbit_dolly.dart';
import 'orbit_media_pose.dart';
import 'orbit_scene.dart';

/// Evaluates the camera along a sequence of placed clips.
class OrbitJourney {
  final List<ReelClip> clips;
  final OrbitScene? Function(String?) sceneFor;
  const OrbitJourney(this.clips, this.sceneFor);

  int directionAt(int index) =>
      OrbitDolly.orbitDirectionFor(clips, index, sceneFor);

  OrbitMediaPose poseAt(
    int index,
    String kind,
    double progress, {
    bool approaching = false,
  }) {
    final media = clips[index].streetview;
    final scene = sceneFor(media.mapPath);
    return OrbitMediaPose.at(
      kind,
      progress,
      scene: scene,
      wallId: media.wallId,
      closeApproach:
          approaching && OrbitDolly.continuesSamePin(clips, index, scene),
      orbitDirection: directionAt(index),
    );
  }
}
