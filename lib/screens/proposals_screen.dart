// Proposals tab: proposals waiting for your answer, proposals you sent, and
// requests to share contact details.
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../app_router.dart';
import '../l10n/app_strings.dart';
import '../models/match_profile.dart';
import '../models/proposal.dart';
import '../providers/app_store.dart';
import '../theme/app_theme.dart';
import '../widgets/app_card.dart';
import '../widgets/app_snacks.dart';
import '../widgets/chat_limit_sheet.dart';
import '../widgets/frames.dart';
import '../widgets/create_profile_gate.dart';
import '../widgets/empty_state.dart';
import '../widgets/first_tips.dart';
import '../widgets/tab_bar_inset.dart';
import '../widgets/icon_facts.dart';

enum _ProposalTab { received, sent }

/// Proposals tab of the home shell.
class ProposalsScreen extends StatefulWidget {
  const ProposalsScreen({super.key});

  @override
  State<ProposalsScreen> createState() => _ProposalsScreenState();
}

class _ProposalsScreenState extends State<ProposalsScreen> {
  /// Null until the member picks: then received when anything waits for them.
  _ProposalTab? _picked;

  /// The first person who proposed, for the first tip.
  final GlobalKey _tipPerson = GlobalKey();

  @override
  Widget build(BuildContext context) {
    final AppStore store = context.watchStore(const <StoreArea>{
      StoreArea.connections, StoreArea.discovery, StoreArea.session, StoreArea.chat,
    });
    final List<Proposal> sent = store.sentProposals;
    final List<Proposal> received = store.pendingIncomingProposals;
    final List<MatchProfile> contactAsks = store.incomingContactRequests;
    final int waiting = received.length + contactAsks.length;
    final _ProposalTab tab = _picked ?? (waiting > 0 ? _ProposalTab.received : _ProposalTab.sent);

    return TipHost(
      page: AppTips.proposals,
      ready: tab == _ProposalTab.received && received.isNotEmpty,
      scroll: true,
      tips: <Tip>[
        Tip(
          target: _tipPerson,
          title: tr('Read before you answer'),
          text: tr('Tap here to open the full profile. Then accept, or choose Not now.'),
        ),
      ],
      child: Scaffold(
      backgroundColor: AppTheme.paper,
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: EdgeInsets.fromLTRB(20, 10, 20, 24 + tabBarInset(context)),
          children: <Widget>[
            Text(tr('Proposals'), style: AppTheme.serif(32, color: AppTheme.night, height: 1.15)),
            const SizedBox(height: 4),
            Text(
              tr('Proposals take a yes from both sides. Nothing is shared until then.'),
              style: AppTheme.ts(13, FontWeight.w500, color: AppTheme.slate500, height: 1.4),
            ),
            if (store.isExplorer) ...<Widget>[
              const SizedBox(height: 16),
              CreateProfileBanner(
                title: tr('Send and receive proposals'),
                body: tr('Make your profile and members can send you proposals, and you can send them yours.'),
              ),
            ],
            const SizedBox(height: 16),
            _TodayCard(
              left: store.proposalsLeft,
              quota: store.dailyProposalLimit,
              unlimited: store.isPremium,
              credits: store.contactCredits,
              onCredits: store.isExplorer ? null : () => context.go(AppRoutes.wallet),
            ),
            const SizedBox(height: 14),
            _ListSwitch(
              tab: tab,
              received: waiting,
              sent: sent.length,
              onChanged: (_ProposalTab t) => setState(() => _picked = t),
            ),
            const SizedBox(height: 14),
            if (tab == _ProposalTab.sent)
              if (sent.isEmpty)
                EmptyState(
                  icon: Icons.favorite_outline_rounded,
                  title: tr('No proposals yet'),
                  body: tr('Send a proposal from Today. You will see here when they answer.'),
                )
              else
                for (final Proposal p in sent) ...<Widget>[
                  _SentProposalCard(profile: store.profileById(p.profileId), proposal: p),
                  const SizedBox(height: 10),
                ],
            if (tab == _ProposalTab.received) ...<Widget>[
              if (received.isEmpty && contactAsks.isEmpty)
                EmptyState(
                  icon: Icons.mark_email_read_outlined,
                  title: tr('No proposals received'),
                  body: tr('When someone sends you a proposal it will appear here '
                      'for you to accept or decline.'),
                ),
              for (final Proposal p in received) ...<Widget>[
                _ReceivedProposalCard(
                  profile: store.profileById(p.profileId),
                  proposal: p,
                  tip: identical(p, received.first) ? _tipPerson : null,
                ),
                const SizedBox(height: 10),
              ],
              for (final MatchProfile p in contactAsks) ...<Widget>[
                _ContactAskCard(profile: p),
                const SizedBox(height: 10),
              ],
            ],
          ],
        ),
      ),
      ),
    );
  }
}

