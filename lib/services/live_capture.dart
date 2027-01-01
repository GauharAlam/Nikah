import 'dart:async';

import 'package:flutter/services.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';

/// When and where a live photo was taken. Recorded with it, for verification only.
class LiveCapture {
  const LiveCapture({
    required this.at,
    required this.latitude,
    required this.longitude,
    required this.accuracy,
    this.place = '',
    this.mocked = false,
  });

  final DateTime at;
  final double latitude;
  final double longitude;

  /// In metres.
  final double accuracy;

  /// Such as "Delhi, India". Empty when the phone could not name it.
  final String place;

  /// The phone said another app made this place up.
  final bool mocked;

  Map<String, dynamic> toMap() => <String, dynamic>{
        'at': at.millisecondsSinceEpoch,
        'lat': latitude,
        'lng': longitude,
        'accuracy': accuracy,
        'place': place,
        'mocked': mocked,
      };
}

class LivePhoto {
  const LivePhoto(this.path, this.capture);
  final String path;
  final LiveCapture capture;
}

/// Something to turn on before a live photo can be taken.
enum CaptureNeed {
  /// Location is off for the whole phone.
  location,

  /// MyQalb was not allowed to see the location yet, and may still ask.
  permission,

  /// The phone does not let MyQalb ask again: only its settings can.
  permissionInSettings,

  /// Date and time are set by hand.
  clock,
}

/// The phone's camera, location and clock. Tests put their own in [instance].
class CaptureDevice {
  const CaptureDevice();

  static CaptureDevice instance = const CaptureDevice();

  /// The phone said it will not ask again. It tells this only when asked, so it is kept.
  static bool _askInSettings = false;

  static const MethodChannel _clock = MethodChannel('com.gauharalam.nikah/clock');

  /// What still has to be turned on. Empty: ready.
  Future<Set<CaptureNeed>> needs() async {
    final LocationPermission permission = await Geolocator.checkPermission();
    return <CaptureNeed>{
      if (!await Geolocator.isLocationServiceEnabled()) CaptureNeed.location,
      if (permission != LocationPermission.whileInUse && permission != LocationPermission.always)
        permission == LocationPermission.deniedForever || _askInSettings
            ? CaptureNeed.permissionInSettings
            : CaptureNeed.permission,
      if (!await _automaticClock()) CaptureNeed.clock,
    };
  }

  /// Where the phone cannot say, the server still compares the time with its own.
  Future<bool> _automaticClock() async {
    try {
      return await _clock.invokeMethod<bool>('isAutomatic') ?? true;
    } on MissingPluginException {
      return true;
    } on PlatformException {
      return true;
    }
  }

  /// Asks, or opens the settings page for [need].
  Future<void> fix(CaptureNeed need) async {
    switch (need) {
      case CaptureNeed.location:
        await Geolocator.openLocationSettings();
      case CaptureNeed.permission:
        _askInSettings = await Geolocator.requestPermission() == LocationPermission.deniedForever;
      case CaptureNeed.permissionInSettings:
        _askInSettings = false; // They may choose "Ask every time" there.
        await Geolocator.openAppSettings();
      case CaptureNeed.clock:
        await _clock.invokeMethod<void>('openSettings');
    }
  }

  /// Finds the place, then opens the camera. Never the gallery. Null when the
  /// member closed the camera. Throws when the place cannot be found.
  Future<LivePhoto?> take() async {
    final Position at = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(accuracy: LocationAccuracy.medium, timeLimit: Duration(seconds: 20)),
    );
    final XFile? file = await ImagePicker().pickImage(
      source: ImageSource.camera,
      preferredCameraDevice: CameraDevice.front,
      maxWidth: 1600,
      imageQuality: 85,
    );
    if (file == null) return null;
    final DateTime taken = DateTime.now();
    return LivePhoto(
      file.path,
      LiveCapture(
        at: taken,
        latitude: at.latitude,
        longitude: at.longitude,
        accuracy: at.accuracy,
        place: await _nameOf(at),
        mocked: at.isMocked,
      ),
    );
  }

  Future<String> _nameOf(Position at) async {
    try {
      final List<Placemark> found = await Geocoding()
          .placemarkFromCoordinates(at.latitude, at.longitude)
          .timeout(const Duration(seconds: 6));
      if (found.isEmpty) return '';
      final Placemark p = found.first;
      final String? city = (p.locality ?? '').isEmpty ? p.subAdministrativeArea : p.locality;
      return <String?>[city, p.administrativeArea, p.country]
          .whereType<String>()
          .where((String s) => s.isNotEmpty)
          .join(', ');
    } on Object {
      return ''; // The coordinates are what counts.
    }
  }
}
