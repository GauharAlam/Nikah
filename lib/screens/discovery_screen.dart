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
import '../widgets/frames.dart';
import '../widgets/chat_limit_sheet.dart';
import '../widgets/create_profile_gate.dart';
import '../widgets/app_images.dart';
import '../widgets/university_badge.dart';
import '../widgets/app_snacks.dart';
import '../widgets/upsell_sheet.dart';
import '../widgets/empty_state.dart';
import '../widgets/first_tips.dart';
import '../widgets/load_states.dart';
import '../widgets/report_sheet.dart';
import '../widgets/tab_bar_inset.dart';

/// Discovery deck tab of the home shell.
class DiscoveryScreen extends StatefulWidget {
  const DiscoveryScreen({super.key});

  @override
  State<DiscoveryScreen> createState() => _DiscoveryScreenState();
}

class _DiscoveryScreenState extends State<DiscoveryScreen> {
  final PageController _pageController = PageController();

  /// Profiles opened in full from this deck. The heart sends to these straight
  /// away; for the rest it first asks whether to look at the whole profile.
  final Set<String> _opened = <String>{};

  /// What the first tips point at, on the card in view.
  final GlobalKey _tipView = GlobalKey();
  final GlobalKey _tipHeart = GlobalKey();
  final GlobalKey _tipPass = GlobalKey();
  int _page = 0;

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
    } else if (store.chatLimitReached) {
      unawaited(showChatLimitSheet(context));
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

  void _openProfile(MatchProfile profile) {
    setState(() => _opened.add(profile.id));
    context.push(AppRoutes.matchDetail(profile.id));
  }

  /// The small heart on the card. A proposal is a big step, so if they have
  /// not opened the whole profile yet, offer that first.
  Future<void> _heartProposal(MatchProfile profile, int index) async {
    final AppStore store = context.read<AppStore>();
    if (store.isExplorer || _opened.contains(profile.id)) {
      _sendProposal(profile, index);
      return;
    }
    final String? choice = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.white,
      showDragHandle: true,
      isScrollControlled: true,
      // Over the tab bar too, so nothing else can be tapped meanwhile.
      useRootNavigator: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (BuildContext ctx) => _LookFirstSheet(profile: profile),
    );
    if (!mounted) return;
    if (choice == 'view') _openProfile(profile);
    if (choice == 'send') _sendProposal(profile, index);
  }

  void _sendProposal(MatchProfile profile, int index) {
    final AppStore store = context.read<AppStore>();
    if (store.isExplorer) {
      _gate(trArgs('Make your profile to send {name} a proposal. We will remind you once it is live.',
          <String, Object>{'name': profile.firstName}), profile);
      return;
    }
    final bool ok = store.sendProposal(profile.id);
    if (!ok && store.chatLimitReached) {
      unawaited(showChatLimitSheet(context));
      return;
    }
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

    return TipHost(
      page: AppTips.today,
      // Before a profile is live these buttons only ask to make one.
      ready: !explorer && _page < profiles.length,
      tips: <Tip>[
        Tip(
          target: _tipView,
          title: tr('View profile'),
          text: tr('Read everything first. Once they accept your proposal, you can ask for their number there.'),
        ),
        Tip(
          target: _tipHeart,
          title: tr('Send proposal'),
          text: tr('Tells them you are interested. If they accept, a chat opens.'),
        ),
        Tip(
          target: _tipPass,
          title: tr('Not for me'),
          text: tr('Hides this profile and shows the next one. They are not told.'),
        ),
      ],
      child: Scaffold(
      backgroundColor: AppTheme.paper,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            _TodayHeader(
              firstName: firstName,
              activeFilters: store.filters.activeCount,
              premium: store.isPremium,
              unread: store.unreadNotificationCount,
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
                // Messages stop above the frosted tab bar. The deck runs on
                // under it: each card ends above the bar, and the next one
                // shows below.
                padding: EdgeInsets.only(bottom: profiles.isEmpty ? tabBarInset(context) : 0),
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
                  : LayoutBuilder(
                      builder: (BuildContext context, BoxConstraints box) {
return RefreshIndicator(
                      color: AppTheme.brand,
                      // Pulling down on the first card refreshes, as in a feed.
                      onRefresh: _pullToRefresh,
                      child: PageView.builder(
                        key: const Key('discovery_deck'),
                        controller: _pageController,
                        // One profile fills the page; swipe up for the next.
                        padEnds: false,
                        scrollDirection: Axis.vertical,
                        // Always scrollable, so a single card can still be pulled.
                        physics: const PageScrollPhysics(
                          parent: AlwaysScrollableScrollPhysics(),
                        ),
                        itemCount: profiles.length + (hasEndCard ? 1 : 0),
                        onPageChanged: (int index) {
                          HapticFeedback.selectionClick();
                          setState(() {
                            _hasSwiped = true;
                            _page = index;
                          });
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
                            tips: index == _page ? (view: _tipView, heart: _tipHeart, pass: _tipPass) : null,
                            showSwipeHint:
                                index == 0 &&
                                !_hasSwiped &&
                                (profiles.length > 1 || hasEndCard),
                            onPass: () =>
                                _markIncompatible(profiles[index], index),
                            onProposal: () =>
                                _heartProposal(profiles[index], index),
                            onSave: explorer
                                ? () => _gate(tr('Make your profile to save profiles.'))
                                : () => store.setBookmark(
                                      profiles[index].id,
                                      saved: !store.isBookmarked(profiles[index].id),
                                    ),
                            onOpen: () => explorer
                                ? _gate(trArgs('Make your profile to see all about {name}, and their photos.',
                                    <String, Object>{'name': profiles[index].firstName}))
                                : _openProfile(profiles[index]),
                          );
                        },
                      ),
                        );
                      },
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

/// Greeting, the serif page title, and round buttons for membership (free
/// members), search, filters and notifications.
class _TodayHeader extends StatelessWidget {
  const _TodayHeader({
    required this.firstName,
    required this.activeFilters,
    required this.premium,
    required this.unread,
    this.gate,
  });

  final String firstName;
  final int activeFilters;
  final bool premium;

  /// Notifications not read yet, shown on the bell.
  final int unread;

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
            key: const Key('discovery_open_filters'),
            tooltip: tr('Search & Filters'),
            icon: Icons.tune_rounded,
            badge: activeFilters,
            onTap: () => gate != null
                ? gate!(tr('Make your profile to choose who you are introduced to.'))
                : context.push(AppRoutes.filters),
          ),
          // Top right, the one place in the app for notifications.
          _RoundButton(
            key: const Key('today_notifications'),
            tooltip: tr('Notifications'),
            icon: Icons.notifications_none_rounded,
            badge: unread,
            onTap: () => AppNav.pushOnce(GoRouter.of(context), AppRoutes.notifications),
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
                child: Container(
                  width: 9,
                  height: 9,
                  decoration: BoxDecoration(
                    color: i < left ? AppTheme.rose : AppTheme.slate300,
                    shape: BoxShape.circle,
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
                child: Container(
                  decoration: BoxDecoration(
                    color: AppTheme.slate100,
                    borderRadius: BorderRadius.circular(22),
                  ),
                ),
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
            const IconTile(Icons.lock_outline_rounded, size: 72, dark: true),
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

/// One introduction, filling the page: a large photo with the university seal
/// and what our team checked, then a details sheet with the fit ring, the main
/// facts and the choices: save, not for me, or send a proposal.
class _IntroCard extends StatelessWidget {
  const _IntroCard({
    required this.profile,
    required this.onPass,
    required this.onProposal,
    required this.onOpen,
    required this.onSave,
    this.showSwipeHint = false,
    this.locked = false,
    this.tips,
  });

  final MatchProfile profile;
  final bool showSwipeHint;

  /// Marks the buttons the first tips point at. Only on the card in view.
  final ({GlobalKey view, GlobalKey heart, GlobalKey pass})? tips;

  /// Looking around before a profile: photos stay locked.
  final bool locked;
  final VoidCallback onPass;
  final VoidCallback onProposal;
  final VoidCallback onOpen;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) {
    final AppStore store = context.watch<AppStore>();
    final bool saved = store.isBookmarked(profile.id);
    final String studied = profile.university.isNotEmpty ? profile.university : profile.education;
    final bool idChecked = profile.verifiedDocs.contains('name-proof') || profile.isVerified;
    final bool hidden = profile.photosHidden || profile.imageUrl.trim().isEmpty;
    final String? active = profile.activeNow
        ? tr('Active now')
        : profile.activeDaysAgo == null
        ? null
        : profile.activeDaysAgo == 0
            ? tr('Active today')
            : trArgs('Active {count}d ago', <String, Object>{'count': profile.activeDaysAgo!});
    final String readiness = profile.marriageReadiness.replaceFirst('Ready ', '').trim();
    final List<(IconData, String)> lines = <(IconData, String)>[
      if (profile.profession.isNotEmpty) (Icons.work_outline_rounded, profile.profession),
      if (studied.isNotEmpty) (Icons.school_outlined, studied),
      if (profile.location.isNotEmpty) (Icons.place_outlined, profile.location),
    ];
    final List<(IconData, String)> chips = <(IconData, String)>[
      if (profile.height.isNotEmpty) (Icons.person_outline_rounded, profile.height.split(' ').first),
      if (profile.maritalStatus.isNotEmpty) (Icons.diamond_outlined, tr(profile.maritalStatus)),
      if (profile.sect.isNotEmpty) (Icons.mosque_outlined, tr(profile.sect)),
    ];
    final double text = MediaQuery.textScalerOf(context).scale(1);

    Widget photo() => ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: Stack(
            fit: StackFit.expand,
            children: <Widget>[
              if (hidden)
                _HiddenPhoto(name: profile.name, locked: locked)
              else
                // Faces sit in the upper part of most portraits.
                AppNetworkImage(url: profile.imageUrl, alignment: const Alignment(0, -0.3)),
              // A light shade at the top keeps the badges readable on any photo.
              const Positioned(
                left: 0,
                right: 0,
                top: 0,
                height: 110,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: <Color>[Color(0x590B2E04), Color(0x000B2E04)],
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 12,
                top: 12,
                // Leaves room for Live, Verified and the menu on the right.
                right: 12 + 42 + (idChecked ? 92 : 0) + (profile.activeNow ? 66 : 0),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    UniversityBadge(university: profile.university, size: 44),
                    if (University.find(profile.university) != null) const SizedBox(width: 8),
                    Expanded(
                      child: Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: <Widget>[
                          if (profile.isProfileOfDay)
                            const _PhotoTag(
                              key: Key('profile_of_day_tag'),
                              icon: Icons.star_rounded,
                              label: 'Profile of the day',
                              gold: true,
                            ),
                          if (profile.isPremium)
                            _PhotoTag(
                              key: Key('premium_tag_${profile.id}'),
                              icon: Icons.workspace_premium_rounded,
                              label: 'Premium',
                              gold: true,
                            ),
                          if (profile.photosMasked)
                            _GlassPill(
                              key: Key('masked_tag_${profile.id}'),
                              icon: Icons.blur_on_rounded,
                              label: tr('Photo masked'),
                            ),
                          if (profile.isWaliVerified) _GlassPill(icon: Icons.shield_outlined, label: tr('Wali verified')),
                          if (profile.isNew && !profile.isProfileOfDay)
                            _PhotoTag(icon: Icons.auto_awesome_rounded, label: tr('New'), gold: true),
                          if (!profile.isSelfManaged)
                            _GlassPill(icon: Icons.family_restroom_rounded, label: tr('Family-run profile')),
                          if (profile.isNearFit)
                            _GlassPill(
                              key: Key('near_fit_${profile.id}'),
                              icon: Icons.tune_rounded,
                              label: tr('A little outside your preferences'),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Positioned(
                right: 10,
                top: 10,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    if (profile.activeNow) ...<Widget>[const _LivePill(), const SizedBox(width: 6)],
                    if (idChecked) ...<Widget>[
                      _GlassPill(
                        key: const Key('discovery_verified'),
                        icon: Icons.verified_rounded,
                        label: tr('Verified'),
                        iconColor: AppTheme.moonlight,
                      ),
                      const SizedBox(width: 6),
                    ],
                    _CardMenu(
                      onOpen: onOpen,
                      onReport: () => showReportSheet(context, context.read<AppStore>(), profile.id),
                    ),
                  ],
                ),
              ),
              if (showSwipeHint)
                const Positioned(left: 0, right: 0, bottom: 36, child: Center(child: _SwipeHint())),
            ],
          ),
        );

    return Padding(
      // The card fills the page; the tab bar floats over the space below it.
      padding: EdgeInsets.fromLTRB(12, 0, 12, tabBarInset(context) + 8),
      child: Material(
        key: Key('discovery_card_${profile.id}'),
        color: Colors.white,
        elevation: 2,
        shadowColor: AppTheme.night.withValues(alpha: 0.25),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(30),
          side: BorderSide(color: AppTheme.goldAccent.withValues(alpha: 0.35)),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: const Key('discovery_view_profile'),
          onTap: onOpen,
          child: LayoutBuilder(
            builder: (BuildContext context, BoxConstraints box) {
              // The details keep their natural height and the photo takes the
              // rest. On a small screen, or with large text, details give way
              // before the photo gets too small: the marriage line first, then
              // the chips, then a line at a time. The full profile has them all.
              int shown = lines.length;
              bool withChips = chips.isNotEmpty;
              bool withReady = readiness.isNotEmpty;
              double details() =>
                  16 + 84 * text.clamp(1.0, 1.4) + 18 +
                  shown * 27 * text +
                  (withChips ? 3 + 36 * text : 0) +
                  (withReady ? 12 + 40 * text : 0) +
                  14 + 56 + 14 + 8;
              const double smallest = 170;
              while (box.maxHeight - details() + 26 - 8 < smallest) {
                if (withReady) {
                  withReady = false;
                } else if (withChips) {
                  withChips = false;
                } else if (shown > 1) {
                  shown--;
                } else {
                  break;
                }
              }
              return Column(
                children: <Widget>[
                  // The photo runs on under the top of the details sheet.
                  Expanded(
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: <Widget>[Positioned(left: 8, top: 8, right: 8, bottom: -26, child: photo())],
                    ),
                  ),
                  Container(
                    margin: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                    decoration: BoxDecoration(
                      color: AppTheme.paper,
                      borderRadius: BorderRadius.circular(26),
                      border: Border.all(color: Colors.white, width: 1.5),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(18, 16, 16, 14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    // First name, as on a card; the age always shows.
                                    Row(
                                      children: <Widget>[
                                        Flexible(
                                          child: Text(
                                            profile.firstName,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: AppTheme.serif(29, color: AppTheme.ink, height: 1.1),
                                          ),
                                        ),
                                        Text(
                                          ', ${profile.age}',
                                          style: AppTheme.serif(29, color: AppTheme.ink, height: 1.1),
                                        ),
                                      ],
                                    ),
                                    if (active != null) ...<Widget>[
                                      const SizedBox(height: 6),
                                      Row(
                                        children: <Widget>[
                                          Container(
                                            width: 8,
                                            height: 8,
                                            decoration: const BoxDecoration(
                                              color: AppTheme.goldAccent,
                                              shape: BoxShape.circle,
                                            ),
                                          ),
                                          const SizedBox(width: 6),
                                          Flexible(
                                            child: Text(
                                              active,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: AppTheme.ts(13.5, FontWeight.w500, color: AppTheme.slate500),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              if (profile.matchPercent > 0) _FitRing(percent: profile.matchPercent),
                            ],
                          ),
                          const Divider(height: 18, color: AppTheme.slate200),
                          for (final (IconData icon, String label) in lines.take(shown))
                            Padding(
                              padding: const EdgeInsets.only(bottom: 5),
                              child: Row(
                                children: <Widget>[
                                  Icon(icon, size: 20, color: AppTheme.slate700),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Text(
                                      label,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTheme.ts(15, FontWeight.w500, color: AppTheme.ink),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          if (withChips) ...<Widget>[
                            const SizedBox(height: 3),
                            // One row; a chip that does not fit fades out at the edge.
                            ShaderMask(
                              blendMode: BlendMode.dstIn,
                              shaderCallback: (Rect r) => const LinearGradient(
                                colors: <Color>[Colors.black, Colors.black, Colors.transparent],
                                stops: <double>[0, 0.9, 1],
                              ).createShader(r),
                              child: SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                physics: const NeverScrollableScrollPhysics(),
                                child: Row(
                                  children: <Widget>[
                                    for (final (IconData icon, String label) in chips)
                                      _FactChip(icon: icon, label: label),
                                  ],
                                ),
                              ),
                            ),
                          ],
                          if (withReady) ...<Widget>[
                            const SizedBox(height: 12),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                              decoration: BoxDecoration(
                                color: AppTheme.brandSoft,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Row(
                                children: <Widget>[
                                  const Icon(Icons.calendar_month_outlined, size: 20, color: AppTheme.brand),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      // "Ready within 6 months" reads best as a sentence; other
                                      // answers ("Just exploring") are shown as they are.
                                      profile.marriageReadiness.startsWith('Ready within')
                                          ? trArgs('Hoping to marry {when}', <String, Object>{'when': readiness.toLowerCase()})
                                          : tr(profile.marriageReadiness.trim()),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTheme.ts(14, FontWeight.w600, color: AppTheme.night),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                          const SizedBox(height: 14),
                          Row(
                            children: <Widget>[
                              _RoundAction(
                                key: Key('discovery_save_${profile.id}'),
                                tooltip: saved ? tr('Saved') : tr('Save'),
                                icon: saved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
                                color: AppTheme.ink,
                                background: Colors.white,
                                onTap: onSave,
                              ),
                              const SizedBox(width: 8),
                              KeyedSubtree(
                                key: tips?.pass,
                                child: _RoundAction(
                                  key: Key('discovery_pass_${profile.id}'),
                                  tooltip: tr('Not for me'),
                                  icon: Icons.close_rounded,
                                  color: AppTheme.danger,
                                  background: AppTheme.dangerBg,
                                  onTap: onPass,
                                ),
                              ),
                              const SizedBox(width: 8),
                              KeyedSubtree(
                                key: tips?.heart,
                                child: _RoundAction(
                                  key: Key('discovery_intro_${profile.id}'),
                                  tooltip: tr('Send proposal'),
                                  icon: Icons.favorite_rounded,
                                  color: AppTheme.brand,
                                  background: AppTheme.brandSoft,
                                  onTap: onProposal,
                                ),
                              ),
                              const SizedBox(width: 10),
                              // As wide as its words, at the end of the row.
                              Expanded(
                                child: Align(
                                  alignment: Alignment.centerRight,
                                  child: KeyedSubtree(
                                  key: tips?.view,
                                  child: FilledButton.icon(
                                    key: Key('card_view_${profile.id}'),
                                    style: FilledButton.styleFrom(
                                      minimumSize: const Size(0, 52),
                                      padding: const EdgeInsets.symmetric(horizontal: 20),
                                      backgroundColor: AppTheme.brand,
                                      foregroundColor: Colors.white,
                                      shape: const StadiumBorder(),
                                      elevation: 3,
                                      shadowColor: AppTheme.brand.withValues(alpha: 0.4),
                                      textStyle: AppTheme.ts(15, FontWeight.w700),
                                    ),
                                    onPressed: onOpen,
                                    icon: const Icon(Icons.person_search_rounded, size: 19),
                                    label: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Text(tr('View profile'), maxLines: 1),
                                    ),
                                  ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

}

/// Asked when the heart is tapped before the whole profile has been opened.
/// Pops 'view', 'send' or nothing.
class _LookFirstSheet extends StatelessWidget {
  const _LookFirstSheet({required this.profile});

  final MatchProfile profile;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        key: const Key('look_first_sheet'),
        padding: const EdgeInsets.fromLTRB(22, 0, 22, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Container(
              width: 64,
              height: 64,
              decoration: const BoxDecoration(color: AppTheme.brandSoft, shape: BoxShape.circle),
              child: const Icon(Icons.person_search_rounded, color: AppTheme.brand, size: 32),
            ),
            const SizedBox(height: 14),
            Text(
              tr('You have not seen the whole profile'),
              textAlign: TextAlign.center,
              style: AppTheme.serif(22, color: AppTheme.night),
            ),
            const SizedBox(height: 8),
            Text(
              trArgs('Look at {name}\'s family, deen and photos first? A proposal means more when you know them.',
                  <String, Object>{'name': profile.firstName}),
              textAlign: TextAlign.center,
              style: AppTheme.ts(14, FontWeight.w500, color: AppTheme.slate600),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                key: const Key('look_first_view'),
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 54),
                  backgroundColor: AppTheme.brand,
                  foregroundColor: Colors.white,
                  shape: const StadiumBorder(),
                  textStyle: AppTheme.ts(16, FontWeight.w700),
                ),
                onPressed: () => Navigator.of(context).pop('view'),
                icon: const Icon(Icons.person_search_rounded, size: 20),
                label: Text(tr('View profile')),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: TextButton.icon(
                key: const Key('look_first_send'),
                style: TextButton.styleFrom(
                  minimumSize: const Size(0, 48),
                  foregroundColor: AppTheme.slate700,
                  textStyle: AppTheme.ts(15, FontWeight.w700),
                ),
                onPressed: () => Navigator.of(context).pop('send'),
                icon: const Icon(Icons.favorite_border_rounded, size: 18),
                label: Text(tr('Send anyway')),
              ),
            ),
          ],
        ),
      ),
    );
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
      // The bottom of the photo sits under the details sheet.
      child: Padding(
        padding: const EdgeInsets.only(bottom: 26),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Text(
              name.isEmpty ? '?' : name.characters.first.toUpperCase(),
              style: AppTheme.serif(60, color: AppTheme.gold),
            ),
            const SizedBox(height: 8),
            _GlassPill(
              icon: Icons.lock_outline_rounded,
              label: locked ? tr('Make your profile to see photos') : tr('Photos shown after you match'),
              large: true,
            ),
          ],
        ),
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

/// A see-through pill over the photo: white text on a soft dark glass.
class _GlassPill extends StatelessWidget {
  const _GlassPill({super.key, required this.icon, required this.label, this.large = false, this.iconColor});

  final IconData icon;
  final String label;
  final bool large;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: large ? 16 : 10, vertical: large ? 9 : 6),
      decoration: BoxDecoration(
        color: AppTheme.night.withValues(alpha: 0.42),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: Colors.white.withValues(alpha: 0.55), width: 1.2),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: large ? 18 : 15, color: iconColor ?? Colors.white),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTheme.ts(large ? 13.5 : 12, FontWeight.w700, color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }
}

/// Using the app right now: a bright dot and "Live", on the same glass.
class _LivePill extends StatelessWidget {
  const _LivePill();

  static const Color _dot = Color(0xFF7DE85A);

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('discovery_live'),
      padding: const EdgeInsets.fromLTRB(9, 6, 10, 6),
      decoration: BoxDecoration(
        color: AppTheme.night.withValues(alpha: 0.42),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: Colors.white.withValues(alpha: 0.55), width: 1.2),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: _dot,
              shape: BoxShape.circle,
              boxShadow: <BoxShadow>[BoxShadow(color: _dot.withValues(alpha: 0.8), blurRadius: 6)],
            ),
          ),
          const SizedBox(width: 6),
          Text(tr('Live'), style: AppTheme.ts(12, FontWeight.w700, color: Colors.white)),
        ],
      ),
    );
  }
}

/// The round menu at the photo's corner: the full profile, or a report.
class _CardMenu extends StatelessWidget {
  const _CardMenu({required this.onOpen, required this.onReport});

  final VoidCallback onOpen;
  final VoidCallback onReport;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<String>(
      key: const Key('discovery_more'),
      tooltip: tr('More'),
      color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      onSelected: (String v) => v == 'report' ? onReport() : onOpen(),
      itemBuilder: (_) => <PopupMenuEntry<String>>[
        PopupMenuItem<String>(value: 'open', child: Text(tr('View full profile'))),
        PopupMenuItem<String>(value: 'report', child: Text(tr('Report'))),
      ],
      child: Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          color: AppTheme.night.withValues(alpha: 0.42),
          shape: BoxShape.circle,
        ),
        child: const Icon(Icons.more_vert_rounded, color: Colors.white, size: 22),
      ),
    );
  }
}

/// How well the profile fits the member's preferences, as a ring.
class _FitRing extends StatelessWidget {
  const _FitRing({required this.percent});

  final int percent;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 10),
      child: Column(
        children: <Widget>[
          SizedBox(
            width: 58,
            height: 58,
            child: Stack(
              fit: StackFit.expand,
              children: <Widget>[
                CircularProgressIndicator(
                  value: (percent / 100).clamp(0.0, 1.0),
                  strokeWidth: 5,
                  strokeCap: StrokeCap.round,
                  backgroundColor: AppTheme.brandSoft,
                  color: AppTheme.brand,
                ),
                Center(
                  child: Text(
                    '$percent%',
                    textScaler: TextScaler.noScaling,
                    style: AppTheme.ts(15, FontWeight.w800, color: AppTheme.ink),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 5),
          Text(tr('Profile fit'), style: AppTheme.ts(12, FontWeight.w700, color: AppTheme.ink)),
        ],
      ),
    );
  }
}

/// A short fact in an outlined pill: height, marital status, sect.
class _FactChip extends StatelessWidget {
  const _FactChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(right: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.slate300),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 16, color: AppTheme.slate600),
          const SizedBox(width: 6),
          Text(label, style: AppTheme.ts(13.5, FontWeight.w700, color: AppTheme.ink)),
        ],
      ),
    );
  }
}

/// A round button beside Send proposal: save, or not for me.
class _RoundAction extends StatelessWidget {
  const _RoundAction({
    super.key,
    required this.tooltip,
    required this.icon,
    required this.color,
    required this.background,
    required this.onTap,
  });

  final String tooltip;
  final IconData icon;
  final Color color;
  final Color background;
  final VoidCallback onTap;

  /// Small enough that four fit in a row with "View profile" readable.
  static const double size = 52;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: background,
        shape: const CircleBorder(),
        elevation: 2,
        shadowColor: AppTheme.night.withValues(alpha: 0.2),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(width: size, height: size, child: Icon(icon, color: color, size: size * 0.46)),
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