/// What the member has to spend: proposals today, as a ring that empties, and
/// contact credits, which open the wallet.
class _TodayCard extends StatelessWidget {
  const _TodayCard({
    required this.left,
    required this.quota,
    required this.unlimited,
    required this.credits,
    required this.onCredits,
  });

  final int left;
  final int quota;
  final bool unlimited;
  final int credits;

  /// Null for someone without a profile, who has no wallet yet.
  final VoidCallback? onCredits;

  static const double _mark = 50;

  Widget _half({required Widget mark, required String title, required String text}) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
      child: Row(
        children: <Widget>[
          SizedBox.square(dimension: _mark, child: mark),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(title, style: AppTheme.ts(14, FontWeight.w800, color: Colors.white, height: 1.25)),
                const SizedBox(height: 2),
                Text(text, style: AppTheme.ts(12, FontWeight.w500, color: AppTheme.moonlight, height: 1.3)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // A bought boost can lift what is left above the daily number.
    final double part = unlimited || quota <= 0 ? 1 : (left / quota).clamp(0, 1).toDouble();
    // One under the other on a small phone, or with large letters.
    final bool narrow = MediaQuery.sizeOf(context).width / MediaQuery.textScalerOf(context).scale(1) < 340;
    final Color line = Colors.white.withValues(alpha: 0.16);
    final Widget proposals = MergeSemantics(
      child: _half(
        mark: TweenAnimationBuilder<double>(
          tween: Tween<double>(begin: 0, end: part),
          duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 700),
          curve: Curves.easeOutCubic,
          builder: (_, double v, Widget? number) => Stack(
            fit: StackFit.expand,
            children: <Widget>[
              CircularProgressIndicator(
                value: v,
                strokeWidth: 4,
                strokeCap: StrokeCap.round,
                color: AppTheme.gold,
                backgroundColor: Colors.white.withValues(alpha: 0.14),
              ),
              Center(child: number),
            ],
          ),
          child: unlimited
              ? const Icon(Icons.all_inclusive_rounded, size: 22, color: AppTheme.gold)
              : Text('$left', style: AppTheme.serif(23, color: Colors.white, height: 1)),
        ),
        title: tr('Proposals'),
        text: unlimited ? tr('Unlimited') : trArgs('{left} of {quota} left today', <String, Object>{'left': left, 'quota': quota}),
      ),
    );
    final Widget wallet = MergeSemantics(
      child: InkWell(
        key: const Key('proposals_credits'),
        onTap: onCredits,
        child: _half(
          mark: DecoratedBox(
            decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withValues(alpha: 0.12)),
            child: Center(
              child: Text('$credits', style: AppTheme.serif(credits > 99 ? 19 : 23, color: Colors.white, height: 1)),
            ),
          ),
          title: tr('Credits'),
          text: tr('to ask for a number'),
        ),
      ),
    );
    return Container(
      key: const Key('proposals_today'),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(gradient: AppTheme.brandWash, borderRadius: BorderRadius.circular(24)),
      child: Material(
        color: Colors.transparent,
        child: narrow
            ? Column(
                children: <Widget>[
                  proposals,
                  Container(height: 1, margin: const EdgeInsets.symmetric(horizontal: 18), color: line),
                  wallet,
                ],
              )
            : IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Expanded(child: proposals),
                    Container(width: 1, margin: const EdgeInsets.symmetric(vertical: 18), color: line),
                    Expanded(child: wallet),
                  ],
                ),
              ),
      ),
    );
  }
}

/// Received or Sent, across the whole width.
class _ListSwitch extends StatelessWidget {
  const _ListSwitch({required this.tab, required this.received, required this.sent, required this.onChanged});

