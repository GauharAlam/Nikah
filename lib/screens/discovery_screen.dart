// Today tab: the day's introductions, one profile per screen, swiped up for
// the next. Each card is a light biodata card with the photo in the Nikah arch,
// what our team checked, and two choices: send a proposal, or not for me.
// Asking for a number happens on the full profile.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../app_router.dart';
import '../l10n/app_strings.dart';
import '../models/match_profile.dart';
import '../models/ward_profile.dart';
import '../providers/app_store.dart';
import '../services/profile_strength.dart';
import '../theme/app_theme.dart';
import '../widgets/arch.dart';
import '../widgets/create_profile_gate.dart';
import '../widgets/app_images.dart';
import '../widgets/app_snacks.dart';
import '../widgets/upsell_sheet.dart';
import '../widgets/empty_state.dart';
import '../widgets/load_states.dart';
import '../widgets/tab_bar_inset.dart';

/// Discovery deck tab of the home shell.
class DiscoveryScreen extends StatefulWidget {
  const DiscoveryScreen({super.key});

  @override
  State<DiscoveryScreen> createState() => _DiscoveryScreenState();
}

class _DiscoveryScreenState extends State<DiscoveryScreen> {
  final PageController _pageController = PageController();

  /// The swipe-up hint shows until the member has moved once.
  bool _hasSwiped = false;

