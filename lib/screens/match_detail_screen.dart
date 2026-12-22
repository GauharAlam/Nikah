// Match detail — profile sheet: photo carousel with quote
// overlay, "Your next step" actions, then the biodata.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../app_router.dart';
import '../config/app_config.dart';
import '../data/backend.dart';
import '../l10n/app_strings.dart';
import '../models/match_profile.dart';
import '../providers/app_store.dart';
import '../theme/app_theme.dart';
import '../widgets/university_badge.dart';
import '../widgets/app_banners.dart';
import '../widgets/app_buttons.dart';
import '../widgets/app_card.dart';
import '../widgets/app_images.dart';
import '../widgets/app_snacks.dart';
import '../widgets/arch.dart';
import '../widgets/chat_limit_sheet.dart';
import '../widgets/personality_fit.dart';
import '../widgets/premium_badge.dart';
import '../widgets/upsell_sheet.dart';
import '../widgets/report_sheet.dart';

/// Local shorthand for theme text styles inside this screen.
TextStyle _t(double size, FontWeight weight, Color color) =>
    AppTheme.ts(size, weight, color: color);

/// Full biodata screen for one suitor, opened from deck, hub or proposals.
class MatchDetailScreen extends StatefulWidget {
  const MatchDetailScreen({super.key, required this.matchId});

  final String matchId;

  @override
  State<MatchDetailScreen> createState() => _MatchDetailScreenState();
}

class _MatchDetailScreenState extends State<MatchDetailScreen> {
  final PageController _photoController = PageController();
  int _photoIndex = 0;
  bool _savingBookmark = false;

