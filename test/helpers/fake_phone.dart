import 'package:nikah_app/services/live_capture.dart';

/// A phone for the live photo: what is off, what was opened, and a camera that always works.
class FakePhone extends CaptureDevice {
  Set<CaptureNeed> missing = <CaptureNeed>{};
  final List<CaptureNeed> opened = <CaptureNeed>[];
  int photos = 0;
  bool noPlace = false;

  @override
  Future<Set<CaptureNeed>> needs() async => Set<CaptureNeed>.of(missing);

  @override
  Future<void> fix(CaptureNeed need) async => opened.add(need);

  @override
  Future<LivePhoto?> take() async {
    if (noPlace) throw StateError('no place');
    photos++;
    return LivePhoto(
      '/none/$photos.jpg',
      LiveCapture(at: DateTime(2026, 12, 26, 15, 30), latitude: 25.6, longitude: 85.1, accuracy: 1500, place: 'Patna, Bihar, India'),
    );
  }
}