  @override
  void initState() {
    super.initState();
    final AppStore store = context.read<AppStore>();
    unawaited(store.refreshIntroductions());
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final List<MatchProfile> deck = store.discoveredProfiles;
      if (!store.isExplorer && deck.isNotEmpty) store.markProfileViewed(deck.first.id);
      unawaited(_offerRemembered(store));
    });
  }

  /// Someone who tried to send a proposal before they had a profile is offered
  /// it again once their profile is live.
  Future<void> _offerRemembered(AppStore store) async {
    final PendingIntent? intent = store.pendingIntent;
    if (intent == null || !store.isLoggedIn) return;
    await store.clearIntent();
    if (!mounted) return;
    final bool? send = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        key: const Key('remembered_proposal'),
        title: Text(tr('Your profile is live')),
        content: Text(trArgs('You wanted to send {name} a proposal. Send it now?', <String, Object>{'name': intent.name})),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text(tr('Not now'))),
          FilledButton(
            key: const Key('remembered_send'),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(tr('Send proposal')),
          ),
        ],
      ),
    );
    if (send != true || !mounted) return;
    if (store.sendProposal(intent.profileId)) {
      showSuccessSnack(context, trArgs('Proposal sent to {name}.', <String, Object>{'name': intent.name}));
    }
  }

  void _gate(String reason, [MatchProfile? wanted]) => unawaited(showCreateProfileGate(
        context,
        reason: reason,
        intent: wanted == null ? null : PendingIntent(wanted.id, wanted.firstName),
      ));

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  /// Refreshes behind the cards, so nothing disappears while it loads.
  Future<void> _pullToRefresh() async {
    final AppStore store = context.read<AppStore>();
    await store.refreshIntroductions(keepDeck: true);
    if (!mounted) return;
    if (store.introductionsError != null) {
      showAppSnack(
        context,
        store.introductionsError!,
        icon: Icons.wifi_off_rounded,
      );
    } else if (_pageController.hasClients) {
      _pageController.jumpToPage(0);
    }
  }

  /// Slide the deck to the next card after an action removes the current one.
  void _advanceCard(int removedIndex, int remainingCount) {
    if (!mounted || remainingCount == 0 || !_pageController.hasClients) return;
    final int target = removedIndex >= remainingCount
        ? remainingCount - 1
        : removedIndex;
    _pageController.animateToPage(
      target,
      duration: const Duration(milliseconds: 340),
      curve: Curves.easeOutCubic,
    );
  }

  void _sendProposal(MatchProfile profile, int index) {
    final AppStore store = context.read<AppStore>();
    if (store.isExplorer) {
      _gate(trArgs('Make your profile to send {name} a proposal. We will remind you once it is live.',
          <String, Object>{'name': profile.firstName}), profile);
      return;
    }
    final bool ok = store.sendProposal(profile.id);
    if (!ok) {
      unawaited(
        showUpsellSheet(
          context,
          store.pendingLimitReached
              ? UpsellReason.pendingLimit
              : UpsellReason.dailyProposals,
        ),
      );
      return;
    }
    showSuccessSnack(
      context,
      trArgs('Proposal sent to {name}.', <String, Object>{
        'name': profile.firstName,
      }),
    );
    _advanceCard(index, store.discoveredProfiles.length);
  }

  void _markIncompatible(MatchProfile profile, int index) {
    final AppStore store = context.read<AppStore>();
    if (store.isExplorer) {
      // Nothing to remember before a profile: just the next one.
      if (_pageController.hasClients) {
        _pageController.nextPage(duration: const Duration(milliseconds: 340), curve: Curves.easeOutCubic);
      }
      return;
    }
    store.markIncompatible(profile.id);
    showAppSnack(
      context,
      trArgs('Not for you. We will not show {name} again.', <String, Object>{
        'name': profile.firstName,
      }),
      icon: Icons.close_rounded,
    );
    _advanceCard(index, store.discoveredProfiles.length);
  }

  @override
  Widget build(BuildContext context) {
    final AppStore store = context.watchStore(const <StoreArea>{
      StoreArea.discovery,
      StoreArea.connections,
      StoreArea.session,
      StoreArea.profile,
      StoreArea.inbox,
    });
    final List<MatchProfile> profiles = store.discoveredProfiles;
    final bool explorer = store.isExplorer;
    final bool hasEndCard =
        explorer ||
        store.reachedProfileLimit ||
        store.isLoadingIntroductions ||
        store.introductionsError != null;
    final String firstName =
        store.profile?.displayName.split(' ').firstOrNull ?? '';

    return Scaffold(
      backgroundColor: AppTheme.paper,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            _TodayHeader(
              firstName: firstName,
              unread: store.unreadNotificationCount,
              activeFilters: store.filters.activeCount,
              premium: store.isPremium,
              gate: explorer ? _gate : null,
            ),
            if (explorer)
              _ExploreProgress(percent: profileStrength(store.profile ?? const WardProfile(), store.verificationDocs).percent)
            else
            _TodayStrip(
              left: store.proposalsLeft,
              quota: store.dailyProposalLimit,
              premium: store.isPremium,
              freeLeft: store.freeProfilesLeft,
              freeAllowance: store.freeProfileAllowance,
            ),
            Expanded(
              child: Padding(
                // The deck stops above the frosted tab bar, so each card's
                // buttons are never under it.
                padding: EdgeInsets.only(bottom: tabBarInset(context)),
                child: profiles.isEmpty && store.isLoadingIntroductions
                  ? const AppSkeleton()
                  : profiles.isEmpty && store.reachedProfileLimit
                  ? _UnlockMoreCard(limit: store.freeProfileAllowance)
                  : profiles.isEmpty && store.introductionsError != null
                  ? EmptyState(
                      icon: Icons.wifi_off_rounded,
                      title: tr('Could not load introductions'),
                      body: store.introductionsError!,
                      actionLabel: tr('Try again'),
                      onAction: store.refreshIntroductions,
                    )
                  : profiles.isEmpty
                  ? RefreshIndicator(
                      onRefresh: store.refreshIntroductions,
                      child: ListView(
                        children: <Widget>[
                          EmptyState(
                            icon: Icons.nightlight_outlined,
                            title: tr('That is everyone for today'),
                            body: tr(
                              'Every profile that fits your preferences has been considered. '
                              'New members are reviewed every day, or widen your preferences.',
                            ),
                            actionLabel: tr('Adjust Filters'),
                            onAction: () => context.push(AppRoutes.filters),
                          ),
                        ],
                      ),
                    )
                  : RefreshIndicator(
                      color: AppTheme.brand,
                      // Pulling down on the first card refreshes, as in a feed.
                      onRefresh: _pullToRefresh,
                      child: PageView.builder(
                        key: const Key('discovery_deck'),
                        controller: _pageController,
                        scrollDirection: Axis.vertical,
                        // Always scrollable, so a single card can still be pulled.
                        physics: const PageScrollPhysics(
                          parent: AlwaysScrollableScrollPhysics(),
                        ),
                        itemCount: profiles.length + (hasEndCard ? 1 : 0),
                        onPageChanged: (int index) {
                          HapticFeedback.selectionClick();
                          if (!_hasSwiped) setState(() => _hasSwiped = true);
                          if (index < profiles.length && !explorer) {
                            store.markProfileViewed(profiles[index].id);
                          }
                          if (index >= profiles.length - 2 &&
                              index < profiles.length) {
                            unawaited(store.loadMoreIntroductions());
                          }
                        },
                        itemBuilder: (BuildContext context, int index) {
                          if (index >= profiles.length) {
                            if (explorer && !store.isLoadingIntroductions) return const _ExploreEndCard();
                            if (store.reachedProfileLimit) {
                              return _UnlockMoreCard(
                                limit: store.freeProfileAllowance,
                              );
                            }
                            if (store.introductionsError != null) {
                              return EmptyState(
                                icon: Icons.wifi_off_rounded,
                                title: tr('Could not load introductions'),
                                body: store.introductionsError!,
                                actionLabel: tr('Try again'),
                                onAction: store.loadMoreIntroductions,
                              );
                            }
                            return const _DeckSkeleton();
                          }
                          return _IntroCard(
                            profile: profiles[index],
                            locked: explorer,
                            showSwipeHint:
                                index == 0 &&
                                !_hasSwiped &&
                                (profiles.length > 1 || hasEndCard),
                            onPass: () =>
                                _markIncompatible(profiles[index], index),
                            onProposal: () =>
                                _sendProposal(profiles[index], index),
                            onOpen: () => explorer
                                ? _gate(trArgs('Make your profile to see all about {name}, and their photos.',
                                    <String, Object>{'name': profiles[index].firstName}))
                                : context.push(AppRoutes.matchDetail(profiles[index].id)),
                          );
                        },
                      ),
                    ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Greeting, the serif page title, and round buttons for search, updates,
/// filters and, for free members, membership.
class _TodayHeader extends StatelessWidget {
  const _TodayHeader({
    required this.firstName,
    required this.unread,
    required this.activeFilters,
    required this.premium,
    this.gate,
  });

  final String firstName;
  final int unread;
  final int activeFilters;
  final bool premium;

  /// Set while looking around before a profile: these buttons ask for one.
  final void Function(String reason)? gate;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 12, 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  firstName.isEmpty
                      ? tr('Assalamu alaikum')
                      : trArgs('Assalamu alaikum, {name}', <String, Object>{
                          'name': firstName,
                        }),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTheme.ts(
                    13,
                    FontWeight.w600,
                    color: AppTheme.slate500,
                  ),
                ),
                Text(
                  tr('Today'),
                  style: AppTheme.serif(
                    32,
                    color: AppTheme.night,
                    height: 1.15,
                  ),
                ),
              ],
            ),
          ),
          if (!premium)
            _RoundButton(
              key: const Key('today_membership'),
              tooltip: tr('Premium'),
              icon: Icons.workspace_premium_outlined,
              color: AppTheme.goldDeep,
              onTap: () => gate != null
                  ? gate!(tr('Make your profile first. Premium opens every profile once you are a member.'))
                  : context.push(AppRoutes.plans),
            ),
          _RoundButton(
            key: const Key('discovery_open_search'),
            tooltip: tr('Search'),
            icon: Icons.search_rounded,
            onTap: () => gate != null
                ? gate!(tr('Make your profile to search members by name, place and more.'))
                : context.push(AppRoutes.search),
          ),
          _RoundButton(
            key: const Key('notifications_bell'),
            tooltip: tr('Notifications'),
            icon: Icons.notifications_none_rounded,
            badge: unread,
            onTap: () => context.push(AppRoutes.notifications),
          ),
          _RoundButton(
            key: const Key('discovery_open_filters'),
            tooltip: tr('Search & Filters'),
            icon: Icons.tune_rounded,
            badge: activeFilters,
            onTap: () => gate != null
                ? gate!(tr('Make your profile to choose who you are introduced to.'))
                : context.push(AppRoutes.filters),
          ),
        ],
      ),
    );
  }
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({
    super.key,
    required this.tooltip,
    required this.icon,
    required this.onTap,
    this.badge = 0,
    this.color = AppTheme.night,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback onTap;
  final int badge;
  final Color color;

  @override
  Widget build(BuildContext context) {
    Widget glyph = Icon(icon, size: 21, color: color);
    if (badge > 0) {
      glyph = Badge(
        label: Text('$badge'),
        backgroundColor: AppTheme.rose,
        textColor: Colors.white,
        child: glyph,
      );
    }
    return Padding(
      padding: const EdgeInsets.only(left: 6),
      child: Tooltip(
        message: tooltip,
        child: Material(
          color: Colors.white,
          shape: const CircleBorder(side: BorderSide(color: AppTheme.slate200)),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox(width: 40, height: 40, child: Center(child: glyph)),
          ),
        ),
      ),
    );
  }
}

