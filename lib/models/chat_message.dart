import 'dart:convert';

enum MessageSender { user, match, system, chaperone }

/// Delivery of a message this member wrote. Server messages are always [sent].
enum MessageState { sent, sending, failed }

class ChatMessage {
  final String id;
  final String text;
  final String time;
  final DateTime createdAt;
  final MessageSender sender;
  final String? senderName;
  final MessageState state;

  /// For a guardian's message or a line about family access: their relationship.
  final String? relationship;

  /// The guardian is family of this member, not of the other person.
  final bool ownFamily;

  /// `wali_on` or `wali_off`: a line saying a family member's access started or ended.
  final String? note;

  const ChatMessage({
    required this.id,
    required this.text,
    required this.time,
    required this.createdAt,
    required this.sender,
    this.senderName,
    this.state = MessageState.sent,
    this.relationship,
    this.ownFamily = false,
    this.note,
  });

  ChatMessage withState(MessageState next) => ChatMessage(
        id: id,
        text: text,
        time: time,
        createdAt: createdAt,
        sender: sender,
        senderName: senderName,
        state: next,
        relationship: relationship,
        ownFamily: ownFamily,
        note: note,
      );

  Map<String, dynamic> toJson() => {
    'id': id,
    'text': text,
    'time': time,
    'createdAt': createdAt.millisecondsSinceEpoch,
    'sender': sender.name,
    'senderName': senderName,
    if (relationship != null) 'relationship': relationship,
    if (ownFamily) 'ownFamily': true,
    if (note != null) 'note': note,
  };

  factory ChatMessage.fromJson(Map<String, dynamic> json) => ChatMessage(
    id: json['id'] as String,
    text: json['text'] as String,
    time: json['time'] as String? ?? 'Just now',
    createdAt:
        DateTime.fromMillisecondsSinceEpoch(json['createdAt'] as int? ?? 0),
    sender: MessageSender.values.asNameMap()[json['sender']] ??
        MessageSender.system,
    senderName: json['senderName'] as String?,
    relationship: json['relationship'] as String?,
    ownFamily: json['ownFamily'] == true,
    note: json['note'] as String?,
  );

  static String encodeList(List<ChatMessage> list) =>
      jsonEncode(list.map((m) => m.toJson()).toList());

  static List<ChatMessage> decodeList(String raw) {
    final dynamic decoded = jsonDecode(raw);
    if (decoded is! List) return const [];
    return decoded
        .cast<Map<String, dynamic>>()
        .map(ChatMessage.fromJson)
        .toList();
  }
}
