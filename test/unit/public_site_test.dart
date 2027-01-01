// The public website: the pages Google Play links to, and the file that lets
// links open the app. They must agree with the app and with the server.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  const List<String> pages = <String>['index', 'privacy', 'terms', 'delete-account', 'ref'];
  String page(String name) => File('public/$name.html').readAsStringSync();

  test('hosting serves the public folder, with clean urls', () {
    final Map<String, dynamic> config =
        jsonDecode(File('firebase.json').readAsStringSync()) as Map<String, dynamic>;
    // One project, three sites: public, admin and landing.
    final List<Map<String, dynamic>> sites =
        (config['hosting'] as List<dynamic>).cast<Map<String, dynamic>>();
    Map<String, dynamic> site(String target) =>
        sites.firstWhere((Map<String, dynamic> s) => s['target'] == target);
    expect(site('public')['public'], 'public');
    expect(site('public')['cleanUrls'], isTrue);
    // The live legal pages are on the landing site, so its addresses must be clean too.
    expect(site('landing')['public'], 'landing/dist');
    expect(site('landing')['cleanUrls'], isTrue);
    for (final String name in <String>['privacy', 'terms', 'delete-account']) {
      expect(File('landing/src/pages/$name.html').existsSync(), isTrue, reason: name);
    }
  });

  test('every page exists, has a title, and links the policies and deletion', () {
    for (final String name in pages) {
      final String html = page(name);
      expect(html, startsWith('<!doctype html>'), reason: name);
      expect(RegExp('<title>[^<]+</title>').hasMatch(html), isTrue, reason: name);
      for (final String link in <String>['/privacy', '/terms', '/delete-account']) {
        if (link == '/$name') continue;
        expect(html, contains('href="$link"'), reason: '$name links $link');
      }
    }
  });

  test('no page shows a placeholder address', () {
    for (final String name in <String>[...pages, 'p']) {
      expect(page(name), isNot(contains('@example.com')), reason: name);
    }
  });

  test('App Links name this app', () {
    final List<dynamic> links =
        jsonDecode(File('public/.well-known/assetlinks.json').readAsStringSync()) as List<dynamic>;
    final Map<String, dynamic> target = (links.single as Map<String, dynamic>)['target'] as Map<String, dynamic>;
    final String gradle = File('android/app/build.gradle.kts').readAsStringSync();
    expect(gradle, contains('applicationId = "${target['package_name']}"'));
  });

  test('web deletion calls the real function, in the region it is deployed to', () {
    final String html = page('delete-account');
    final String region = RegExp(r"region: '([a-z0-9-]+)'")
        .firstMatch(File('functions/src/shared.ts').readAsStringSync())!
        .group(1)!;
    expect(html, contains("functions('$region').httpsCallable('requestAccountDeletion')"));
    expect(File('functions/src/account.ts').readAsStringSync(), contains('export const requestAccountDeletion'));
  });

  test('the release script refuses drafts and placeholders', () {
    final String script = File('tool/build_release.sh').readAsStringSync();
    for (final String marker in <String>['draft-notice', 'example', 'REPLACE_WITH']) {
      expect(script, contains(marker));
    }
    // And the drafts are still marked, so that check has something to catch.
    expect(page('privacy'), contains('id="draft-notice"'));
    expect(page('terms'), contains('id="draft-notice"'));
  });
}