/// How many proposals are left today, as a row of small arches, and the free
/// profiles left for a member without Premium.
class _TodayStrip extends StatelessWidget {
  const _TodayStrip({
    required this.left,
    required this.quota,
    required this.premium,
    required this.freeLeft,
    required this.freeAllowance,
  });

  final int left;
  final int quota;
  final bool premium;
  final int? freeLeft;
  final int freeAllowance;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 6, 20, 10),
      child: Row(
        children: <Widget>[
          if (premium)
            Text(
              tr('Unlimited proposals today'),
              key: const Key('proposals_left'),
              style: AppTheme.ts(
                12.5,
                FontWeight.w700,
                color: AppTheme.slate600,
              ),
            )
          else ...<Widget>[
            for (int i = 0; i < quota.clamp(0, 10); i++)
              Padding(
                padding: const EdgeInsets.only(right: 3),
                child: ArchFrame(
                  point: 0.3,
                  child: Container(
                    width: 9,
                    height: 13,
                    color: i < left ? AppTheme.rose : AppTheme.slate300,
                  ),
                ),
              ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                trArgs('{count} left today', <String, Object>{'count': left}),
                key: const Key('proposals_left'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTheme.ts(
                  12.5,
                  FontWeight.w700,
                  color: AppTheme.slate600,
                ),
              ),
            ),
          ],
          if (premium) const Spacer(),
          if (freeLeft != null)
            Container(
              key: const Key('free_profiles_left'),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: AppTheme.ivoryWarm,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppTheme.gold),
              ),
              child: Text(
                trArgs('{left} of {total} free views', <String, Object>{
                  'left': freeLeft!,
                  'total': freeAllowance,
                }),
                style: AppTheme.ts(
                  11,
                  FontWeight.w700,
                  color: AppTheme.goldDeep,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Stands in for the next card while a page of profiles loads.
class _DeckSkeleton extends StatelessWidget {
  const _DeckSkeleton();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: Semantics(
        label: tr('Loading more profiles'),
        child: Container(
          key: const Key('deck_skeleton'),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(30),
            border: Border.all(color: AppTheme.slate200),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: ArchFrame(child: Container(color: AppTheme.slate100)),
              ),
              const SizedBox(height: 16),
              Container(height: 22, width: 170, color: AppTheme.slate100),
              const SizedBox(height: 12),
              Container(
                height: 12,
                width: double.infinity,
                color: AppTheme.slate100,
              ),
              const SizedBox(height: 8),
              Container(height: 12, width: 200, color: AppTheme.slate100),
            ],
          ),
        ),
      ),
    );
  }
}

