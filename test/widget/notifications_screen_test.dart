// The Notifications page: the logo, what is new, and how each kind looks.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nikah_app/l10n/app_strings.dart';
import 'package:nikah_app/models/notification_item.dart';
import 'package:nikah_app/providers/app_store.dart';
import 'package:nikah_app/providers/demo_app_store.dart';
import 'package:nikah_app/screens/notifications_screen.dart';
import 'package:nikah_app/widgets/app_brand.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Inbox extends DemoAppStore {
  _Inbox(super.prefs, this.notifications);

  @override
  List<NotificationItem> notifications;

  @override
  void markAllNotificationsRead() {
    notifications = <NotificationItem>[for (final NotificationItem n in notifications) n.markRead()];
    notifyListeners();
  }
}

NotificationItem item(String id, NotificationType type, {bool read = false, String? link, Duration ago = const Duration(hours: 2)}) =>
    NotificationItem(
      id: id, type: type, title: 'Title $id', body: 'Body $id', isRead: read, deepLink: link,
      createdAt: DateTime.now().subtract(ago),
    );

void main() {
  Future<void> open(WidgetTester tester, List<NotificationItem> items, {AppLanguage language = AppLanguage.english}) async {
    tester.view.physicalSize = const Size(1170, 5000);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final _Inbox store = _Inbox(await SharedPreferences.getInstance(), items);
    addTearDown(store.dispose);
    // The store sets its own saved language when it is made.
    AppStrings.current = language;
    addTearDown(() => AppStrings.current = AppLanguage.english);
    await tester.pumpWidget(ChangeNotifierProvider<AppStore>.value(
      value: store,
      child: const MaterialApp(home: NotificationsScreen()),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('new ones come first, with a dot, and the header counts them', (WidgetTester tester) async {
    await open(tester, <NotificationItem>[
      item('a', NotificationType.intro, link: '/home/proposals'),
      item('b', NotificationType.visit, read: true),
      item('c', NotificationType.system),
    ]);
    expect(find.text('2 new notifications'), findsOneWidget);
    expect(find.byKey(const Key('notification_new')), findsNWidgets(2), reason: 'kept while the page is open');
    double y(String text) => tester.getTopLeft(find.text(text)).dy;
    expect(y('New'), lessThan(y('Title a')));
    expect(y('Title c'), lessThan(y('Earlier')));
    expect(y('Earlier'), lessThan(y('Title b')));
    expect(find.text('Proposal · 2h ago'), findsOneWidget);
    expect(find.byIcon(Icons.chevron_right_rounded), findsOneWidget, reason: 'only the one that opens a page');
    // The logo: in the header, and on the one from the team.
    expect(find.byType(NikahWordmark), findsNWidgets(2));
  });

  testWidgets('all seen, and an empty page', (WidgetTester tester) async {
    await open(tester, <NotificationItem>[item('a', NotificationType.match, read: true)]);
    expect(find.text('You are all caught up'), findsOneWidget);
    expect(find.text('New'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await open(tester, <NotificationItem>[]);
    expect(find.text('No notifications yet'), findsOneWidget);
    expect(find.byType(NikahLogoMark), findsOneWidget);
  });

  testWidgets('every kind fits a narrow phone with large text, in Hindi', (WidgetTester tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await open(tester, <NotificationItem>[for (final NotificationType t in NotificationType.values) item(t.name, t, link: '/x')],
        language: AppLanguage.hindi);
    tester.view.physicalSize = const Size(960, 15000);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.textContaining('2 घंटे पहले'), findsNWidgets(NotificationType.values.length));
  });

  test('each kind the server sends has its own look; an unknown one is from MyQalb', () {
    expect(<String, NotificationType>{
      for (final String t in <String>[
        'match', 'suggestion', 'proposal', 'family', 'message', 'meeting', 'visit', 'contact', 'subscription', //
        'review', 'verification', 'qa', 'nudge', 'announcement', 'something-new',
      ])
        t: NotificationType.fromServer(t),
    }, <String, NotificationType>{
      'match': NotificationType.match, 'suggestion': NotificationType.match, 'proposal': NotificationType.intro,
      'family': NotificationType.wali, 'message': NotificationType.chat, 'meeting': NotificationType.milestone,
      'visit': NotificationType.visit, 'contact': NotificationType.contact, 'subscription': NotificationType.payment,
      'review': NotificationType.review, 'verification': NotificationType.review, 'qa': NotificationType.scholar,
      'nudge': NotificationType.system, 'announcement': NotificationType.system, 'something-new': NotificationType.system,
    });
  });
}
