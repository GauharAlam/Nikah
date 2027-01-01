/// The member's chat with the MyQalb team. See `functions/src/support.ts`.
library;

const int supportTextMax = 2000;

class SupportMessage {
  const SupportMessage({required this.id, required this.fromTeam, required this.text, required this.at});

  final String id;

  /// Written by the team. Which person answered is never shown.
  final bool fromTeam;
  final String text;
  final DateTime at;
}