/// Shown once the free profiles are used.
class _UnlockMoreCard extends StatelessWidget {
  const _UnlockMoreCard({required this.limit});

  final int limit;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        key: const Key('unlock_more'),
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            ArchFrame(
              point: 0.3,
              child: Container(
                width: 74,
                height: 92,
                color: AppTheme.night,
                alignment: const Alignment(0, 0.3),
                child: const Icon(
                  Icons.lock_outline_rounded,
                  size: 30,
                  color: AppTheme.goldAccent,
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              '${tr('You have seen your free profiles')} ($limit)',
              textAlign: TextAlign.center,
              style: AppTheme.serif(24, color: AppTheme.night),
            ),
            const SizedBox(height: 8),
            Text(
              tr(
                'Choose a plan to see more. Proposals you sent and received stay free.',
              ),
              textAlign: TextAlign.center,
              style: AppTheme.bodySmall,
            ),
            const SizedBox(height: 18),
            FilledButton(
              key: const Key('see_plans'),
              onPressed: () => context.push(AppRoutes.plans),
              child: Text(tr('See plans')),
            ),
          ],
        ),
      ),
    );
  }
}

/// One introduction: the photo in the arch, a biodata grid, what our team
/// checked, and the two choices.
class _IntroCard extends StatelessWidget {
  const _IntroCard({
    required this.profile,
    required this.onPass,
    required this.onProposal,
    required this.onOpen,
    this.showSwipeHint = false,
    this.locked = false,
  });

