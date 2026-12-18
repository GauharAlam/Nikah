/// A member's contact-credit wallet, as `walletHistory` returns it.
class WalletSummary {
  const WalletSummary({
    this.premium = false,
    this.allowance = 30,
    this.freeAllowance = 30,
    this.premiumAllowance = 60,
    this.monthlyUsed = 0,
    this.wallet = 0,
    this.entries = const <WalletEntry>[],
  });

  /// Whether the allowance below is the Premium one.
  final bool premium;

  /// This month's credits, and how many of them are used.
  final int allowance;
  final int monthlyUsed;

  /// What a free and a Premium member get each month.
  final int freeAllowance;
  final int premiumAllowance;

  /// Bought and earned credits still unspent. They never expire.
  final int wallet;
  final List<WalletEntry> entries;

  int get monthlyLeft => (allowance - monthlyUsed).clamp(0, allowance);
  int get total => monthlyLeft + wallet;

  factory WalletSummary.fromMap(Map<String, dynamic> m) => WalletSummary(
        premium: m['premium'] == true,
        allowance: (m['allowance'] as num?)?.toInt() ?? 30,
        freeAllowance: (m['freeAllowance'] as num?)?.toInt() ?? 30,
        premiumAllowance: (m['premiumAllowance'] as num?)?.toInt() ?? 60,
        monthlyUsed: (m['monthlyUsed'] as num?)?.toInt() ?? 0,
        wallet: (m['wallet'] as num?)?.toInt() ?? 0,
        entries: <WalletEntry>[
          for (final Object? e in (m['entries'] as List?) ?? const <Object?>[])
            if (e is Map) WalletEntry.fromMap(e.cast<String, dynamic>()),
        ],
      );
}

/// What moved a credit.
enum WalletEntryKind {
  bought,
  storeRefund,
  teamGift,
  inviteReward,
  inviteWelcome,
  contactRequest,
  contactRefund;

  static WalletEntryKind? fromWire(Object? v) => switch (v) {
        'bought' => bought,
        'store_refund' => storeRefund,
        'team_gift' => teamGift,
        'invite_reward' => inviteReward,
        'invite_welcome' => inviteWelcome,
        'contact_request' => contactRequest,
        'contact_refund' => contactRefund,
        _ => null,
      };
}

/// One line of the history: when, how many, and which balance moved.
class WalletEntry {
  const WalletEntry({
    required this.at,
    required this.delta,
    required this.kind,
    required this.fromMonthly,
    this.otherId,
  });

  final DateTime at;
  final int delta;
  final WalletEntryKind kind;

  /// True when this month's allowance moved, false for the bought balance.
  final bool fromMonthly;

  /// For a number request: who it was sent to.
  final String? otherId;

  factory WalletEntry.fromMap(Map<String, dynamic> m) => WalletEntry(
        at: DateTime.fromMillisecondsSinceEpoch((m['at'] as num?)?.toInt() ?? 0),
        delta: (m['delta'] as num?)?.toInt() ?? 0,
        kind: WalletEntryKind.fromWire(m['kind']) ?? WalletEntryKind.teamGift,
        fromMonthly: m['bucket'] == 'monthly',
        otherId: m['otherId'] as String?,
      );
}
