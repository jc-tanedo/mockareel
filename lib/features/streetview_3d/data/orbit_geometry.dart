import 'dart:async';
import 'dart:convert';
import 'dart:io';
import '../../../model/project.dart';
import '../../../services/place_coordinates.dart';

/// Resolves and captures missing geometry for the editor's current journey.
class OrbitGeometry {
  final ReelProject Function() project;
  final bool Function() isActive;
  final Future<String> Function(double, double) fetchGeometry;
  final Future<File> Function(String, List<int>) writeMapAsset;
  final Future<File?> Function(PlaceDetails) fetchOverview;
  final void Function() onProgress, onResolved, onCaptured;
  OrbitLocation? fetching;

  OrbitGeometry({
    required this.project,
    required this.isActive,
    required this.fetchGeometry,
    required this.writeMapAsset,
    required this.fetchOverview,
    required this.onProgress,
    required this.onResolved,
    required this.onCaptured,
  });

  bool failed(OrbitLocation location) => _failedPins.contains(_pin(location));

  void retry(OrbitLocation location) {
    _failedPins.remove(_pin(location));
    unawaited(fetchMissing());
  }

  final _failedPins = <(String, double?, double?)>{};
  (String, double?, double?) _pin(OrbitLocation l) =>
      (l.id, l.place.latitude, l.place.longitude);

  Future<void> fetchMissing() async {
    if (!isActive() || !project().isStreetview3d || fetching != null) {
      return;
    }
    final reel = project();
    final locations = reel.streetview.locations;
    final location = locations
        .where(
          (l) =>
              (l.mapPath == null || !l.place.hasCoordinates) &&
              !_failedPins.contains(_pin(l)),
        )
        .firstOrNull;
    if (location == null) return;
    final key = _pin(location);
    final place = location.place;
    final previousPath = location.mapPath;
    bool current() =>
        isActive() &&
        locations.contains(location) &&
        identical(reel, project()) &&
        location.place == place &&
        location.mapPath == previousPath &&
        _pin(location) == key;
    fetching = location;
    onProgress();
    try {
      if (!place.hasCoordinates) {
        final pin = await PlaceCoordinates.resolve(place);
        if (!current()) return;
        if (pin == null) {
          _failedPins.add(key);
          return;
        }
        place.latitude = pin.$1;
        place.longitude = pin.$2;
        for (final clip in reel.clips) {
          final media = clip.streetview;
          if (media.locationId == location.id && !media.place.hasCoordinates) {
            media.place.latitude = pin.$1;
            media.place.longitude = pin.$2;
          }
        }
        onResolved();
        // The next pass downloads missing geometry with the resolved pin.
        return;
      }
      final json = await fetchGeometry(place.latitude!, place.longitude!);
      if (!current()) return;
      final file = await writeMapAsset(
        'orbit-${newId()}.json',
        utf8.encode(json),
      );
      if (!current()) {
        await file.delete();
        return;
      }
      final overview = location.overviewPath == null
          ? await fetchOverview(location.place)
          : null;
      if (!current()) {
        await file.delete();
        if (overview != null) await overview.delete();
        return;
      }
      if (overview != null) {
        if (location.overviewPath == null) {
          location.overviewPath = overview.path;
        } else {
          await overview.delete();
        }
      }
      location.mapPath = file.path;
      for (final clip in reel.clips.where(
        (c) => c.streetview.locationId == location.id,
      )) {
        clip.streetview.mapPath ??= file.path;
      }
      onCaptured();
    } catch (_) {
      if (current()) _failedPins.add(key);
    } finally {
      fetching = null;
      if (isActive()) {
        onProgress();
        unawaited(fetchMissing());
      }
    }
  }
}
