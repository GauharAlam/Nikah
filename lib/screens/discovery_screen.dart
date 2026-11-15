// Discovery tab — "Introductions for you": one profile per screen, swiped
// up for the next like a reel, with Incompatible / Send Proposal / Request
// Contact on each card.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../app_router.dart';
import '../config/app_config.dart';
import '../l10n/app_strings.dart';
import '../models/match_profile.dart';
import '../providers/app_store.dart';
import '../theme/app_theme.dart';
import '../widgets/app_banners.dart';
import '../widgets/app_brand.dart';
import '../widgets/app_images.dart';
import '../widgets/app_snacks.dart';
import '../widgets/upsell_sheet.dart';
import '../widgets/empty_state.dart';
import '../widgets/load_states.dart';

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
      final List<MatchProfile> deck = store.discoveredProfiles;
      if (mounted && deck.isNotEmpty) store.markProfileViewed(deck.first.id);
    });
  }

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
      showAppSnack(context, store.introductionsError!, icon: Icons.wifi_off_rounded);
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
    final bool ok = store.sendProposal(profile.id);
    if (!ok) {
      unawaited(showUpsellSheet(
        context,
        store.pendingLimitReached ? UpsellReason.pendingLimit : UpsellReason.dailyProposals,
      ));
      return;
    }
    showSuccessSnack(
      context,
      trArgs('Proposal sent to {name}.', <String, Object>{'name': profile.firstName}),
    );
    _advanceCard(index, store.discoveredProfiles.length);
  }

  void _requestContact(MatchProfile profile, int index) {
    final AppStore store = context.read<AppStore>();
    final bool ok = store.requestContact(profile.id);
    if (!ok) {
      showAppSnack(
        context,
        'Out of contact credits — top up from the Premium tab.',
        icon: Icons.diamond_outlined,
        background: AppTheme.goldDeep,
      );
      return;
    }
    showWaliSnack(context, trArgs('Contact request sent to {name}', <String, Object>{'name': profile.firstName}));
    _advanceCard(index, store.discoveredProfiles.length);
  }

  void _markIncompatible(MatchProfile profile, int index) {
    final AppStore store = context.read<AppStore>();
    store.markIncompatible(profile.id);
    showAppSnack(
      context,
      'Marked incompatible — we will show more like your preferences.',
      icon: Icons.close_rounded,
    );
    _advanceCard(index, store.discoveredProfiles.length);
  }

  @override
  Widget build(BuildContext context) {
    final AppStore store = context.watchStore(const <StoreArea>{
      StoreArea.discovery, StoreArea.connections, StoreArea.session, StoreArea.profile, StoreArea.inbox,
    });
    final List<MatchProfile> profiles = store.discoveredProfiles;
    final bool hasEndCard = store.reachedProfileLimit ||
        store.isLoadingIntroductions ||
        store.introductionsError != null;
    final String firstName =
        store.profile?.displayName.split(' ').firstOrNull ?? 'there';

    return Scaffold(
      backgroundColor: AppTheme.canvas,
      appBar: AppBar(
        centerTitle: false,
        titleSpacing: 16,
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const NikahLogoMark(size: 30),
            const SizedBox(width: 9),
            Flexible(
              child: Text(
                AppBrand.name,
                style: AppTheme.ts(16.5, FontWeight.w800, color: AppTheme.slate900),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        actions: <Widget>[
          IconButton(
            key: const Key('discovery_open_search'),
            tooltip: tr('Search Rishtey'),
            onPressed: () => context.push(AppRoutes.search),
            icon: const Icon(Icons.search_rounded),
          ),
          NotificationBell(
            unread: store.unreadNotificationCount,
            onTap: () => context.push(AppRoutes.notifications),
          ),
          IconButton(
            key: const Key('discovery_open_filters'),
            tooltip: tr('Search & Filters'),
            onPressed: () => context.push(AppRoutes.filters),
            icon: Badge.count(
              isLabelVisible: store.filters.activeCount > 0,
              backgroundColor: AppTheme.green,
              textStyle: AppTheme.ts(9, FontWeight.w800, color: AppTheme.ivory),
              count: store.filters.activeCount,
              child: const Icon(Icons.tune_rounded),
            ),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  trArgs('Assalamu Alaikum, {name} 👋', <String, Object>{'name': firstName}),
                  style: AppTheme.ts(14, FontWeight.w600, color: AppTheme.slate500),
                ),
                if (store.freeProfilesLeft != null)
                  Text(
                    key: const Key('free_profiles_left'),
                    '${store.freeProfilesLeft} ${tr('of')} ${store.freeProfileAllowance} ${tr('free profiles left')}',
                    style: AppTheme.ts(12, FontWeight.w700, color: AppTheme.goldDeep),
                  ),
                const SizedBox(height: 4),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: <Widget>[
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text.rich(
                          TextSpan(
                            children: <InlineSpan>[
                              TextSpan(text: tr('Introductions ')),
                              TextSpan(
                                text: tr('for you'),
                                style: AppTheme.ts(
                                  23,
                                  FontWeight.w800,
                                  color: AppTheme.green,
                                ),
                              ),
                            ],
                          ),
                          style: AppTheme.ts(
                            23,
                            FontWeight.w800,
                            color: AppTheme.slate900,
                          ),
                          maxLines: 1,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    _ProposalsPill(
                      used: store.proposalsSentToday,
                      quota: store.dailyProposalLimit,
                    ),
                  ],
                ),
              ],
            ),
          ),
          Expanded(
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
                    icon: Icons.explore_off_rounded,
                    title: tr('All reviewed'),
                    body: tr('Every profile matching your preferences has been '
                        'considered. Broaden your search to keep browsing.'),
                    actionLabel: tr('Adjust Filters'),
                    onAction: () => context.push(AppRoutes.filters),
                        ),
                      ],
                    ),
                  )
                : RefreshIndicator(
                    // Pulling down on the first card refreshes, as in a feed.
                    onRefresh: _pullToRefresh,
                    child: PageView.builder(
                      key: const Key('discovery_deck'),
                      controller: _pageController,
                      scrollDirection: Axis.vertical,
                      // Always scrollable, so a single card can still be pulled.
                      physics: const PageScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
                      itemCount: profiles.length + (hasEndCard ? 1 : 0),
                      onPageChanged: (int index) {
                        HapticFeedback.selectionClick();
                        if (!_hasSwiped) setState(() => _hasSwiped = true);
                        if (index < profiles.length) {
                          store.markProfileViewed(profiles[index].id);
                        }
                        if (index >= profiles.length - 2 && index < profiles.length) {
                          unawaited(store.loadMoreIntroductions());
                        }
                      },
                      itemBuilder: (BuildContext context, int index) {
                        if (index >= profiles.length) {
                          if (store.reachedProfileLimit) {
                            return _UnlockMoreCard(limit: store.freeProfileAllowance);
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
                        return _DeckCard(
                          profile: profiles[index],
                          matchPercent: profiles[index].matchPercent,
                          showSwipeHint: index == 0 && !_hasSwiped &&
                              (profiles.length > 1 || hasEndCard),
                          onIncompatible: () =>
                              _markIncompatible(profiles[index], index),
                          onProposal: () => _sendProposal(profiles[index], index),
                          onContact: () => _requestContact(profiles[index], index),
                          onExplore: () =>
                              context.push(AppRoutes.matchDetail(profiles[index].id)),
                        );
                      },
                    ),
                  ),
          ),
          const SizedBox(height: 4),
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
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Semantics(
        label: tr('Loading more profiles'),
        child: Container(
          key: const Key('deck_skeleton'),
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: AppTheme.slate100,
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: AppTheme.slate200, width: 1.6),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.end,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Container(height: 20, width: 170, color: AppTheme.slate200),
              const SizedBox(height: 12),
              Container(height: 12, width: double.infinity, color: AppTheme.slate200),
              const SizedBox(height: 8),
              Container(height: 12, width: 200, color: AppTheme.slate200),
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
            const Icon(Icons.lock_outline_rounded, size: 52, color: AppTheme.goldAccent),
            const SizedBox(height: 14),
            Text(
              '${tr('You have seen your free profiles')} ($limit)',
              textAlign: TextAlign.center,
              style: AppTheme.ts(20, FontWeight.w800, color: AppTheme.slate900),
            ),
            const SizedBox(height: 8),
            Text(
              tr('Choose a plan to see more. Proposals you sent and received stay free.'),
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

/// "0/5 PROPOSALS SENT" counter pill in the header.
class _ProposalsPill extends StatelessWidget {
  const _ProposalsPill({required this.used, required this.quota});

  final int used;
  final int quota;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppTheme.slate200),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Container(
            width: 24,
            height: 24,
            decoration: const BoxDecoration(
              color: AppTheme.green,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.send_rounded,
              size: 12,
              color: Colors.white,
            ),
          ),
          const SizedBox(width: 7),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                '$used/$quota',
                style: AppTheme.ts(12.5, FontWeight.w800, color: AppTheme.slate900),
              ),
              Text(
                tr('PROPOSALS SENT'),
                style: AppTheme.ts(
                  7.5,
                  FontWeight.w700,
                  color: AppTheme.slate500,
                  letterSpacing: 0.4,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// One full-bleed introduction card with the three actions.
class _DeckCard extends StatelessWidget {
  const _DeckCard({
    required this.profile,
    required this.matchPercent,
    required this.onIncompatible,
    required this.onProposal,
    required this.onContact,
    required this.onExplore,
    this.showSwipeHint = false,
  });

  final MatchProfile profile;
  final int matchPercent;
  final bool showSwipeHint;
  final VoidCallback onIncompatible;
  final VoidCallback onProposal;
  final VoidCallback onContact;
  final VoidCallback onExplore;

  @override
  Widget build(BuildContext context) {
    final String educationLine = profile.university.isNotEmpty
        ? profile.university
        : profile.education;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Container(
        key: Key('discovery_card_${profile.id}'),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(28),
          border: Border.all(
            color: AppTheme.goldAccent.withValues(alpha: 0.55),
            width: 1.6,
          ),
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: AppTheme.slate900.withValues(alpha: 0.14),
              blurRadius: 24,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(27),
          child: Stack(
            children: <Widget>[
              Positioned.fill(child: AppNetworkImage(url: profile.imageUrl)),
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.bottomCenter,
                      end: Alignment.topCenter,
                      stops: const <double>[0, 0.42, 0.78],
                      colors: <Color>[
                        const Color(0xFF101613).withValues(alpha: 0.92),
                        const Color(0xFF101613).withValues(alpha: 0.45),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
              ),
              Positioned(
                top: 14,
                left: 14,
                child: profile.isSelfManaged ? const _SelfManagedPill() : const _CrestBadge(),
              ),
              if (profile.isNew)
                const Positioned(top: 14, right: 14, child: _NewProfilePill()),
              if (showSwipeHint)
                const Positioned(top: 64, left: 16, right: 16, child: Center(child: _SwipeHint())),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              '${profile.name}, ${profile.age}',
                              style: AppTheme.ts(
                                22,
                                FontWeight.w800,
                                color: Colors.white,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (matchPercent > 0) ...<Widget>[
                            const SizedBox(width: 10),
                            _MatchRing(percent: matchPercent),
                          ],
                        ],
                      ),
                      const SizedBox(height: 7),
                      _InfoRow(
                        icon: Icons.work_outline_rounded,
                        text: profile.profession,
                      ),
                      if (educationLine.isNotEmpty)
                        _InfoRow(
                          icon: Icons.school_outlined,
                          text: educationLine,
                        ),
                      _InfoRow(
                        icon: Icons.location_on_outlined,
                        text: profile.location,
                      ),
                      const SizedBox(height: 9),
                      Wrap(
                        spacing: 7,
                        runSpacing: 7,
                        children: <Widget>[
                          _DeckChip(
                            label: profile.caste,
                            icon: Icons.groups_2_outlined,
                          ),
                          _DeckChip(
                            label: profile.maritalStatus,
                            icon: Icons.favorite_border_rounded,
                          ),
                          _DeckChip(
                            label: profile.height.split(' ').first,
                            icon: Icons.height_rounded,
                          ),
                        ],
                      ),
                      const SizedBox(height: 9),
                      Row(
                        children: <Widget>[
                          const Icon(
                            Icons.calendar_today_outlined,
                            size: 13,
                            color: AppTheme.mint,
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text.rich(
                              TextSpan(
                                children: <InlineSpan>[
                                  TextSpan(
                                    text: tr('Marriage'),
                                    style: AppTheme.ts(
                                      12.5,
                                      FontWeight.w700,
                                      color: AppTheme.mint,
                                    ),
                                  ),
                                  TextSpan(
                                    text: ' : ${profile.marriageReadiness}'
                                        .replaceFirst('Ready', ''),
                                    style: AppTheme.ts(
                                      12.5,
                                      FontWeight.w600,
                                      color: Colors.white,
                                    ),
                                  ),
                                ],
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Flexible(
                            child: _CircleAction(
                              key: Key('discovery_pass_${profile.id}'),
                              label: tr('Incompatible'),
                              background: Colors.white,
                              iconColor: AppTheme.danger,
                              icon: Icons.close_rounded,
                              onTap: onIncompatible,
                            ),
                          ),
                          Flexible(
                            child: _CircleAction(
                              key: Key('discovery_intro_${profile.id}'),
                              label: tr('Send Proposal'),
                              background: AppTheme.green,
                              iconColor: Colors.white,
                              icon: Icons.favorite_rounded,
                              size: 74,
                              ringed: true,
                              onTap: onProposal,
                            ),
                          ),
                          Flexible(
                            child: _CircleAction(
                              key: Key('discovery_contact_${profile.id}'),
                              label: tr('Request Contact'),
                              background: AppTheme.goldAccent,
                              iconColor: Colors.white,
                              icon: Icons.phone_rounded,
                              onTap: onContact,
                            ),
                          ),
                        ],
                      ),
                      Container(
                        margin: const EdgeInsets.only(top: 12),
                        padding: const EdgeInsets.only(top: 8),
                        decoration: BoxDecoration(
                          border: Border(
                            top: BorderSide(
                              color: Colors.white.withValues(alpha: 0.16),
                            ),
                          ),
                        ),
                        child: InkWell(
                          key: const Key('discovery_view_profile'),
                          onTap: onExplore,
                          borderRadius: BorderRadius.circular(10),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: <Widget>[
                                Text(
                                  tr('View full profile'),
                                  style: AppTheme.ts(
                                    12.5,
                                    FontWeight.w800,
                                    color: AppTheme.gold,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                const Icon(
                                  Icons.chevron_right_rounded,
                                  size: 18,
                                  color: AppTheme.gold,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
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

class _SwipeHintState extends State<_SwipeHint> with SingleTickerProviderStateMixin {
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
          color: const Color(0xFF101613).withValues(alpha: 0.62),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            AnimatedBuilder(
              animation: _drift,
              builder: (BuildContext context, Widget? child) => Transform.translate(
                offset: Offset(0, -3 * _drift.value),
                child: child,
              ),
              child: const Icon(Icons.keyboard_double_arrow_up_rounded, size: 16, color: AppTheme.mint),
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

/// Gold crest circle pinned to the top-left of the card photo.
class _CrestBadge extends StatelessWidget {
  const _CrestBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 42,
      height: 42,
      decoration: BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
        border: Border.all(color: AppTheme.goldAccent, width: 2),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: AppTheme.slate900.withValues(alpha: 0.2),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      alignment: Alignment.center,
      child: const NikahWordmark(size: 24, green: true),
    );
  }
}

/// "✨ New Profile" gold pill.
class _NewProfilePill extends StatelessWidget {
  const _NewProfilePill();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: AppTheme.gold,
        borderRadius: BorderRadius.circular(20),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: AppTheme.slate900.withValues(alpha: 0.18),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          const Icon(Icons.auto_awesome_rounded, size: 11, color: AppTheme.goldInk),
          const SizedBox(width: 4),
          Text(
            tr('New Profile'),
            style: AppTheme.ts(10.5, FontWeight.w800, color: AppTheme.goldInk),
          ),
        ],
      ),
    );
  }
}

/// "Self managed" dark pill above the name.
class _SelfManagedPill extends StatelessWidget {
  const _SelfManagedPill();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFF1A1A1A).withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          const Icon(Icons.person_rounded, size: 11, color: AppTheme.mint),
          const SizedBox(width: 4),
          Text(
            tr('Self managed'),
            style: AppTheme.ts(10, FontWeight.w700, color: Colors.white),
          ),
        ],
      ),
    );
  }
}

/// Circular "% MATCH" progress ring.
class _MatchRing extends StatelessWidget {
  const _MatchRing({required this.percent});

  final int percent;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 54,
      height: 54,
      decoration: BoxDecoration(
        color: const Color(0xFF101613).withValues(alpha: 0.55),
        shape: BoxShape.circle,
      ),
      child: Stack(
        alignment: Alignment.center,
        children: <Widget>[
          SizedBox(
            width: 46,
            height: 46,
            child: CircularProgressIndicator(
              value: (percent / 100).clamp(0, 1),
              strokeWidth: 3.5,
              backgroundColor: Colors.white24,
              valueColor: const AlwaysStoppedAnimation<Color>(AppTheme.mint),
            ),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                '$percent%',
                style: AppTheme.ts(12, FontWeight.w800, color: Colors.white),
              ),
              Text(
                'MATCH',
                style: AppTheme.ts(
                  6.5,
                  FontWeight.w700,
                  color: Colors.white.withValues(alpha: 0.8),
                  letterSpacing: 0.5,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// White info row with a light-green icon (profession / education / city).
class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: <Widget>[
          Icon(icon, size: 14, color: AppTheme.mint),
          const SizedBox(width: 7),
          Flexible(
            child: Text(
              text,
              style: AppTheme.ts(
                12.5,
                FontWeight.w600,
                color: Colors.white.withValues(alpha: 0.92),
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

/// Dark translucent chip with a light-green icon.
class _DeckChip extends StatelessWidget {
  const _DeckChip({required this.label, required this.icon});

  final String label;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: const Color(0xFF1A1A1A).withValues(alpha: 0.78),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 11, color: AppTheme.mint),
          const SizedBox(width: 4),
          Text(
            label,
            style: AppTheme.ts(11, FontWeight.w600, color: Colors.white),
          ),
        ],
      ),
    );
  }
}

/// Round action button of the deck with its label underneath: white ✕,
/// green ♥ (ringed), gold 📞.
class _CircleAction extends StatelessWidget {
  const _CircleAction({
    super.key,
    required this.label,
    required this.background,
    required this.iconColor,
    required this.icon,
    required this.onTap,
    this.size = 58,
    this.ringed = false,
  });

  final String label;
  final Color background;
  final Color iconColor;
  final IconData icon;
  final VoidCallback onTap;
  final double size;
  final bool ringed;

  @override
  Widget build(BuildContext context) {
    final Widget circle = Material(
      color: background,
      shape: const CircleBorder(),
      elevation: 4,
      shadowColor: AppTheme.slate900.withValues(alpha: 0.3),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: size,
          height: size,
          child: Icon(icon, size: ringed ? 30 : 24, color: iconColor),
        ),
      ),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        ringed
            ? Container(
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: AppTheme.mint.withValues(alpha: 0.65),
                    width: 2.5,
                  ),
                ),
                child: circle,
              )
            : circle,
        const SizedBox(height: 7),
        Text(
          label,
          textAlign: TextAlign.center,
          maxLines: 1,
          softWrap: false,
          overflow: TextOverflow.ellipsis,
          style: AppTheme.ts(
            10.5,
            FontWeight.w700,
            color: Colors.white.withValues(alpha: 0.94),
          ),
        ),
      ],
    );
  }
}
