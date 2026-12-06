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
import '../widgets/app_images.dart';
import '../widgets/app_snacks.dart';
import '../widgets/chat_limit_sheet.dart';
import '../widgets/arch.dart';
import '../widgets/create_profile_gate.dart';
import '../widgets/empty_state.dart';
import '../widgets/tab_bar_inset.dart';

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

  @override
  Widget build(BuildContext context) {
    final AppStore store = context.watchStore(const <StoreArea>{
      StoreArea.connections, StoreArea.discovery, StoreArea.session,
    });
    final List<Proposal> sent = store.sentProposals;
    final List<Proposal> received = store.pendingIncomingProposals;
    final List<MatchProfile> contactAsks = store.incomingContactRequests;
    final int waiting = received.length + contactAsks.length;
    final _ProposalTab tab = _picked ?? (waiting > 0 ? _ProposalTab.received : _ProposalTab.sent);

    return Scaffold(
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
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                _InfoChip(
                  icon: Icons.favorite_rounded,
                  color: AppTheme.rose,
                  label: store.isPremium
                      ? tr('Unlimited proposals')
                      : trArgs('{left} of {quota} proposals left today',
                          <String, Object>{'left': store.proposalsLeft, 'quota': store.dailyProposalLimit}),
                ),
                _InfoChip(
                  icon: Icons.phone_in_talk_outlined,
                  color: AppTheme.goldDeep,
                  label: trArgs('{count} contact credits', <String, Object>{'count': store.contactCredits}),
                ),
              ],
            ),
            const SizedBox(height: 18),
            Row(
              children: <Widget>[
                _TabPill(
                  label: trArgs('Received ({count})', <String, Object>{'count': waiting}),
                  selected: tab == _ProposalTab.received,
                  onTap: () => setState(() => _picked = _ProposalTab.received),
                ),
                const SizedBox(width: 8),
                _TabPill(
                  label: trArgs('Sent ({count})', <String, Object>{'count': sent.length}),
                  selected: tab == _ProposalTab.sent,
                  onTap: () => setState(() => _picked = _ProposalTab.sent),
                ),
              ],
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
                _ReceivedProposalCard(profile: store.profileById(p.profileId), proposal: p),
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
    );
  }
}

class _InfoChip extends StatelessWidget {
  const _InfoChip({required this.icon, required this.color, required this.label});

  final IconData icon;
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.slate200),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 6),
          Flexible(child: Text(label, style: AppTheme.ts(12, FontWeight.w700, color: AppTheme.slate700))),
        ],
      ),
    );
  }
}

class _TabPill extends StatelessWidget {
  const _TabPill({required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppTheme.night : Colors.transparent,
      shape: StadiumBorder(side: BorderSide(color: selected ? AppTheme.night : AppTheme.slate300)),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
          child: Text(
            label,
            style: AppTheme.ts(13, FontWeight.w700, color: selected ? AppTheme.gold : AppTheme.slate600),
          ),
        ),
      ),
    );
  }
}

/// A small arch-framed photo used across interest cards.
class _ProposalAvatar extends StatelessWidget {
  const _ProposalAvatar({required this.profile});

  final MatchProfile profile;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 50,
      height: 62,
      child: ArchFrame(
        bottomRadius: 10,
        child: profile.photosHidden || profile.imageUrl.trim().isEmpty
            ? Container(
                color: AppTheme.midnight,
                alignment: const Alignment(0, 0.3),
                child: Text(
                  profile.name.isEmpty ? '?' : profile.name.characters.first.toUpperCase(),
                  style: AppTheme.serif(24, color: AppTheme.gold),
                ),
              )
            : AppNetworkImage(url: profile.imageUrl),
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
    return AppCard(
      key: Key('contact_request_${profile.id}'),
      padding: const EdgeInsets.all(12),
      child: Column(
        children: <Widget>[
          Row(
            children: <Widget>[
              _ProposalAvatar(profile: profile),
              const SizedBox(width: 12),
              Expanded(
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
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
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
                  onPressed: () => store.respondContact(profile.id, accept: true),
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
          _ProposalAvatar(profile: profile),
          const SizedBox(width: 12),
          Expanded(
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
                Text(
                  profile.profession,
                  style: AppTheme.ts(12, FontWeight.w500, color: AppTheme.slate500),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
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
          if (proposal.isPending)
            TextButton(
              key: Key('withdraw_proposal_${profile.id}'),
              onPressed: () => _withdraw(context),
              child: Text(tr('Withdraw')),
            ),
          IconButton(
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
  });

  final MatchProfile profile;
  final Proposal proposal;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(12),
      child: Column(
        children: <Widget>[
          Row(
            children: <Widget>[
              _ProposalAvatar(profile: profile),
              const SizedBox(width: 12),
              Expanded(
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
                    Text(
                      '${profile.profession} · ${profile.location}',
                      style: AppTheme.ts(12, FontWeight.w500, color: AppTheme.slate500),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      tr(proposal.detail),
                      style: AppTheme.ts(11.5, FontWeight.w700, color: AppTheme.rose),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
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