  final MatchProfile profile;
  final bool showSwipeHint;

  /// Looking around before a profile: photos stay locked.
  final bool locked;
  final VoidCallback onPass;
  final VoidCallback onProposal;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final String studied = profile.university.isNotEmpty
        ? profile.university
        : profile.education;
    final bool idChecked =
        profile.verifiedDocs.contains('name-proof') || profile.isVerified;
    final String? active = profile.activeDaysAgo == null
        ? null
        : profile.activeDaysAgo == 0
        ? tr('Active today')
        : trArgs('Active {count}d ago', <String, Object>{
            'count': profile.activeDaysAgo!,
          });
    final List<(String, String)> facts = <(String, String)>[
      if (profile.profession.isNotEmpty) (tr('Works as'), profile.profession),
      if (studied.isNotEmpty) (tr('Studied'), studied),
      if (profile.location.isNotEmpty) (tr('Lives in'), profile.location),
      if (profile.height.isNotEmpty)
        (tr('Height'), profile.height.split(' ').first),
      if (profile.maritalStatus.isNotEmpty)
        (tr('Status'), tr(profile.maritalStatus)),
      if (profile.caste.isNotEmpty) (tr('Caste'), _caste(profile.caste)),
    ];
    final String readiness = profile.marriageReadiness
        .replaceFirst('Ready ', '')
        .trim();

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: Material(
        key: Key('discovery_card_${profile.id}'),
        color: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(30),
          side: const BorderSide(color: AppTheme.slate200),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: const Key('discovery_view_profile'),
          onTap: onOpen,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                // The photo, in the arch of the logo.
                Expanded(
                  child: Stack(
                    children: <Widget>[
                      Positioned.fill(
                        child: ArchFrame(
                          bottomRadius: 22,
                          borderColor: AppTheme.goldAccent,
                          borderWidth: 2,
                          child:
                              profile.photosHidden ||
                                  profile.imageUrl.trim().isEmpty
                              ? _HiddenPhoto(name: profile.name, locked: locked)
                              : AppNetworkImage(url: profile.imageUrl),
                        ),
                      ),
                      if (!showSwipeHint)
                        Positioned(
                          left: 12,
                          bottom: 12,
                          child: _PhotoTag(
                            icon: profile.isSelfManaged
                                ? Icons.person_outline_rounded
                                : Icons.family_restroom_rounded,
                            label: profile.isSelfManaged
                                ? tr('Own profile')
                                : tr('Family-run profile'),
                          ),
                        ),
                      if (profile.isNew && !profile.isProfileOfDay && !showSwipeHint)
                        Positioned(
                          right: 12,
                          bottom: 12,
                          child: _PhotoTag(
                            icon: Icons.auto_awesome_rounded,
                            label: tr('New'),
                            gold: true,
                          ),
                        ),
                      if (showSwipeHint)
                        const Positioned.fill(
                          child: Align(
                            alignment: Alignment(0, 0.93),
                            child: _SwipeHint(),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                if (profile.isProfileOfDay) ...<Widget>[
                  const _PhotoTag(
                    key: Key('profile_of_day_tag'),
                    icon: Icons.star_rounded,
                    label: 'Profile of the day',
                    gold: true,
                  ),
                  const SizedBox(height: 8),
                ],
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: <Widget>[
                    Expanded(
                      child: Text.rich(
                        TextSpan(
                          children: <InlineSpan>[
                            TextSpan(text: profile.name),
                            TextSpan(
                              text: '  ${profile.age}',
                              style: AppTheme.serif(24, color: AppTheme.rose),
                            ),
                          ],
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTheme.serif(
                          26,
                          color: AppTheme.night,
                          height: 1.1,
                        ),
                      ),
                    ),
                    if (profile.matchPercent > 0)
                      _FitBadge(percent: profile.matchPercent),
                  ],
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 10,
                  runSpacing: 2,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: <Widget>[
                    if (idChecked)
                      _TrustBit(
                        icon: Icons.verified_user_outlined,
                        label: tr('ID checked'),
                        color: AppTheme.success,
                      ),
                    if (profile.isWaliVerified)
                      _TrustBit(
                        icon: Icons.shield_outlined,
                        label: tr('Wali verified'),
                        color: AppTheme.brand,
                      ),
                    if (active != null)
                      _TrustBit(
                        icon: Icons.schedule_rounded,
                        label: active,
                        color: AppTheme.slate500,
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                _BiodataGrid(facts: facts.take(6).toList()),
                if (readiness.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 8),
                  Text(
                    trArgs('Hoping to marry {when}', <String, Object>{
                      'when': readiness.toLowerCase(),
                    }),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.ts(
                      12.5,
                      FontWeight.w600,
                      color: AppTheme.slate600,
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                Row(
                  children: <Widget>[
                    OutlinedButton(
                      key: Key('discovery_pass_${profile.id}'),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 50),
                        foregroundColor: AppTheme.slate700,
                        side: const BorderSide(color: AppTheme.slate300),
                      ),
                      onPressed: onPass,
                      child: Text(tr('Not for me')),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton.icon(
                        key: Key('discovery_intro_${profile.id}'),
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(0, 50),
                          backgroundColor: AppTheme.rose,
                          foregroundColor: Colors.white,
                          shape: const StadiumBorder(),
                          textStyle: AppTheme.ts(15, FontWeight.w800),
                        ),
                        onPressed: onProposal,
                        icon: const Icon(Icons.favorite_rounded, size: 18),
                        label: Text(tr('Send proposal')),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static String _caste(String caste) {
    final String c = caste.trim();
    if (c.toLowerCase() == 'beyond caste') return tr('Open to all');
    return tr(c);
  }
}

/// Stands in for a photo that is shown only after a match, or missing.
class _HiddenPhoto extends StatelessWidget {
  const _HiddenPhoto({required this.name, this.locked = false});

  final String name;
  final bool locked;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(gradient: AppTheme.brandWash),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          Text(
            name.isEmpty ? '?' : name.characters.first.toUpperCase(),
            style: AppTheme.serif(64, color: AppTheme.gold),
          ),
          const SizedBox(height: 4),
          if (locked) const Icon(Icons.lock_outline_rounded, size: 16, color: AppTheme.moonlight),
          Text(
            locked ? tr('Make your profile to see photos') : tr('Photos shown after you match'),
            style: AppTheme.ts(
              11.5,
              FontWeight.w600,
              color: AppTheme.moonlight,
            ),
          ),
        ],
      ),
    );
  }
}

class _PhotoTag extends StatelessWidget {
  const _PhotoTag({super.key, required this.icon, required this.label, this.gold = false});

  final IconData icon;
  final String label;
  final bool gold;

  @override
  Widget build(BuildContext context) {
    final Color fg = gold ? AppTheme.goldInk : Colors.white;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: gold ? AppTheme.gold : AppTheme.night.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 12, color: fg),
          const SizedBox(width: 4),
          Text(tr(label), style: AppTheme.ts(10.5, FontWeight.w700, color: fg)),
        ],
      ),
    );
  }
}

/// How well the profile fits the member's preferences, as a short bar.
class _FitBadge extends StatelessWidget {
  const _FitBadge({required this.percent});

  final int percent;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 10, bottom: 3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: <Widget>[
          Text(
            trArgs('{percent}% fit', <String, Object>{'percent': percent}),
            style: AppTheme.ts(12, FontWeight.w800, color: AppTheme.brand),
          ),
          const SizedBox(height: 3),
          ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: SizedBox(
              width: 56,
              height: 5,
              child: LinearProgressIndicator(
                value: (percent / 100).clamp(0.0, 1.0),
                backgroundColor: AppTheme.brandSoft,
                color: AppTheme.goldAccent,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TrustBit extends StatelessWidget {
  const _TrustBit({
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Icon(icon, size: 14, color: color),
        const SizedBox(width: 4),
        Text(label, style: AppTheme.ts(12, FontWeight.w700, color: color)),
      ],
    );
  }
}

/// Up to six facts in two columns, like a printed biodata.
class _BiodataGrid extends StatelessWidget {
  const _BiodataGrid({required this.facts});

  final List<(String, String)> facts;

  @override
  Widget build(BuildContext context) {
    final List<Widget> rows = <Widget>[];
    for (int i = 0; i < facts.length; i += 2) {
      rows.add(
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Expanded(child: _Fact(facts[i])),
            const SizedBox(width: 12),
            Expanded(
              child: i + 1 < facts.length
                  ? _Fact(facts[i + 1])
                  : const SizedBox.shrink(),
            ),
          ],
        ),
      );
      if (i + 2 < facts.length) rows.add(const SizedBox(height: 8));
    }
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: AppTheme.paper,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(children: rows),
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact(this.fact);

  final (String, String) fact;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          fact.$1.toUpperCase(),
          maxLines: 1,
          style: AppTheme.ts(
            9.5,
            FontWeight.w800,
            color: AppTheme.slate400,
            letterSpacing: 0.8,
          ),
        ),
        const SizedBox(height: 1),
        Text(
          fact.$2,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTheme.ts(13, FontWeight.w700, color: AppTheme.slate800),
        ),
      ],
    );
  }
}

/// "Swipe up for the next profile", shown on the first card until the member
/// has moved once. The arrow drifts upward a few times to show the direction.
class _SwipeHint extends StatefulWidget {
  const _SwipeHint();

  @override
  State<_SwipeHint> createState() => _SwipeHintState();
}

class _SwipeHintState extends State<_SwipeHint>
    with SingleTickerProviderStateMixin {
  late final AnimationController _drift = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void initState() {
    super.initState();
    // Still for anyone who asked for less motion, and in tests.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final bool still = MediaQuery.of(context).disableAnimations;
      if (!still) _drift.repeat(reverse: true, count: 6);
    });
  }

