// Photos are downloaded once and kept for a while, but never an ID, and never
// after signing out.
import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:nikah_app/services/photo_store.dart';

void main() {
  late Directory dir;
  late HttpServer server;
  int downloads = 0;
  final List<int> photo = List<int>.generate(400, (int i) => i % 251);

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('photo_store_test');
    PhotoStore.root = () async => dir;
    downloads = 0;
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((HttpRequest r) {
      downloads++;
      if (r.uri.path.contains('gone')) {
        r.response.statusCode = 404;
      } else {
        r.response.add(photo);
      }
      unawaited(r.response.close());
    });
  });
  tearDown(() async {
    await server.close(force: true);
    await dir.delete(recursive: true);
  });

  String link(String path, String signature) => 'http://127.0.0.1:${server.port}/bucket/$path?X-Signature=$signature';
  Future<List<File>> kept() async =>
      <File>[await for (final FileSystemEntity f in dir.list(recursive: true)) if (f is File) f];
  Future<void> saved(int files) async {
    for (int i = 0; i < 100 && (await kept()).where((File f) => !f.path.endsWith('.part')).length < files; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
  }

  test('a photo has one name, however its link changes, and nothing else may be kept', () {
    const String real = 'https://storage.googleapis.com/b/published/u1/3-0.jpg?X-Goog-Signature=abc';
    expect(PhotoStore.nameOf(real), 'published_u1_3-0.jpg');
    expect(PhotoStore.nameOf('http://10.0.2.2:9199/v0/b/b/o/x%2Fpublished%2Fu1%2F3-0.jpg?alt=media&token=t'), 'published_u1_3-0.jpg');
    for (final String url in <String>[
      'https://storage.googleapis.com/b/verification/u1/name-proof/1.jpg?X=1',
      'https://storage.googleapis.com/b/photos/u1/1.jpg?X=1',
      'https://storage.googleapis.com/b/published/u1/../../verification/1.jpg',
      '%%%',
      '',
    ]) {
      expect(PhotoStore.nameOf(url), isNull, reason: url);
    }
  });

  test('the same photo is downloaded once, also with a new link', () async {
    final Uint8List first = await PhotoStore.load(link('published/u1/1-0.jpg', 'one'));
    expect(first, photo);
    await saved(1);
    expect(await PhotoStore.load(link('published/u1/1-0.jpg', 'two')), photo);
    expect(downloads, 1);
    // A new version of the profile has photos of its own.
    await PhotoStore.load(link('published/u1/2-0.jpg', 'one'));
    expect(downloads, 2);
  });

  test('an ID the team opens is never written to the phone', () async {
    await PhotoStore.load(link('verification/u1/name-proof/1.jpg', 'one'));
    await PhotoStore.load(link('verification/u1/name-proof/1.jpg', 'one'));
    expect(downloads, 2);
    expect(await kept(), isEmpty);
  });

  test('a photo that is gone is an error, and is not remembered', () async {
    await expectLater(PhotoStore.load(link('published/u1/gone.jpg', 'one')), throwsA(isA<Exception>()));
    expect(await kept(), isEmpty);
  });

  test('signing out takes every photo and file of the account off the phone', () async {
    await PhotoStore.load(link('published/u1/1-0.jpg', 'one'));
    await saved(1);
    for (final String name in <String>['scaled_id.JPG', 'biodata.pdf', PhotoStore.exportName, 'other.json']) {
      await File('${dir.path}/$name').writeAsString('x');
    }
    await PhotoStore.forgetAll();
    expect((await kept()).map((File f) => f.uri.pathSegments.last), <String>['other.json']);
  });
}