  final _ProposalTab tab;
  final int received;
  final int sent;
  final ValueChanged<_ProposalTab> onChanged;

  @override
  Widget build(BuildContext context) {
    Widget side(_ProposalTab value, IconData icon, String label) {
      final bool on = tab == value;
      final Color ink = on ? Colors.white : AppTheme.slate600;
      return Expanded(
        child: Semantics(
          button: true,
          selected: on,
          child: GestureDetector(
            key: Key('proposals_${value.name}'),
            behavior: HitTestBehavior.opaque,
            onTap: () => onChanged(value),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              constraints: const BoxConstraints(minHeight: 44),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
              decoration: BoxDecoration(
                color: on ? AppTheme.brand : Colors.transparent,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  Icon(icon, size: 17, color: ink),
                  const SizedBox(width: 7),
                  Flexible(
                    child: Text(label, textAlign: TextAlign.center, style: AppTheme.ts(14, FontWeight.w800, color: ink)),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.slate200),
      ),
      child: Row(
        children: <Widget>[
          side(_ProposalTab.received, Icons.move_to_inbox_rounded, trArgs('Received ({count})', <String, Object>{'count': received})),
          side(_ProposalTab.sent, Icons.send_rounded, trArgs('Sent ({count})', <String, Object>{'count': sent})),
        ],
      ),
    );
  }
}

/// The person on a card. A tap opens their full profile, so nobody has to answer
/// before reading it.
class _Person extends StatelessWidget {
  const _Person({super.key, required this.profile, required this.child});

  final MatchProfile profile;

  /// What stands beside the picture.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: Key('open_profile_${profile.id}'),
        borderRadius: BorderRadius.circular(14),
        onTap: () => context.push(AppRoutes.matchDetail(profile.id)),
        child: Row(
          children: <Widget>[
            PersonCircle(name: profile.name, url: profile.photosHidden ? '' : profile.imageUrl, size: 56),
            const SizedBox(width: 12),
            Expanded(child: child),
          ],
        ),
      ),
    );
  }
}

/// Says that the card opens. The whole row above the buttons does.
class _ViewProfile extends StatelessWidget {
  const _ViewProfile();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Flexible(
            child: Text(tr('View full profile'), style: AppTheme.ts(12.5, FontWeight.w800, color: AppTheme.slate900)),
          ),
          const Icon(Icons.chevron_right_rounded, size: 18, color: AppTheme.slate900),
        ],
      ),
    );
  }
}

/// Someone asked to share contact details. Accepting spends nothing of yours.
class _ContactAskCard extends StatelessWidget {
  const _ContactAskCard({required this.profile});

  final MatchProfile profile;

