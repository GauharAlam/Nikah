import 'dart:async';

import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_router.dart';
import 'config/app_config.dart';
import 'data/firebase_backend.dart';
import 'data/option_lists.dart';
import 'l10n/app_strings.dart';
import 'providers/app_store.dart';
import 'providers/demo_app_store.dart';
import 'services/app_lock.dart';
import 'services/privacy_shield.dart';
import 'widgets/university_badge.dart';
import 'theme/app_theme.dart';
import 'widgets/app_intro.dart';
import 'widgets/status_gate.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(
      <String>['Plus Jakarta Sans'],
      await rootBundle.loadString('assets/fonts/OFL.txt'),
    );
    yield LicenseEntryWithLineBreaks(
      <String>['DM Serif Display'],
      await rootBundle.loadString('assets/fonts/OFL-DMSerifDisplay.txt'),
    );
  });
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
    ),
  );
  await PrivacyShield.enable();
  await University.loadLogos();
  final SharedPreferences prefs = await SharedPreferences.getInstance();

  final AppStore store;
  Stream<AppStatus>? status;
  final BackendMode mode = AppConfig.mode;
  // The release check lets the compiler remove the demo from production.
  if (!kReleaseMode && mode == BackendMode.demo) {
    store = DemoAppStore(prefs);
  } else if (!kReleaseMode && mode == BackendMode.emulator) {
    await Firebase.initializeApp(options: _emulatorOptions);
    final FirebaseBackend backend = FirebaseBackend.emulator(AppConfig.emulatorHost);
    store = RemoteAppStore(prefs, backend);
    status = backend.watchStatus();
    _followUniversities(backend);
  } else {
    try {
      await Firebase.initializeApp();
    } on Object {
      runApp(const _SetupRequiredApp());
      return;
    }
    _reportCrashes();
    // A failure here must not stop the app. The server decides whether to require it.
    unawaited(FirebaseAppCheck.instance.activate().catchError((Object _) {}));
    final FirebaseBackend backend = FirebaseBackend();
    store = RemoteAppStore(prefs, backend);
    status = backend.watchStatus();
    _followUniversities(backend);
  }
  final GoRouter router = buildRouter(store);
  if (mode == BackendMode.firebase) unawaited(_routePushTaps(router, store));

  runApp(
    MultiProvider(
      providers: <SingleChildWidget>[
        ChangeNotifierProvider<AppStore>.value(value: store),
      ],
      child: NikahApp(router: router, status: status),
    ),
  );
}

/// Sends crashes and uncaught errors to Firebase Crashlytics, from release
/// builds only. Reports carry the device and app version, never profile data.
void _reportCrashes() {
  final FirebaseCrashlytics crashlytics = FirebaseCrashlytics.instance;
  unawaited(crashlytics.setCrashlyticsCollectionEnabled(kReleaseMode).catchError((Object _) {}));
  if (!kReleaseMode) return;
  FlutterError.onError = crashlytics.recordFlutterFatalError;
  PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
    unawaited(crashlytics.recordError(error, stack, fatal: true));
    return true;
  };
}

/// The local emulators accept any values for an isolated `demo-` project. The
/// SDK checks only the shape of the key, so this is a placeholder, not a secret.
const FirebaseOptions _emulatorOptions = FirebaseOptions(
  apiKey: 'AIzaLOCALEMULATORONLYNOTAREALKEY0000000',
  appId: '1:1:android:1',
  messagingSenderId: '1',
  projectId: 'demo-nikah',
  storageBucket: 'demo-nikah.appspot.com',
);

/// Keeps the university list as the team set it. A failure keeps the app's own.
void _followUniversities(FirebaseBackend backend) {
  backend.watchUniversityChanges().listen(OptionLists.useUniversityChanges, onError: (Object _) {});
}

/// Opens the screen named by a tapped notification.
Future<void> _routePushTaps(GoRouter router, AppStore store) async {
  void open(RemoteMessage message) {
    final String? link = safeDeepLink(message.data['deepLink']);
    // Never a second copy of a page that is already open.
    if (link != null) AppNav.openWhenReady(router, store, link);
  }

  final RemoteMessage? initial = await FirebaseMessaging.instance.getInitialMessage();
  if (initial != null) open(initial);
  FirebaseMessaging.onMessageOpenedApp.listen(open);
}

class NikahApp extends StatefulWidget {
  const NikahApp({super.key, required this.router, this.intro = true, this.status});

  final GoRouter router;

  /// Update and maintenance switches. None in the demo and in tests.
  final Stream<AppStatus>? status;

  /// Plays the welcome animation when the app starts. Tests turn it off.
  final bool intro;

  @override
  State<NikahApp> createState() => _NikahAppState();
}

class _NikahAppState extends State<NikahApp> {
  final GlobalKey<ScaffoldMessengerState> _messenger =
      GlobalKey<ScaffoldMessengerState>();
  late final AppStore _store = context.read<AppStore>();
  late bool _intro = widget.intro;

  @override
  void initState() {
    super.initState();
    _store.errors.addListener(_showError);
  }

  @override
  void dispose() {
    _store.errors.removeListener(_showError);
    super.dispose();
  }

  void _showError() {
    final String? message = _store.errors.value;
    if (message == null) return;
    _messenger.currentState?.showSnackBar(SnackBar(content: Text(message)));
    _store.errors.value = null;
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: AppBrand.name,
      debugShowCheckedModeBanner: false,
      scaffoldMessengerKey: _messenger,
      theme: AppTheme.lightTheme,
      routerConfig: widget.router,
      builder: (BuildContext context, Widget? child) {
        // Rebuilds every screen when the language changes.
        final Widget page = AppLockGate(
          prefs: _store.prefs,
          child: KeyedSubtree(
            key: ValueKey<AppLanguage>(context.select<AppStore, AppLanguage>((AppStore s) => s.language)),
            child: child ?? const SizedBox.shrink(),
          ),
        );
        // Always a Stack, so removing the intro keeps the app underneath as it is.
        final Widget app = Stack(
          fit: StackFit.expand,
          children: <Widget>[
            StatusGate(status: widget.status, child: page),
            if (_intro) Positioned.fill(child: AppIntro(onDone: () => setState(() => _intro = false))),
          ],
        );
        return AppConfig.isDemo
            ? Banner(message: 'DEMO', location: BannerLocation.topEnd, child: app)
            : app;
      },
    );
  }
}

/// A production build without its Firebase config files.
class _SetupRequiredApp extends StatelessWidget {
  const _SetupRequiredApp();

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      home: Scaffold(
        body: Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'This build is missing its Firebase configuration.',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      ),
    );
  }
}