  // Section tabs: tapping one scrolls to its section; scrolling lights the tab.
  static const double _tabsHeight = 56;
  final ScrollController _scroll = ScrollController();
  final ScrollController _tabScroll = ScrollController();
  final Map<String, GlobalKey> _sectionKeys = <String, GlobalKey>{};
  final Map<String, GlobalKey> _tabKeys = <String, GlobalKey>{};
  List<String> _sectionOrder = const <String>[];
  String? _activeSection;
  bool _jumping = false;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_trackSection);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final AppStore store = context.read<AppStore>();
      unawaited(store.loadFullProfile(widget.matchId));
      // Opening a full profile is a visit, unless the member browses privately.
      store.recordVisit(widget.matchId);
    });
  }

  @override
  void dispose() {
    _photoController.dispose();
    _scroll.dispose();
    _tabScroll.dispose();
    super.dispose();
  }

  /// The scroll offset that puts section [id] just under the pinned tabs.
  /// The viewport already leaves room for the pinned tabs.
  double? _offsetOf(String id) {
    final RenderObject? box = _sectionKeys[id]?.currentContext?.findRenderObject();
    if (box == null || !box.attached) return null;
    return RenderAbstractViewport.of(box).getOffsetToReveal(box, 0).offset;
  }

  Future<void> _jumpTo(String id) async {
    final double? target = _offsetOf(id);
    if (target == null || !_scroll.hasClients) return;
    _setActive(id);
    _jumping = true;
    await _scroll.animateTo(
      target.clamp(0.0, _scroll.position.maxScrollExtent),
      duration: const Duration(milliseconds: 380),
      curve: Curves.easeOutCubic,
    );
    _jumping = false;
  }

  void _trackSection() {
    if (_jumping || _sectionOrder.isEmpty) return;
    String current = _sectionOrder.first;
    if (_scroll.offset >= _scroll.position.maxScrollExtent - 4) {
      current = _sectionOrder.last;
    } else {
      for (final String id in _sectionOrder) {
        final double? at = _offsetOf(id);
        if (at != null && at <= _scroll.offset + 12) current = id;
      }
    }
    _setActive(current);
  }

  void _setActive(String id) {
    if (id == _activeSection) return;
    setState(() => _activeSection = id);
    // Keep the lit tab in view in the tab row. Only the row moves: revealing
    // it through every scrollable would pull the page back up as well.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final RenderObject? tab = _tabKeys[id]?.currentContext?.findRenderObject();
      if (tab == null || !tab.attached || !_tabScroll.hasClients) return;
      final double target = RenderAbstractViewport.of(tab).getOffsetToReveal(tab, 0.5).offset;
      unawaited(_tabScroll.animateTo(
        target.clamp(0.0, _tabScroll.position.maxScrollExtent),
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      ));
    });
  }

  void _openPhoto(MatchProfile match, String url) {
    context.push(
      '${AppRoutes.photo(match.id)}'
      '?url=${Uri.encodeComponent(url)}'
      '&name=${Uri.encodeComponent(match.firstName)}',
    );
  }

  /// The icon follows the server, so a refused save never looks saved.
  Future<void> _toggleBookmark(MatchProfile match) async {
    final AppStore store = context.read<AppStore>();
    final bool saved = !store.isBookmarked(match.id);
    setState(() => _savingBookmark = true);
    try {
      await store.setBookmark(match.id, saved: saved);
      if (mounted) {
        showAppSnack(
          context,
          saved ? 'Saved.' : 'Removed from saved profiles.',
          icon: saved ? Icons.bookmark_added_rounded : Icons.bookmark_remove_rounded,
        );
      }
    } on BackendException catch (e) {
      if (mounted) showAppSnack(context, e.message);
    } finally {
      if (mounted) setState(() => _savingBookmark = false);
    }
  }

  void _sendProposal(MatchProfile match) {
    final AppStore store = context.read<AppStore>();
    final bool ok = store.sendProposal(match.id);
    if (!ok && store.chatLimitReached) {
      unawaited(showChatLimitSheet(context));
      return;
    }
    if (ok) {
      showWaliSnack(
        context,
        AppConfig.guardianFeatures ? 'Proposal sent to ${match.waliName}' : 'Your proposal has been sent.',
      );
    } else {
      unawaited(showUpsellSheet(
        context,
        context.read<AppStore>().pendingLimitReached
            ? UpsellReason.pendingLimit
            : UpsellReason.dailyProposals,
      ));
    }
  }

  Future<void> _shareToCircle(MatchProfile match) async {
    try {
      await context.read<AppStore>().shareWithFamily(match.id);
      if (mounted) showSuccessSnack(context, tr('Shared with your Family Circle.'));
    } on BackendException catch (e) {
      if (mounted) showAppSnack(context, e.message);
    }
  }

  /// A short summary with no photo or contact, for the member's own family.
  void _shareWithFamily(MatchProfile match) {
    if (!match.allowFamilyShare) {
      showAppSnack(context, 'This member has turned off sharing.');
      return;
    }
    final String summary = <String>[
      '${match.firstName}, ${match.age}',
      if (match.education.isNotEmpty) match.education,
      if (match.university.isNotEmpty) match.university,
      if (match.profession.isNotEmpty) match.profession,
      if (match.location.isNotEmpty) match.location,
      if (match.maritalStatus.isNotEmpty) match.maritalStatus,
      '',
      // Opens the profile in the app, or offers the download. The page itself shows nothing about them.
      trArgs('See their profile on Nikah: {link}', <String, Object>{'link': '${AppConfig.shareSite}/p/${match.id}'}),
    ].join('\n');
    unawaited(SharePlus.instance.share(ShareParams(text: summary)));
  }


  Future<void> _showSafetyMenu(MatchProfile match) async {
    final String? action = await showModalBottomSheet<String>(
      context: context,
      builder: (BuildContext ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            ListTile(
              key: const Key('detail_report'),
              leading: const Icon(Icons.flag_outlined),
              title: Text(trArgs('Report {name}', <String, Object>{'name': match.firstName})),
              onTap: () => Navigator.of(ctx).pop('report'),
            ),
            ListTile(
              key: const Key('detail_block'),
              leading: const Icon(Icons.block_rounded),
              title: Text(trArgs('Block {name}', <String, Object>{'name': match.firstName})),
              onTap: () => Navigator.of(ctx).pop('block'),
            ),
          ],
        ),
      ),
    );
    if (!mounted) return;
    if (action == 'report') await _report(match);
    if (action == 'block') await _block(match);
  }

  Future<void> _report(MatchProfile match) =>
      showReportSheet(context, context.read<AppStore>(), match.id);

  Future<void> _block(MatchProfile match) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: Text(trArgs('Block {name}?', <String, Object>{'name': match.firstName})),
        content: Text(
          tr('You will stop seeing each other in discovery, proposals, matches '
          'and messages. Any pending requests between you are closed.'),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(tr('Cancel')),
          ),
          TextButton(
            key: const Key('detail_block_confirm'),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(tr('Block')),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await context.read<AppStore>().blockProfile(match.id);
    } on BackendException catch (e) {
      if (mounted) showAppSnack(context, e.message);
      return;
    }
    if (!mounted) return;
    context.go(AppRoutes.homeDiscovery);
  }

  void _requestContact(MatchProfile match) {
    final bool ok = context.read<AppStore>().requestContact(match.id);
    if (ok) {
      showWaliSnack(
        context,
        tr('Contact request sent · 1 gold credit used'),
      );
    } else {
      unawaited(showUpsellSheet(context, UpsellReason.contactCredits));
    }
  }

  void _markIncompatible(MatchProfile match) {
    context.read<AppStore>().markIncompatible(match.id);
    showAppSnack(
      context,
      trArgs('{name} hidden from your deck.', <String, Object>{'name': match.firstName}),
      icon: Icons.do_not_disturb_on_outlined,
    );
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.homeDiscovery);
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppStore store = context.watch<AppStore>();
    final MatchProfile match = store.profileById(widget.matchId);
    final bool shared = store.isContactShared(match.id);
    final bool approved = store.isApproved(match.id);
    final bool requested = store.contactRequested(match.id);
    final bool proposed = store.hasProposed(match.id);
    final bool incoming = store.incomingProposal(match.id)?.isPending ?? false;
    final bool waiting = store.isWaitingForTheirRoom(match.id) || store.chatWaitUntil(match.id) != null;
    final bool fresh = !incoming && !shared && !approved && !requested && !proposed && !waiting;

    return Scaffold(
      backgroundColor: AppTheme.paper,
      // Read the profile first; the proposal waits at the bottom the whole way.
      bottomNavigationBar: fresh ? _ProposalBar(store: store, onSend: () => _sendProposal(match)) : null,
      appBar: AppBar(
        centerTitle: true,
        leading: IconButton(
          key: const Key('detail_back'),
          tooltip: tr('Back'),
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go(AppRoutes.homeDiscovery);
            }
          },
          icon: const Icon(Icons.arrow_back_rounded),
        ),
        title: Text(tr('Profile')),
        actions: <Widget>[
          IconButton(
            tooltip: tr('Share profile'),
            onPressed: () => _shareWithFamily(match),
            icon: const Icon(Icons.ios_share_rounded, size: 21),
          ),
          IconButton(
            key: const Key('share_family_circle'),
            tooltip: tr('Share with Family Circle'),
            onPressed: () => _shareToCircle(match),
            icon: const Icon(Icons.groups_outlined, size: 21),
          ),
          IconButton(
            key: const Key('detail_more'),
            tooltip: tr('More options'),
            onPressed: () => _showSafetyMenu(match),
            icon: const Icon(Icons.more_vert_rounded, size: 21),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: _buildBody(
        match,
        store: store,
        shared: shared,
        approved: approved,
        requested: requested,
        proposed: proposed,
        incoming: incoming,
        fresh: fresh,
      ),
    );
  }

  Widget _buildBody(
    MatchProfile match, {
    required AppStore store,
    required bool shared,
    required bool approved,
    required bool requested,
    required bool proposed,
    required bool incoming,
    required bool fresh,
  }) {
    final List<_Section> sections = _sections(match, store: store);
    _sectionOrder = <String>[for (final _Section x in sections) x.id];
    final List<Widget> steps = <Widget>[
      Text(tr('Your next step'), style: AppTheme.serif(21, color: AppTheme.night)),
      const SizedBox(height: 12),
      ..._buildSteps(
        match,
        store: store,
        shared: shared,
        approved: approved,
        requested: requested,
        proposed: proposed,
        incoming: incoming,
      ),
    ];
    return CustomScrollView(
      controller: _scroll,
      slivers: <Widget>[
        SliverToBoxAdapter(child: _buildCarousel(match)),
        SliverToBoxAdapter(child: _buildHeader(match)),
        SliverPersistentHeader(
          pinned: true,
          delegate: _TabsHeader(
            height: _tabsHeight,
            child: _buildTabs(sections),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 26),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                // Something to do now (answer, chat) comes before the reading.
                if (!fresh) ...<Widget>[...steps, const SizedBox(height: 22)],
                if (shared) ...<Widget>[
                  _ContactCard(match: match),
                  const SizedBox(height: 18),
                ],
                if (match.photosHidden || match.photosMasked) ...<Widget>[
                  InfoBanner(
                    key: const Key('detail_masked_note'),
                    icon: Icons.blur_on_rounded,
                    variant: InfoVariant.info,
                    text: match.photosMasked
                        ? tr('This member masks their photos. They become clear after you match.')
                        : tr('This member shares photos after you match.'),
                  ),
                  const SizedBox(height: 14),
                ],
                for (final _Section section in sections) ...<Widget>[
                  _ProfileSection(
                    key: _sectionKeys.putIfAbsent(section.id, GlobalKey.new),
                    id: section.id,
                    title: section.title,
                    icon: section.icon,
                    trailing: section.trailing,
                    children: section.children,
                  ),
                  const SizedBox(height: 18),
                ],
                if (AppConfig.guardianFeatures) ...<Widget>[
                  _GuardianCard(match: match),
                  const SizedBox(height: 14),
                ],
                InfoBanner(
                  icon: shared
                      ? Icons.chat_bubble_outline_rounded
                      : Icons.privacy_tip_outlined,
                  variant: InfoVariant.info,
                  text: shared
                      ? tr('Contact details are visible to both of you. '
                            'Please involve your family and keep messages '
                            'respectful.')
                      : tr('Contact details stay private until both sides '
                            'agree.'),
                ),
                if (fresh) ...<Widget>[const SizedBox(height: 26), ...steps],
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTabs(List<_Section> sections) {
    final String active = _activeSection ?? (sections.isEmpty ? '' : sections.first.id);
    // Every tab is built, so the lit one can always be scrolled into view.
    return SingleChildScrollView(
      key: const Key('detail_tabs'),
      controller: _tabScroll,
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          for (final _Section section in sections) ...<Widget>[
            _SectionTab(
              key: _tabKeys.putIfAbsent(section.id, GlobalKey.new),
              id: section.id,
              label: section.tab,
              selected: section.id == active,
              onTap: () => _jumpTo(section.id),
            ),
            if (section != sections.last) const SizedBox(width: 8),
          ],
        ],
      ),
    );
  }

  /// "2", "None" or "5 or more", in the app's language. Empty when not given.
  static String _siblingCount(String value) => switch (value) {
        '' => '',
        '0' => tr('None'),
        _ => tr(value),
      };

  /// The profile, a section at a time. A section with nothing to show is left out.
  List<_Section> _sections(MatchProfile match, {required AppStore store}) {
    String v(String value) => value.trim().isEmpty ? '' : tr(value.trim());
    final String uni = match.university.trim();
    final bool uniRepeats = uni.isEmpty || match.education.contains(uni);
    final List<_Section> all = <_Section>[
      _Section(
        id: 'about',
        tab: tr('About'),
        title: tr('About'),
        icon: Icons.person_outline_rounded,
        children: <Widget>[
          // The quiz belongs to the chat, so the fit shows only once you are matched.
          if (match.personality != null && store.isApproved(match.id))
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: PersonalityFitCard(
                theirs: match.personality!,
                mine: store.personality,
                name: match.firstName,
                onTakeQuiz: () => context.push(AppRoutes.personality),
              ),
            ),
          if (match.aboutMe.isNotEmpty) _Paragraph(match.aboutMe),
          ..._facts(<(IconData, String, String)>[
            (Icons.cake_outlined, tr('Age'), match.age > 0 ? trArgs('{age} years', <String, Object>{'age': match.age}) : ''),
            (Icons.height_rounded, tr('Height'), match.height),
            (Icons.favorite_border_rounded, tr('Marital status'), v(match.maritalStatus)),
            (Icons.child_care_outlined, tr('Children'), v(match.children)),
            (Icons.home_outlined, tr('Permanent address'), match.location),
            (Icons.location_on_outlined, tr('Current address'), match.currentAddress),
            (Icons.public_rounded, tr('Country'), v(match.nationality)),
            (Icons.translate_rounded, tr('Language'), match.languages),
            (Icons.edit_note_rounded, tr('Profile made by'), match.isSelfManaged ? tr('Themselves') : tr('Their family')),
          ]),
        ],
      ),
      _Section(
        id: 'education',
        tab: tr('Education'),
        title: tr('Education & career'),
        icon: Icons.school_outlined,
        trailing: uni.isEmpty ? null : UniversityBadge(university: uni, size: 34),
        children: <Widget>[
          ..._facts(<(IconData, String, String)>[
            (Icons.school_outlined, tr('Qualification'), match.education),
            (Icons.workspace_premium_outlined, tr('Degree level'), v(match.degreeLevel)),
            (Icons.account_balance_outlined, tr('University'), uniRepeats ? '' : uni),
            (Icons.menu_book_outlined, tr('Studies'), v(match.educationStatus)),
            (Icons.event_outlined, tr('Graduation year'), match.graduationYear),
            (Icons.work_outline_rounded, tr('Profession'), match.profession),
            (Icons.category_outlined, tr('Field'), v(match.professionField)),
            (Icons.business_outlined, tr('Works at'), match.employer),
            (Icons.badge_outlined, tr('Work'), v(match.employmentStatus)),
          ]),
          if (match.careerDescription.isNotEmpty) _Paragraph(match.careerDescription, afterFacts: true),
        ],
      ),
      _Section(
        id: 'religion',
        tab: tr('Religion'),
        title: tr('Religion & deen'),
        icon: Icons.mosque_outlined,
        children: <Widget>[
          ..._facts(<(IconData, String, String)>[
            (Icons.mosque_outlined, tr('Sect'), v(match.sect)),
            (Icons.menu_book_outlined, tr('School of thought'), v(match.madhab)),
            (Icons.schedule_rounded, tr('Prayer'), v(match.prayer)),
            (Icons.groups_outlined, tr('Caste'), v(match.caste)),
          ]),
          if (match.faithTags.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[for (final String tag in match.faithTags) TagChip(tr(tag))],
              ),
            ),
          if (match.religiousPractices.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: _Practices(practices: match.religiousPractices),
            ),
        ],
      ),
      _Section(
        id: 'marriage',
        tab: tr('Marriage'),
        title: tr('Marriage plans'),
        icon: Icons.favorite_outline_rounded,
        children: _facts(<(IconData, String, String)>[
          (Icons.event_available_outlined, tr('Wants to marry'), v(match.marriageReadiness)),
          (Icons.luggage_outlined, tr('Relocation'), v(match.relocation)),
        ]),
      ),
      _Section(
        id: 'family',
        tab: tr('Family'),
        title: tr('Family'),
        icon: Icons.family_restroom_rounded,
        children: <Widget>[
          ..._facts(<(IconData, String, String)>[
            (Icons.home_outlined, tr('Family type'), v(match.familyType)),
            (Icons.history_edu_outlined, tr('Background'), v(match.familyBackground)),
            (Icons.volunteer_activism_outlined, tr('Values'), v(match.familyValues)),
            (Icons.home_work_outlined, tr('Family lives in'), match.familyLocation),
            (Icons.man_outlined, tr('Brothers'), _siblingCount(match.brothers)),
            (Icons.woman_outlined, tr('Sisters'), _siblingCount(match.sisters)),
            // Older profiles gave one answer for both.
            if (match.brothers.isEmpty && match.sisters.isEmpty)
              (Icons.people_outline_rounded, tr('Siblings'), match.siblings),
            if (AppConfig.guardianFeatures && match.waliName.isNotEmpty)
              (Icons.shield_outlined, tr('Wali'), '${match.waliName} · ${match.waliRelation}'),
          ]),
          if (!match.familyShared)
            _Note(
              key: const Key('family_after_match'),
              icon: Icons.lock_outline_rounded,
              text: tr('Family details are shared once you both match.'),
            ),
        ],
      ),
      _Section(
        id: 'interests',
        tab: tr('Interests'),
        title: tr('Interests and lifestyle'),
        icon: Icons.interests_outlined,
        children: <Widget>[
          if (match.hobbies.isNotEmpty)
            Wrap(
              key: const Key('profile_interests'),
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                for (final String hobby in match.hobbies) TagChip(tr(hobby), icon: Icons.interests_outlined, selected: true),
              ],
            ),
          if (match.hobbies.isNotEmpty && (match.smoking.isNotEmpty || match.fitness.isNotEmpty))
            const SizedBox(height: 12),
          ..._facts(<(IconData, String, String)>[
            (Icons.smoke_free_rounded, tr('Smoking'), v(match.smoking)),
            (Icons.fitness_center_rounded, tr('Fitness'), v(match.fitness)),
          ]),
        ],
      ),
      _Section(
        id: 'trust',
        tab: tr('Trust'),
        title: tr('Trust & safety'),
        icon: Icons.verified_user_outlined,
        children: <Widget>[
          _WhatWasChecked(match: match),
          ..._facts(<(IconData, String, String)>[
            (
              Icons.access_time_rounded,
              tr('Last active'),
              match.activeNow
                  ? tr('Active now')
                  : match.activeDaysAgo == null
                      ? ''
                      : match.activeDaysAgo == 0
                          ? tr('Active today')
                          : trArgs('Active {count}d ago', <String, Object>{'count': match.activeDaysAgo!}),
            ),
            (Icons.chat_bubble_outline_rounded, tr('Replies'), match.replyRate > 0 ? trArgs('{rate}% of the time', <String, Object>{'rate': match.replyRate}) : ''),
          ]),
        ],
      ),
    ];
    return <_Section>[for (final _Section x in all) if (x.children.isNotEmpty) x];
  }

  /// Icon, label and value tiles, leaving out the empty ones.
  List<Widget> _facts(List<(IconData, String, String)> rows) {
    final List<(IconData, String, String)> filled =
        rows.where(((IconData, String, String) r) => r.$3.trim().isNotEmpty).toList();
    return <Widget>[if (filled.isNotEmpty) _FactGrid(filled)];
  }

  // ─── Photo carousel (1/2 counter · quote overlay · dots) ─────────────────
  Widget _buildCarousel(MatchProfile match) {
    final List<String> photos = match.photos.isEmpty ? <String>[match.imageUrl] : match.photos;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
      child: Stack(
        children: <Widget>[
          ArchFrame(
            bottomRadius: 24,
            borderColor: AppTheme.goldAccent,
            child: AspectRatio(
              aspectRatio: 0.84,
              child: Stack(
                children: <Widget>[
                  Positioned.fill(
                    child: PageView.builder(
                      controller: _photoController,
                      onPageChanged: (int i) => setState(() => _photoIndex = i),
                      itemCount: photos.length,
                      itemBuilder: (BuildContext context, int i) => _PhotoSlide(
                        match: match,
                        url: photos[i],
                        slideKey: i == 0 ? Key('photo_${match.id}') : null,
                        showQuote: i == 0,
                        onOpen: () => _openPhoto(match, photos[i]),
                      ),
                    ),
                  ),
                  Positioned(
                    bottom: 12,
                    right: 12,
                    child: Semantics(
                      key: const Key('photo_position'),
                      label: trArgs('Photo {n} of {total}', <String, Object>{'n': _photoIndex + 1, 'total': photos.length}),
                      child: Container(
                      padding:
                          const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
                      decoration: BoxDecoration(
                        color: AppTheme.night.withValues(alpha: 0.45),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          for (int i = 0; i < photos.length; i++) ...<Widget>[
                            if (i > 0) const SizedBox(width: 5),
                            _CarouselDot(active: _photoIndex == i),
                          ],
                        ],
                      ),
                    ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          // The university seal sits in the corner the arch leaves open.
          Positioned(left: 0, top: 0, child: UniversityBadge(university: match.university, size: 54)),
        ],
      ),
    );
  }

  Widget _buildHeader(MatchProfile match) {
    final bool saved = context.watch<AppStore>().isBookmarked(match.id);
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 2, 18, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text.rich(
                  TextSpan(children: <InlineSpan>[
                    TextSpan(text: match.name),
                    TextSpan(text: '  ${match.age}', style: AppTheme.serif(26, color: AppTheme.rose)),
                  ]),
                  style: AppTheme.serif(28, color: AppTheme.night, height: 1.1),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (match.isPremium) ...<Widget>[
                const SizedBox(width: 8),
                const PremiumBadge(key: Key('detail_premium')),
              ],
              const SizedBox(width: 10),
              Material(
                color: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(999),
                  side: BorderSide(color: AppTheme.slate200),
                ),
                child: InkWell(
                  key: const Key('detail_save'),
                  customBorder: const CircleBorder(),
                  onTap: _savingBookmark ? null : () => _toggleBookmark(match),
                  child: Padding(
                    padding: const EdgeInsets.all(9),
                    child: Icon(
                      saved
                          ? Icons.bookmark_rounded
                          : Icons.bookmark_border_rounded,
                      size: 19,
                      color: saved ? AppTheme.brand : AppTheme.slate600,
                      semanticLabel: tr(saved ? 'Remove from saved' : 'Save profile'),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              const Icon(
                Icons.location_on_outlined,
                size: 14,
                color: AppTheme.slate500,
              ),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  match.location,
                  style: _t(13, FontWeight.w600, AppTheme.slate700),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          if (match.isNew || match.isSelfManaged || match.activeDaysAgo != null) ...<Widget>[
            const SizedBox(height: 12),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: <Widget>[
                if (match.isNew) _CoverPill(tr('New profile'), highlight: true),
                if (match.isSelfManaged) _CoverPill(tr('Self-managed')),
                if (match.activeDaysAgo != null)
                  _CoverPill(
                    match.activeDaysAgo == 0
                        ? tr('Active today')
                        : trArgs('Active {count}d ago', <String, Object>{'count': match.activeDaysAgo!}),
                    dot: match.activeDaysAgo! <= 2,
                  ),
              ],
            ),
          ],
          const SizedBox(height: 18),
          Divider(height: 1, color: AppTheme.slate200.withValues(alpha: 0.7)),
        ],
      ),
    );
  }

  // ─── Contextual step buttons ──────────────────────────────────────────────
  List<Widget> _buildSteps(
    MatchProfile match, {
    required AppStore store,
    required bool shared,
    required bool approved,
    required bool requested,
    required bool proposed,
    required bool incoming,
  }) {
    if (incoming) {
      return <Widget>[
        _StepButton(
          key: const Key('detail_accept'),
          title: tr('Accept Request'),
          subtitle: tr('They sent you a proposal'),
          icon: Icons.check_rounded,
          onTap: () {
            if (!store.acceptProposal(match.id)) {
              if (store.chatLimitReached) unawaited(showChatLimitSheet(context));
              return;
            }
            showWaliSnack(
              context,
              tr('Proposal accepted — you are matched, barakallahu feekum'),
            );
          },
        ),
        const SizedBox(height: 10),
        _StepButton(
          title: tr('Send Message'),
          subtitle: tr('Opens once you accept the proposal'),
          icon: Icons.chat_bubble_outline_rounded,
          ghost: true,
          onTap: () => showAppSnack(
            context,
            'Accept their proposal to open the chat.',
            icon: Icons.lock_outline_rounded,
          ),
        ),
        const SizedBox(height: 4),
        Center(
          child: TextButton(
            key: const Key('detail_decline'),
            onPressed: () {
              if (store.declineProposal(match.id)) {
                showAppSnack(context, 'Proposal declined respectfully.');
              }
            },
            child: Text(
              tr('Decline proposal'),
              style: _t(12.5, FontWeight.w700, AppTheme.slate500),
            ),
          ),
        ),
      ];
    }
    if (shared) {
      return <Widget>[
        _StepButton(
          key: const Key('detail_chat'),
          title: tr('Send Message'),
          subtitle: trArgs('Chat with {name}', <String, Object>{'name': match.firstName}),
          icon: Icons.chat_bubble_outline_rounded,
          onTap: () => context.push(AppRoutes.chat(match.id)),
        ),
        const SizedBox(height: 10),
        _StepButton(
          key: const Key('detail_journey'),
          title: tr('Nikah Journey'),
          subtitle: tr('Important Questions and next steps'),
          icon: Icons.route_outlined,
          ghost: true,
          onTap: () => context.push(AppRoutes.journey(match.id)),
        ),
        const SizedBox(height: 10),
        PositiveOutlinedButton(
          key: const Key('detail_schedule'),
          label: tr('Plan a family meeting'),
          icon: Icons.video_camera_front_outlined,
          gold: true,
          onPressed: () => context.push(AppRoutes.schedule(match.id)),
        ),
      ];
    }
    final DateTime? waitUntil = store.chatWaitUntil(match.id);
    if (waitUntil != null || store.isWaitingForTheirRoom(match.id)) {
      final bool mine = waitUntil != null && !store.isWaitingForTheirRoom(match.id);
      return <Widget>[
        _StepButton(
          key: const Key('detail_waiting_room'),
          title: mine ? tr('They said yes') : tr('Accepted'),
          subtitle: mine
              ? tr('End one of your conversations to start this one')
              : trArgs('The chat opens once {name} makes room', <String, Object>{'name': match.firstName}),
          icon: Icons.hourglass_top_rounded,
          muted: !mine,
          chevron: mine,
          onTap: mine ? () => showChatLimitSheet(context) : () {},
        ),
      ];
    }
    if (requested) {
      return <Widget>[
        Container(
          key: const Key('contact_pending_pill'),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          decoration: BoxDecoration(
            color: AppTheme.warningBg,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: AppTheme.goldAccent.withValues(alpha: 0.6),
            ),
          ),
          child: Row(
            children: <Widget>[
              const Icon(
                Icons.hourglass_top_rounded,
                size: 16,
                color: AppTheme.goldInk,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  tr('Contact request pending — awaiting a reply'),
                  style: _t(12, FontWeight.w800, AppTheme.goldInk),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Text(
          tr('You will be notified when your request is answered.'),
          style: AppTheme.bodySmall,
        ),
      ];
    }
    if (approved) {
      return <Widget>[
        _StepButton(
          key: const Key('detail_chat'),
          title: tr('Send Message'),
          subtitle: trArgs('Chat with {name}', <String, Object>{'name': match.firstName}),
          icon: Icons.chat_bubble_outline_rounded,
          onTap: () => context.push(AppRoutes.chat(match.id)),
        ),
        const SizedBox(height: 10),
        PositiveOutlinedButton(
          key: const Key('detail_request_contact'),
          label: tr('Ask for their number · 1 credit'),
          icon: Icons.phone_in_talk_outlined,
          gold: true,
          onPressed: () => _requestContact(match),
        ),
      ];
    }
    if (proposed) {
      return <Widget>[
        _StepButton(
          key: const Key('proposal_sent_pill'),
          title: tr('Proposal Sent'),
          subtitle: tr('Awaiting a reply'),
          icon: Icons.check_circle_rounded,
          muted: true,
          chevron: false,
          onTap: () => showAppSnack(
            context,
            'Your proposal has been sent.',
            icon: Icons.favorite_rounded,
          ),
        ),
      ];
    }
    // The proposal itself sits in the bar at the bottom of the screen. A number
    // can be asked for only once a proposal is accepted.
    return <Widget>[
      SizedBox(
        width: double.infinity,
        child: OutlinedButton.icon(
          key: const Key('detail_incompatible'),
          onPressed: () => _markIncompatible(match),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(0, 48),
            foregroundColor: AppTheme.danger,
            backgroundColor: AppTheme.dangerBg,
            side: BorderSide(color: AppTheme.danger.withValues(alpha: 0.45)),
            shape: const StadiumBorder(),
          ),
          icon: const Icon(Icons.close_rounded, size: 18),
          label: Text(tr('Not a fit — hide from deck'), style: _t(14, FontWeight.w700, AppTheme.danger)),
        ),
      ),
    ];
  }
}

/// One part of the profile, with its tab.
class _Section {
  const _Section({
    required this.id,
    required this.tab,
    required this.title,
    required this.icon,
    required this.children,
    this.trailing,
  });

  final String id;
  final String tab;
  final String title;
  final IconData icon;
  final List<Widget> children;
  final Widget? trailing;
}

/// Keeps the section tabs under the app bar while the profile scrolls.
class _TabsHeader extends SliverPersistentHeaderDelegate {
  _TabsHeader({required this.height, required this.child});

  final double height;
  final Widget child;

  @override
  double get minExtent => height;
  @override
  double get maxExtent => height;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    final bool stuck = shrinkOffset > 0 || overlapsContent;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      decoration: BoxDecoration(
        color: AppTheme.paper,
        boxShadow: stuck
            ? <BoxShadow>[BoxShadow(color: AppTheme.night.withValues(alpha: 0.08), blurRadius: 10, offset: const Offset(0, 3))]
            : const <BoxShadow>[],
      ),
      child: child,
    );
  }

  @override
  bool shouldRebuild(_TabsHeader old) => true;
}

class _SectionTab extends StatelessWidget {
  const _SectionTab({
    super.key,
    required this.id,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String id;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        key: Key('detail_tab_$id'),
        color: selected ? AppTheme.brand : Colors.white,
        shape: StadiumBorder(side: BorderSide(color: selected ? AppTheme.brand : AppTheme.slate200)),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Center(
              child: Text(
                label,
                style: _t(13, FontWeight.w700, selected ? Colors.white : AppTheme.slate700),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A titled card for one section of the profile.
class _ProfileSection extends StatelessWidget {
  const _ProfileSection({
    super.key,
    required this.id,
    required this.title,
    required this.icon,
    required this.children,
    this.trailing,
  });

  final String id;
  final String title;
  final IconData icon;
  final List<Widget> children;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      key: Key('detail_section_$id'),
      radius: 22,
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 34,
                height: 34,
                decoration: const BoxDecoration(color: AppTheme.brandSoft, shape: BoxShape.circle),
                child: Icon(icon, size: 18, color: AppTheme.brand),
              ),
              const SizedBox(width: 10),
              Expanded(child: Text(title, style: AppTheme.serif(19, color: AppTheme.night))),
              ?trailing,
            ],
          ),
          const SizedBox(height: 16),
          ...children,
        ],
      ),
    );
  }
}

/// A section's details as tiles: two short ones to a row, a long one on its
/// own, so the page reads at a glance instead of as a long list.
class _FactGrid extends StatelessWidget {
  const _FactGrid(this.facts);

  final List<(IconData, String, String)> facts;

  static const double _gap = 10;

  /// Fits half a row without crowding.
  static bool _short((IconData, String, String) f) => f.$3.length <= 18 && f.$2.length <= 18;

  @override
  Widget build(BuildContext context) {
    // In their own order: two short ones side by side, anything else on its own.
    final List<Widget> rows = <Widget>[];
    for (int i = 0; i < facts.length; i++) {
      if (_short(facts[i]) && i + 1 < facts.length && _short(facts[i + 1])) {
        rows.add(IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Expanded(child: _FactTile(facts[i])),
              const SizedBox(width: _gap),
              Expanded(child: _FactTile(facts[i + 1])),
            ],
          ),
        ));
        i++;
      } else {
        rows.add(_FactTile(facts[i]));
      }
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        for (int i = 0; i < rows.length; i++) ...<Widget>[
          if (i > 0) const SizedBox(height: _gap),
          rows[i],
        ],
      ],
    );
  }
}

