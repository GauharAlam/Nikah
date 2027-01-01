import 'dart:convert';

/// What a notification is about. It decides the icon and the label in the list.
enum NotificationType {
  match,

  /// A proposal.
  intro,

  /// Family and guardian.
  wali,
  chat,
  milestone,
  visit,
  contact,
  payment,
  review,

  /// An answer from a scholar.
  scholar,

  /// For someone who answers questions: a new one, or news about their answer.
  expert,

  /// For an agent: somebody said yes, or points came.
  agent,

  /// For the MyQalb team itself: a report, profile, chat or question that waits.
  team,

  /// From the MyQalb team: announcements, reminders, and anything newer than this app.
  system;

  /// The type the server wrote. See `NOTIFICATION_CATEGORIES` in `functions/src/rules.ts`.
  static NotificationType fromServer(Object? type) => switch (type) {
        'match' || 'suggestion' => match,
        'proposal' => intro,
        'family' => wali,
        'message' => chat,
        'meeting' => milestone,
        'visit' => visit,
        'contact' => contact,
        'subscription' => payment,
        'review' || 'verification' => review,
        'qa' => scholar,
        'expert' => expert,
        'agent' => agent,
        'team_report' || 'team_profile' || 'team_chat' || 'team_question' => team,
        'support' => chat,
        _ => system,
      };
}

/// In-app notification card for the /notifications screen.
class NotificationItem {
  final String id;
  final NotificationType type;
  final String title;
  final String body;
  final DateTime createdAt;
  final bool isRead;
  final String? deepLink;

  /// When the member first saw it. Older notifications read before this was
  /// kept have none, and count from [createdAt].
  final DateTime? readAt;

  /// How long a seen notification stays in the list. The server deletes it
  /// soon after too, through a TTL policy on `expireAt`.
  static const Duration keepAfterSeen = Duration(hours: 24);

  const NotificationItem({
    required this.id,
    required this.type,
    required this.title,
    required this.body,
    required this.createdAt,
    this.isRead = false,
    this.deepLink,
    this.readAt,
  });

  /// Whether a tap leads to a page in the app.
  bool get opensPage => deepLink?.startsWith('/') ?? false;

  /// Seen long enough ago that it leaves the list.
  bool goneBy(DateTime now) => isRead && now.difference(readAt ?? createdAt) >= keepAfterSeen;

  NotificationItem markRead([DateTime? at]) =>
      NotificationItem(
        id: id,
        type: type,
        title: title,
        body: body,
        createdAt: createdAt,
        isRead: true,
        deepLink: deepLink,
        readAt: readAt ?? at ?? DateTime.now(),
      );

  Map<String, dynamic> toJson() => {
    'id': id,
    'type': type.name,
    'title': title,
    'body': body,
    'createdAt': createdAt.millisecondsSinceEpoch,
    'isRead': isRead,
    'deepLink': deepLink,
    'readAt': readAt?.millisecondsSinceEpoch,
  };

  static NotificationItem fromJson(Map<String, dynamic> json) =>
      NotificationItem(
        id: json['id'] as String,
        type:
            NotificationType.values.asNameMap()[json['type']] ??
            NotificationType.system,
        title: json['title'] as String? ?? '',
        body: json['body'] as String? ?? '',
        createdAt: DateTime.fromMillisecondsSinceEpoch(
          json['createdAt'] as int? ?? 0,
        ),
        isRead: json['isRead'] as bool? ?? false,
        deepLink: json['deepLink'] as String?,
        readAt: json['readAt'] is int ? DateTime.fromMillisecondsSinceEpoch(json['readAt'] as int) : null,
      );

  static String encodeList(List<NotificationItem> list) =>
      jsonEncode(list.map((n) => n.toJson()).toList());

  static List<NotificationItem> decodeList(String raw) {
    final dynamic decoded = jsonDecode(raw);
    if (decoded is! List) return const [];
    return decoded
        .cast<Map<String, dynamic>>()
        .map(NotificationItem.fromJson)
        .toList();
  }
}
