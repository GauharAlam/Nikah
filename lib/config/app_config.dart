import 'package:flutter/foundation.dart';

/// Which backend a build talks to.
enum BackendMode { firebase, emulator, demo }

/// Build-time switches.
class AppConfig {
  AppConfig._();

  static const String _backend = String.fromEnvironment('BACKEND');

  /// Host of the local Firebase emulators. Android emulators reach the
  /// development machine at 10.0.2.2.
  static const String emulatorHost =
      String.fromEnvironment('EMULATOR_HOST', defaultValue: '10.0.2.2');

  /// Release builds are always Firebase, whatever was passed, so a fake backend
  /// can never reach members. Debug builds default to the local demo.
  static BackendMode resolveMode(String value, {required bool release}) {
    if (release) return BackendMode.firebase;
    return switch (value) {
      'firebase' => BackendMode.firebase,
      'emulator' => BackendMode.emulator,
      _ => BackendMode.demo,
    };
  }

  static BackendMode get mode => resolveMode(_backend, release: kReleaseMode);

  /// This build's number, the part after + in pubspec.yaml. The team can
  /// require a newer one from admin Settings. A test keeps the two the same.
  static const int build = 19;

  /// The version as members see it, such as 1.0.0+17. The first part is the
  /// part before + in pubspec.yaml, and the same test checks it.
  static const String version = '1.0.0+$build';

  /// The only code the demo sign-in accepts. Real codes come from Firebase.
  static const String demoOtp = '123456';

  /// Demo builds run on seeded local data and show a permanent banner.
  static bool get isDemo => mode == BackendMode.demo;

  /// The guardian portal and chaperoned chat have no server support, so they
  /// stay out of production builds. Family Circle is the real feature.
  static bool get guardianFeatures => isDemo;

  /// Shown in invites and on the biodata. Set to the store link before release.
  static const String appLink = String.fromEnvironment(
    'APP_LINK',
    defaultValue: 'https://example.com/app',
  );

  /// The website that opens shared profile links (`/p/<id>`) and serves the
  /// Android download.
  static const String shareSite = String.fromEnvironment(
    'SHARE_SITE',
    defaultValue: 'https://nikah-prod.web.app',
  );

  /// Where members write for help, and the policies. Set the policy links before release.
  static const String supportEmail = String.fromEnvironment(
    'SUPPORT_EMAIL',
    defaultValue: 'myqalbapp@gmail.com',
  );
  static const String termsUrl = String.fromEnvironment(
    'TERMS_URL',
    defaultValue: 'https://example.com/terms',
  );
  static const String privacyUrl = String.fromEnvironment(
    'PRIVACY_URL',
    defaultValue: 'https://example.com/privacy',
  );
}

/// The product's name. Rename here, then update the platform labels.
class AppBrand {
  AppBrand._();
  static const String name = 'MyQalb';
}