/// One detail: what it is above, the answer below.
class _FactTile extends StatelessWidget {
  const _FactTile(this.fact);

  final (IconData, String, String) fact;

  @override
  Widget build(BuildContext context) {
    final (IconData icon, String label, String value) = fact;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 11, 12, 12),
      decoration: BoxDecoration(
        color: AppTheme.paper,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.slate100),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(icon, size: 15, color: AppTheme.brand),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  style: _t(11.5, FontWeight.w600, AppTheme.slate500),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Text(value, style: AppTheme.ts(14.5, FontWeight.w700, color: AppTheme.slate900, height: 1.3)),
        ],
      ),
    );
  }
}

/// The member's own words, set apart from the details.
class _Paragraph extends StatelessWidget {
  const _Paragraph(this.text, {this.afterFacts = false});

  final String text;

  /// Placed below the tiles rather than above them.
  final bool afterFacts;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: EdgeInsets.only(top: afterFacts ? 12 : 0, bottom: afterFacts ? 0 : 14),
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
      decoration: BoxDecoration(
        color: AppTheme.brandSoft.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Icon(Icons.format_quote_rounded, size: 22, color: AppTheme.brand),
          const SizedBox(height: 2),
          Text(text, style: AppTheme.ts(15, FontWeight.w500, color: AppTheme.slate800, height: 1.55)),
        ],
      ),
    );
  }
}

