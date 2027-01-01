/// Keeps members' photos on the phone for two weeks, so a photo is downloaded
/// once and not on every visit. That is faster, and saves the member's data
/// and our bill.
///
/// Only photos the server shows to members (`published/`) are kept. An ID or a
/// live photo that the team opens is never written to the phone. Everything
/// goes when the member signs out.
library;

import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:path_provider/path_provider.dart';

abstract final class PhotoStore {
  static const Duration keepFor = Duration(days: 14);

  /// Where the photos are kept. Tests give a folder of their own.
  @visibleForTesting
  static Future<Directory> Function() root = getTemporaryDirectory;

  static final HttpClient _client = HttpClient()..autoUncompress = false;
  static bool _tidied = false;

  /// The name of the photo behind [url], or null if it may not be kept. The
  /// rest of a link changes every time and ends within the hour.
  static String? nameOf(String url) {
    final Uri? uri = Uri.tryParse(url);
    if (uri == null) return null;
    final String path;
    try {
      path = Uri.decodeComponent(uri.path);
    } on ArgumentError {
      return null;
    }
    final int at = path.indexOf('/published/');
    return at < 0 || path.contains('..') ? null : path.substring(at + 1).replaceAll('/', '_');
  }

  static Future<File?> _fileFor(String url) async {
    final String? name = nameOf(url);
    if (name == null) return null;
    try {
      final Directory dir = Directory('${(await root()).path}/member_photos');
      await dir.create(recursive: true);
      if (!_tidied) {
        _tidied = true;
        unawaited(_tidy(dir));
      }
      return File('${dir.path}/$name');
    } on Object {
      // No folder to keep it in. The photo still shows.
      return null;
    }
  }

  /// The photo at [url], from the phone if it is there.
  static Future<Uint8List> load(String url) async {
    final File? file = await _fileFor(url);
    if (file != null) {
      try {
        if (await file.exists()) {
          final Uint8List kept = await file.readAsBytes();
          if (kept.isNotEmpty) return kept;
        }
      } on FileSystemException {
        // Read from the server instead.
      }
    }
    final Uri uri = Uri.parse(url);
    final HttpClientResponse response = await (await _client.getUrl(uri)).close();
    if (response.statusCode != HttpStatus.ok) {
      await response.drain<List<int>>(<int>[]);
      throw NetworkImageLoadException(statusCode: response.statusCode, uri: uri);
    }
    final Uint8List bytes = await consolidateHttpClientResponseBytes(response);
    if (bytes.isEmpty) throw NetworkImageLoadException(statusCode: response.statusCode, uri: uri);
    if (file != null) unawaited(_save(file, bytes));
    return bytes;
  }

  /// Written beside it first, so half a photo is never taken for a whole one.
  static Future<void> _save(File file, Uint8List bytes) async {
    try {
      final File part = File('${file.path}.${identityHashCode(bytes)}.part');
      await part.writeAsBytes(bytes, flush: true);
      await part.rename(file.path);
    } on FileSystemException {
      // A full phone. It is downloaded again next time.
    }
  }

  /// Forgets a photo that could not be opened.
  static Future<void> forget(String url) async {
    try {
      await (await _fileFor(url))?.delete();
    } on FileSystemException {
      // Already gone.
    }
  }

  static Future<void> _tidy(Directory dir) async {
    final DateTime old = DateTime.now().subtract(keepFor);
    try {
      await for (final FileSystemEntity f in dir.list()) {
        if ((await f.stat()).modified.isBefore(old)) await f.delete();
      }
    } on FileSystemException {
      // Tried again the next time the app starts.
    }
  }

  static const Set<String> _personal = <String>{'jpg', 'jpeg', 'png', 'webp', 'heic', 'pdf', 'part'};

  /// On signing out: every photo and file of this account that is still in the
  /// app's temporary folder, also what the member picked or shared.
  static Future<void> forgetAll() async {
    try {
      await for (final FileSystemEntity f in (await root()).list(recursive: true, followLinks: false)) {
        final String name = f.uri.pathSegments.last.toLowerCase();
        if (f is File && (_personal.contains(name.split('.').last) || name == exportName || name == _oldExportName)) {
          await f.delete().catchError((Object _) => f);
        }
      }
    } on Object {
      // Leaving must never fail on this.
    }
  }

  /// The file "Download my data" makes.
  static const String exportName = 'myqalb-data.json';
  /// Its name up to build 19, so an old one is still cleared.
  static const String _oldExportName = 'my-nikah-data.json';
}

/// A photo from the server, kept by [PhotoStore].
@immutable
class MemberPhoto extends ImageProvider<MemberPhoto> {
  const MemberPhoto(this.url);

  final String url;

  @override
  Future<MemberPhoto> obtainKey(ImageConfiguration configuration) => SynchronousFuture<MemberPhoto>(this);

  @override
  ImageStreamCompleter loadImage(MemberPhoto key, ImageDecoderCallback decode) =>
      MultiFrameImageStreamCompleter(codec: _open(key, decode), scale: 1, debugLabel: 'member photo');

  static Future<ui.Codec> _open(MemberPhoto key, ImageDecoderCallback decode) async {
    try {
      return await decode(await ui.ImmutableBuffer.fromUint8List(await PhotoStore.load(key.url)));
    } on Object {
      // Not remembered as broken, so it is tried again.
      scheduleMicrotask(() => PaintingBinding.instance.imageCache.evict(key));
      unawaited(PhotoStore.forget(key.url));
      rethrow;
    }
  }

  @override
  bool operator ==(Object other) => other is MemberPhoto && other.url == url;

  @override
  int get hashCode => url.hashCode;
}