  @override
  Widget build(BuildContext context) {
    final AppStore store = context.read<AppStore>();
    final bool waits = store.waliWait(profile.id) != null;
    return AppCard(
      key: Key('contact_request_${profile.id}'),
      padding: const EdgeInsets.all(12),
      child: Column(
        children: <Widget>[
          _Person(
            profile: profile,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(profile.name, style: AppTheme.serif(19, color: AppTheme.night)),
                const SizedBox(height: 4),
                Row(
                  children: <Widget>[
                    const Icon(Icons.phone_in_talk_outlined, size: 14, color: AppTheme.goldDeep),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        tr('Requested your contact details'),
                        style: AppTheme.ts(12, FontWeight.w700, color: AppTheme.goldDeep),
                      ),
                    ),
                  ],
                ),
                const _ViewProfile(),
              ],
            ),
          ),
          const SizedBox(height: 10),
          if (waits)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(tr('Numbers can be shared once her wali has joined.'), style: AppTheme.bodySmall),
            ),
          Row(
            children: <Widget>[
              Expanded(
                child: OutlinedButton(
                  onPressed: () => store.respondContact(profile.id, accept: false),
                  child: Text(tr('Decline')),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton(
                  key: Key('contact_share_${profile.id}'),
                  onPressed: waits ? null : () => store.respondContact(profile.id, accept: true),
                  child: Text(tr('Share my contact')),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SentProposalCard extends StatelessWidget {
  const _SentProposalCard({required this.profile, required this.proposal});

  final MatchProfile profile;
  final Proposal proposal;

  /// Colour and icon follow the proposal's own status, not contact sharing.
  Future<void> _withdraw(BuildContext context) async {
    final AppStore store = context.read<AppStore>();
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: Text(tr('Withdraw this proposal?')),
        content: Text(tr('They will no longer be able to answer it.')),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(tr('Cancel')),
          ),
          TextButton(
            key: const Key('confirm_withdraw'),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(tr('Withdraw')),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      final bool done = await store.withdrawProposal(profile.id);
      if (context.mounted && done) showSuccessSnack(context, 'Proposal withdrawn.');
    } on Object {
      if (context.mounted) showAppSnack(context, 'Could not withdraw. Please try again.');
    }
  }

  (IconData, Color) get _statusStyle => switch (proposal.status) {
        ProposalStatus.accepted => (
            Icons.check_circle_rounded,
            AppTheme.success,
          ),
        ProposalStatus.declined || ProposalStatus.expired => (
            Icons.do_not_disturb_on_outlined,
            AppTheme.slate500,
          ),
        _ => (Icons.hourglass_bottom_rounded, AppTheme.goldDeep),
      };

  @override
  Widget build(BuildContext context) {
    final (IconData icon, Color color) = _statusStyle;
    return AppCard(
      padding: const EdgeInsets.all(12),
      child: Row(
        children: <Widget>[
          Expanded(
            child: _Person(
              profile: profile,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    '${profile.name}, ${profile.age}',
                    style: AppTheme.serif(18, color: AppTheme.night),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  IconFacts(<(IconData, String)>[(Icons.work_outline_rounded, profile.profession), (Icons.place_outlined, profile.location)]),
                  const SizedBox(height: 6),
                  Row(
                    children: <Widget>[
                      Icon(icon, size: 13, color: color),
                      const SizedBox(width: 5),
                      Flexible(
                        child: Text(
                          tr(proposal.detail),
                          style: AppTheme.ts(11.5, FontWeight.w700, color: color),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          if (proposal.isPending)
            TextButton(
              key: Key('withdraw_proposal_${profile.id}'),
              onPressed: () => _withdraw(context),
              child: Text(tr('Withdraw')),
            ),
          IconButton(
            tooltip: tr('View full profile'),
            onPressed: () => context.push(AppRoutes.matchDetail(profile.id)),
            icon: const Icon(
              Icons.arrow_forward_ios_rounded,
              size: 15,
              color: AppTheme.slate400,
            ),
          ),
        ],
      ),
    );
  }
}

class _ReceivedProposalCard extends StatelessWidget {
  const _ReceivedProposalCard({
    required this.profile,
    required this.proposal,
    this.tip,
  });

  final MatchProfile profile;
  final Proposal proposal;

  /// Marks the person as what the first tip points at.
  final GlobalKey? tip;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(12),
      child: Column(
        children: <Widget>[
          _Person(
            key: tip,
            profile: profile,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  '${profile.name}, ${profile.age}',
                  style: AppTheme.serif(19, color: AppTheme.night),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                IconFacts(<(IconData, String)>[(Icons.work_outline_rounded, profile.profession), (Icons.place_outlined, profile.location)]),
                const SizedBox(height: 6),
                Text(
                  tr(proposal.detail),
                  style: AppTheme.ts(11.5, FontWeight.w700, color: AppTheme.rose),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const _ViewProfile(),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              Expanded(
                child: OutlinedButton(
                  key: Key('decline_proposal_${profile.id}'),
                  onPressed: () {
                    if (context.read<AppStore>().declineProposal(profile.id)) {
                      showAppSnack(context, tr('Declined. They are not told why.'),
                          icon: Icons.do_not_disturb_on_outlined);
                    }
                  },
                  child: Text(tr('Not now')),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.icon(
                  key: Key('accept_proposal_${profile.id}'),
                  style: FilledButton.styleFrom(backgroundColor: AppTheme.rose, shape: const StadiumBorder()),
                  icon: const Icon(Icons.favorite_rounded, size: 17),
                  label: Text(tr('Accept')),
                  onPressed: () {
                    final AppStore store = context.read<AppStore>();
                    if (store.acceptProposal(profile.id)) {
                      showSuccessSnack(
                        context,
                        trArgs('It is mutual. Your journey with {name} begins.', <String, Object>{'name': profile.firstName}),
                      );
                    } else if (store.chatLimitReached) {
                      showChatLimitSheet(context);
                    }
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