class _Note extends StatelessWidget {
  const _Note({super.key, required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 6),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: AppTheme.slate100, borderRadius: BorderRadius.circular(14)),
      child: Row(
        children: <Widget>[
          Icon(icon, size: 18, color: AppTheme.slate500),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: _t(13, FontWeight.w600, AppTheme.slate600))),
        ],
      ),
    );
  }
}

/// One page of the detail photo carousel — quote overlay on the first slide.
class _PhotoSlide extends StatelessWidget {
  const _PhotoSlide({
    required this.match,
    required this.url,
    required this.showQuote,
    required this.onOpen,
    this.slideKey,
  });

  final MatchProfile match;
  final String url;
  final bool showQuote;
  final VoidCallback onOpen;
  final Key? slideKey;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      key: slideKey,
      onTap: onOpen,
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          AppNetworkImage(url: url),
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.bottomCenter,
                  end: Alignment.topCenter,
                  stops: showQuote
                      ? const <double>[0, 0.45, 0.72]
                      : const <double>[0, 0.22, 0.4],
                  colors: <Color>[
                    AppTheme.night
                        .withValues(alpha: showQuote ? 0.9 : 0.45),
                    AppTheme.night
                        .withValues(alpha: showQuote ? 0.4 : 0.18),
                    AppTheme.night.withValues(alpha: 0),
                  ],
                ),
              ),
            ),
          ),
          if (showQuote)
            Positioned(
              left: 16,
              right: 16,
              bottom: 14,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  const Icon(
                    Icons.format_quote_rounded,
                    size: 28,
                    color: AppTheme.moonlight,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '"${match.marriageQuote}"',
                    style: AppTheme.ts(
                      12.5,
                      FontWeight.w600,
                      color: AppTheme.ivory,
                      height: 1.45,
                    ),
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: <Widget>[
                      const Expanded(child: _StorySegment(active: true)),
                      const SizedBox(width: 4),
                      const Expanded(child: _StorySegment()),
                      const SizedBox(width: 4),
                      const Expanded(child: _StorySegment()),
                    ],
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Thin story-progress segment under the quote overlay.
class _StorySegment extends StatelessWidget {
  const _StorySegment({this.active = false});

  final bool active;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 3,
      decoration: BoxDecoration(
        color: active ? AppTheme.moonlight : Colors.white.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(3),
      ),
    );
  }
}