  @override
  void dispose() {
    _drift.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        key: const Key('discovery_swipe_hint'),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: AppTheme.night.withValues(alpha: 0.7),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            AnimatedBuilder(
              animation: _drift,
              builder: (BuildContext context, Widget? child) =>
                  Transform.translate(
                    offset: Offset(0, -3 * _drift.value),
                    child: child,
                  ),
              child: const Icon(
                Icons.keyboard_double_arrow_up_rounded,
                size: 16,
                color: AppTheme.gold,
              ),
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                tr('Swipe up for the next profile'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTheme.ts(11.5, FontWeight.w700, color: Colors.white),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// How far their profile is, and the way back to it, while they look around.
class _ExploreProgress extends StatelessWidget {
  const _ExploreProgress({required this.percent});

  final int percent;

  @override
  Widget build(BuildContext context) {
    final int minutes = (5 * (100 - percent) / 100).ceil().clamp(1, 5);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
      child: Material(
        key: const Key('explore_progress'),
        color: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: AppTheme.gold),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () => context.go(AppRoutes.startProfile),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        trArgs('Your profile: {percent}% · about {minutes} min left',
                            <String, Object>{'percent': percent, 'minutes': minutes}),
                        style: AppTheme.ts(12.5, FontWeight.w700, color: AppTheme.slate800),
                      ),
                      const SizedBox(height: 6),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(3),
                        child: LinearProgressIndicator(
                          value: percent / 100,
                          minHeight: 5,
                          backgroundColor: AppTheme.slate100,
                          color: AppTheme.goldAccent,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Text(tr('Continue'), style: AppTheme.ts(13, FontWeight.w800, color: AppTheme.brand)),
                const Icon(Icons.chevron_right_rounded, color: AppTheme.brand),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The last card of the look around: the way in.
class _ExploreEndCard extends StatelessWidget {
  const _ExploreEndCard();

  @override
  Widget build(BuildContext context) {
    return Padding(
      key: const Key('explore_end'),
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: Center(
        child: CreateProfileBanner(
          title: tr('Like what you see?'),
          body: tr('Make your profile to see photos, send proposals and get introductions picked for you every day.'),
        ),
      ),
    );
  }
}