/// Carousel pagination dot.
class _CarouselDot extends StatelessWidget {
  const _CarouselDot({required this.active});

  final bool active;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: active ? 6 : 5,
      height: active ? 6 : 5,
      decoration: BoxDecoration(
        color: active
            ? AppTheme.moonlight
            : Colors.white.withValues(alpha: 0.45),
        shape: BoxShape.circle,
      ),
    );
  }
}

/// Full-width stacked step button of the "Your next step" section.
/// Stays at the bottom of a profile that has no proposal either way yet.
class _ProposalBar extends StatelessWidget {
  const _ProposalBar({required this.store, required this.onSend});

  final AppStore store;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      key: const Key('detail_proposal_bar'),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        boxShadow: <BoxShadow>[
          BoxShadow(color: AppTheme.night.withValues(alpha: 0.10), blurRadius: 18, offset: const Offset(0, -4)),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  key: const Key('detail_intro'),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 48),
                    backgroundColor: AppTheme.brand,
                    foregroundColor: Colors.white,
                    shape: const StadiumBorder(),
                    elevation: 2,
                    shadowColor: AppTheme.brand.withValues(alpha: 0.4),
                    textStyle: AppTheme.ts(16, FontWeight.w700),
                  ),
                  onPressed: onSend,
                  icon: const Icon(Icons.favorite_rounded, size: 20),
                  label: Text(tr('Send proposal')),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                trArgs('{left} of {limit} proposals left today · {credits} gold credits', <String, Object>{
                  'left': store.proposalsLeft,
                  'limit': store.dailyProposalLimit,
                  'credits': store.contactCredits,
                }),
                style: AppTheme.ts(11, FontWeight.w600, color: AppTheme.slate500),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StepButton extends StatelessWidget {
  const _StepButton({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.onTap,
    this.muted = false,
    this.ghost = false,
    this.chevron = true,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final VoidCallback onTap;
  final bool muted;
  final bool ghost;
  final bool chevron;

  @override
  Widget build(BuildContext context) {
    final Color background = ghost
        ? Colors.white
        : (muted ? AppTheme.successBg : AppTheme.brand);
    final Color foreground = ghost
        ? AppTheme.slate900
        : (muted ? AppTheme.success : Colors.white);
    final Color subColor = foreground.withValues(alpha: 0.78);
    final Color iconBackground = ghost
        ? AppTheme.moonlight.withValues(alpha: 0.35)
        : (muted ? Colors.white : Colors.white.withValues(alpha: 0.16));
    final Color iconColor = ghost
        ? AppTheme.midnight
        : (muted ? AppTheme.success : Colors.white);

    return Material(
      color: background,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: ghost
            ? BorderSide(color: AppTheme.slate200)
            : BorderSide.none,
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(13, 12, 13, 12),
          child: Row(
            children: <Widget>[
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: iconBackground,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 20, color: iconColor),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      title,
                      style: _t(15, FontWeight.w800, foreground),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: _t(11.5, FontWeight.w600, subColor),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              if (chevron) ...<Widget>[
                const SizedBox(width: 8),
                Icon(
                  Icons.chevron_right_rounded,
                  size: 22,
                  color: foreground.withValues(alpha: 0.8),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Pill chip shown in the profile header.
class _CoverPill extends StatelessWidget {
  const _CoverPill(this.label, {this.highlight = false, this.dot = false});

  final String label;
  final bool highlight;

  /// A green dot: active in the last few days.
  final bool dot;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: highlight ? AppTheme.gold : AppTheme.ivoryWarm,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: highlight
              ? AppTheme.goldAccent.withValues(alpha: 0.7)
              : AppTheme.slate200,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (dot) ...<Widget>[
            Container(
              width: 6,
              height: 6,
              decoration: const BoxDecoration(color: AppTheme.success, shape: BoxShape.circle),
            ),
            const SizedBox(width: 5),
          ],
          Text(
            label,
            style: _t(
              10.5,
              FontWeight.w800,
              highlight ? AppTheme.goldInk : AppTheme.slate700,
            ),
          ),
        ],
      ),
    );
  }
}

/// Says exactly what a reviewer checked, and what nobody checks.
class _WhatWasChecked extends StatelessWidget {
  const _WhatWasChecked({required this.match});

  final MatchProfile match;

  static const List<(String, String)> _docs = <(String, String)>[
    ('name-proof', 'ID'),
    ('education-proof', 'Education'),
    ('employment-proof', 'Employment'),
  ];

  @override
  Widget build(BuildContext context) {
    return Padding(
      key: const Key('what_was_checked'),
      padding: const EdgeInsets.only(bottom: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(tr('What we checked'), style: _t(14, FontWeight.w800, AppTheme.slate900)),
          const SizedBox(height: 8),
          for (final (String id, String label) in _docs)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(
                children: <Widget>[
                  Icon(
                    match.verifiedDocs.contains(id)
                        ? Icons.check_circle_rounded
                        : Icons.remove_circle_outline_rounded,
                    size: 16,
                    color: match.verifiedDocs.contains(id)
                        ? AppTheme.success
                        : AppTheme.slate400,
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      match.verifiedDocs.contains(id) ? label : trArgs('{label} not yet checked', <String, Object>{'label': label}),
                      style: _t(12.5, FontWeight.w600, AppTheme.slate700),
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 6),
          Text(
            tr('We do not check criminal records, family background or income. '
            'Please do your own checks.'),
            style: AppTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

/// Revealed contact card shown once both sides agree.
class _ContactCard extends StatelessWidget {
  const _ContactCard({required this.match});

  final MatchProfile match;

  @override
  Widget build(BuildContext context) {
    final String phone = context.watch<AppStore>().sharedPhone(match.id);
    return AppCard(
      key: const Key('contact_revealed_card'),
      backgroundColor: AppTheme.warningBg,
      borderColor: AppTheme.goldAccent.withValues(alpha: 0.55),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Icon(
                Icons.verified_rounded,
                size: 16,
                color: AppTheme.goldInk,
              ),
              const SizedBox(width: 7),
              Text(
                tr('CONTACT SHARED'),
                style: _t(10, FontWeight.w800, AppTheme.goldInk).copyWith(
                  letterSpacing: 1.1,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          // Without a number, the email they gave is shared instead.
          if (phone.contains('@'))
            _ContactRow(icon: Icons.mail_outline_rounded, label: tr('Email'), value: phone)
          else
            _ContactRow(
              icon: Icons.phone_outlined,
              label: tr('Phone'),
              value: phone.isEmpty ? tr('Not available') : phone,
            ),
          if (AppConfig.guardianFeatures) ...<Widget>[
            const SizedBox(height: 8),
            _ContactRow(
              icon: Icons.shield_outlined,
              label: 'Wali',
              value: match.waliName,
            ),
          ],
        ],
      ),
    );
  }
}

class _ContactRow extends StatelessWidget {
  const _ContactRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Icon(icon, size: 15, color: AppTheme.goldDeep),
        const SizedBox(width: 8),
        SizedBox(
          width: 50,
          child: Text(label, style: _t(12, FontWeight.w600, AppTheme.slate600)),
        ),
        Expanded(
          child: Text(
            value,
            style: _t(12.5, FontWeight.w800, AppTheme.slate900),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}

/// Bullet rows for the religious-practice list.
class _Practices extends StatelessWidget {
  const _Practices({required this.practices});

  final List<String> practices;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          for (int i = 0; i < practices.length; i++)
            Padding(
              padding: EdgeInsets.only(top: i == 0 ? 0 : 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Container(
                    width: 22,
                    height: 22,
                    decoration: BoxDecoration(
                      color: AppTheme.moonlight.withValues(alpha: 0.3),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.check_circle_outline_rounded,
                      size: 13,
                      color: AppTheme.midnight,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      practices[i],
                      style: _t(13, FontWeight.w500, AppTheme.slate700),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Guardian (Wali) summary card with verification pill and routing note.
class _GuardianCard extends StatelessWidget {
  const _GuardianCard({required this.match});

  final MatchProfile match;

  @override
  Widget build(BuildContext context) {
    final bool verified = match.isWaliVerified;
    final Color pillFg = verified ? AppTheme.success : AppTheme.warning;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppTheme.ivoryWarm,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: AppTheme.goldAccent.withValues(alpha: 0.3),
                  ),
                ),
                child: const Icon(
                  Icons.shield_outlined,
                  size: 20,
                  color: AppTheme.goldDeep,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      match.waliName,
                      style: _t(14, FontWeight.w800, AppTheme.slate900),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      'Wali · ${match.waliRelation}',
                      style: _t(12, FontWeight.w500, AppTheme.slate500),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 9,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: verified ? AppTheme.successBg : AppTheme.warningBg,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: pillFg.withValues(alpha: 0.25)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Icon(
                      verified
                          ? Icons.verified_user_outlined
                          : Icons.hourglass_top_rounded,
                      size: 12,
                      color: pillFg,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      verified ? 'Wali verified' : 'Verification pending',
                      style: _t(10.5, FontWeight.w800, pillFg),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'Contact routed through your Wali — direct messaging opens only '
            'after their sign-off.',
            style: AppTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}
