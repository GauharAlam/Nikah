// Discovery filters — "Profile Settings" sheet with full-bleed
// two-line preference rows, diamond premium gates and a single Apply button.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../app_router.dart';
import '../config/app_config.dart';
import '../data/backend.dart';
import '../data/option_lists.dart';
import '../l10n/app_strings.dart';
import '../models/filters.dart';
import '../models/partner_prefs.dart';
import '../providers/app_store.dart';
import '../theme/app_theme.dart';
import '../widgets/app_buttons.dart';
import '../widgets/app_snacks.dart';
import '../widgets/app_switch.dart';
import '../widgets/partner_prefs_fields.dart';

/// Profile Settings screen backing the discovery deck.
class FiltersScreen extends StatefulWidget {
  const FiltersScreen({super.key});

  @override
  State<FiltersScreen> createState() => _FiltersScreenState();
}

class _FiltersScreenState extends State<FiltersScreen> {
  static const String _any = MatchFilters.anyValue;

  static const List<String> _marriageStatuses = <String>[
    _any,
    'Never married',
    'Divorced',
    'Widowed',
  ];

  static final List<String> _castes = <String>[_any, ...OptionLists.castes];

  static List<String> get _almaMaters => <String>[
        _any,
        for (final List<String> group in OptionLists.universityGroups.values) ...group,
      ];

  static final List<String> _educationLevels = <String>[
    _any,
    ...OptionLists.qualifications.entries
        .where((MapEntry<String, bool> q) => q.value)
        .map((MapEntry<String, bool> q) => q.key),
  ];

  static final List<String> _professionFields = <String>[_any, ...OptionLists.professions];

  static final List<String> _locations = <String>[_any, ...OptionLists.locations.keys];

  static final List<String> _sects = <String>[_any, ...OptionLists.sects];

  MatchFilters _draft = const MatchFilters();

  @override
  void initState() {
    super.initState();
    _draft = context.read<AppStore>().filters;
  }

  /// The server's count for [_countedFor]. Null while counting, or when it failed.
  IntroductionCount? _count;
  MatchFilters? _countedFor;
  Timer? _countTimer;

  @override
  void dispose() {
    _countTimer?.cancel();
    super.dispose();
  }

  /// Asks the server again a moment after the filters stop changing, so the
  /// number is always what Today would really show.
  void _recountIfChanged() {
    final MatchFilters? last = _countedFor;
    if (last != null && _draft.sameAs(last)) return;
    _countedFor = _draft;
    _count = null;
    _countTimer?.cancel();
    final MatchFilters asked = _draft;
    _countTimer = Timer(const Duration(milliseconds: 400), () async {
      try {
        final IntroductionCount c = await context.read<AppStore>().countIntroductions(asked);
        if (mounted && asked.sameAs(_draft)) setState(() => _count = c);
      } on BackendException {
        // No number is better than a wrong one.
      }
    });
  }

  String? get _countText {
    final IntroductionCount? c = _count;
    if (c == null) return null;
    final String fits = c.count == 1
        ? tr('1 profile matches')
        : trArgs('{count} profiles match', <String, Object>{'count': c.count});
    return c.nearFit == 0 ? fits : trArgs('{fits} · {near} nearly fit', <String, Object>{'fits': fits, 'near': c.nearFit});
  }

  Future<void> _pickValue(
    String title,
    String current,
    List<String> options,
    void Function(String value) apply,
  ) async {
    final String? picked = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (BuildContext sheetContext) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(8, 14, 8, 14),
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
              child: Text(
                title,
                style: AppTheme.ts(16, FontWeight.w800, color: AppTheme.slate900),
              ),
            ),
            for (final String option in options)
              ListTile(
                dense: true,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                title: Text(
                  option,
                  style: AppTheme.ts(
                    14.5,
                    FontWeight.w600,
                    color: option == current ? AppTheme.brand : AppTheme.slate700,
                  ),
                ),
                trailing: option == current
                    ? const Icon(
                        Icons.check_circle_rounded,
                        size: 20,
                        color: AppTheme.brand,
                      )
                    : null,
                onTap: () => Navigator.of(sheetContext).pop(option),
              ),
          ],
        ),
      ),
    );
    if (picked == null || !mounted) return;
    setState(() => apply(picked));
  }

  void _clearAll() {
    context.read<AppStore>().setFilters(const MatchFilters());
    setState(() => _draft = const MatchFilters());
    showSuccessSnack(context, tr('Filters cleared — showing all profiles.'));
  }

  @override
  Widget build(BuildContext context) {
    _recountIfChanged();
    return Scaffold(
      backgroundColor: AppTheme.paper,
      appBar: AppBar(
        centerTitle: true,
        leading: IconButton(
          tooltip: tr('Close'),
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go(AppRoutes.homeDiscovery);
            }
          },
          icon: const Icon(Icons.close_rounded),
        ),
        title: Text(tr('Filters')),
        actions: <Widget>[
          IconButton(
            key: const Key('open_search'),
            tooltip: tr('Search'),
            icon: const Icon(Icons.search_rounded),
            onPressed: () => context.push(AppRoutes.search),
          ),
          TextButton(
            key: const Key('reset_filters'),
            onPressed: _clearAll,
            child: Text(
              tr('Clear all'),
              style: AppTheme.ts(13, FontWeight.w800, color: AppTheme.slate700),
            ),
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: ListView(
        padding: EdgeInsets.zero,
        children: <Widget>[
          // ── Partner preferences: always applied, and both ways ─────────
          Material(
            color: Colors.white,
            child: ListTile(
              key: const Key('filters_partner_prefs'),
              leading: const Icon(Icons.favorite_border_rounded, color: AppTheme.brand),
              title: Text(tr('Partner preferences'),
                  style: AppTheme.ts(14, FontWeight.w700, color: AppTheme.slate900)),
              subtitle: Text(
                // Only this line follows the store, so the page redraws when the
                // summary changes, not on every update elsewhere in the app.
                context.select<AppStore, String>(
                  (AppStore s) => partnerPrefsSummary(s.profile?.partnerPrefs ?? const PartnerPrefs()),
                ),
                style: AppTheme.bodySmall,
              ),
              trailing: const Icon(Icons.chevron_right_rounded, color: AppTheme.slate400),
              onTap: () => context.push(AppRoutes.partnerPreferences),
            ),
          ),
          const SizedBox(height: 10),
          // ── Age ─────────────────────────────────────────────────────────
          Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Text(
                      tr('Age'),
                      style: AppTheme.ts(14, FontWeight.w700, color: AppTheme.slate900),
                    ),
                    const Spacer(),
                    Text(
                      _draft.ageNarrowed
                          ? trArgs('{min}-{max} years', <String, Object>{'min': _draft.minAge, 'max': _draft.maxAge})
                          : tr('Any age'),
                      style: AppTheme.ts(12.5, FontWeight.w600, color: AppTheme.slate500),
                    ),
                  ],
                ),
                SliderTheme(
                  data: SliderThemeData(
                    trackHeight: 3,
                    activeTrackColor: AppTheme.brand,
                    inactiveTrackColor: AppTheme.slate200,
                    thumbColor: Colors.white,
                    overlayColor: AppTheme.brand.withValues(alpha: 0.12),
                    rangeThumbShape: const RoundRangeSliderThumbShape(
                      enabledThumbRadius: 11,
                      elevation: 3,
                      pressedElevation: 5,
                    ),
                  ),
                  child: RangeSlider(
                    key: const Key('age_range_slider'),
                    values: RangeValues(
                      _draft.minAge.toDouble(),
                      _draft.maxAge.toDouble(),
                    ),
                    min: MatchFilters.ageFloor.toDouble(),
                    max: MatchFilters.ageCeiling.toDouble(),
                    divisions: MatchFilters.ageCeiling - MatchFilters.ageFloor,
                    labels: RangeLabels(
                      '${_draft.minAge}',
                      '${_draft.maxAge}',
                    ),
                    onChanged: (RangeValues values) => setState(
                      () => _draft = _draft.copyWith(
                        minAge: values.start.round(),
                        maxAge: values.end.round(),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),

          // ── Full-bleed two-line preference rows ─────────────────────────
          Container(
            color: Colors.white,
            child: Column(
              children: <Widget>[
                _PreferenceRow(
                  label: tr('Marriage Status'),
                  value: _draft.marriageStatus,
                  onTap: () => _pickValue(
                    'Marriage Status',
                    _draft.marriageStatus,
                    _marriageStatuses,
                    (String v) => _draft = _draft.copyWith(marriageStatus: v),
                  ),
                ),
                const _RowDivider(),
                _PreferenceRow(
                  label: tr('Caste'),
                  value: _draft.caste,
                  onTap: () => _pickValue(
                    'Caste',
                    _draft.caste,
                    _castes,
                    (String v) => _draft = _draft.copyWith(caste: v),
                  ),
                ),
                const _RowDivider(),
                _PreferenceRow(
                  label: tr('Sect'),
                  value: _draft.sect,
                  onTap: () => _pickValue(
                    'Sect',
                    _draft.sect,
                    _sects,
                    (String v) => _draft = _draft.copyWith(sect: v),
                  ),
                ),
                const _RowDivider(),
                _PreferenceRow(
                  key: const Key('filter_smoking'),
                  label: tr('Smoking'),
                  value: _draft.smoking == MatchFilters.nonSmokers ? tr('Non-smokers only') : _draft.smoking,
                  onTap: () => _pickValue(
                    'Smoking',
                    _draft.smoking == MatchFilters.nonSmokers ? 'Non-smokers only' : _draft.smoking,
                    const <String>[MatchFilters.anyValue, 'Non-smokers only'],
                    (String v) => _draft = _draft.copyWith(
                      smoking: v == 'Non-smokers only' ? MatchFilters.nonSmokers : MatchFilters.anyValue,
                    ),
                  ),
                ),
                const _RowDivider(),
                _PreferenceRow(
                  label: tr('Alma Mater'),
                  value: _draft.almaMater,
                  onTap: () => _pickValue(
                    'Alma Mater',
                    _draft.almaMater,
                    _almaMaters,
                    (String v) => _draft = _draft.copyWith(almaMater: v),
                  ),
                ),
                const _RowDivider(),
                _PreferenceRow(
                  label: tr('Education'),
                  value: _draft.education,
                  premium: true,
                  onTap: () => _pickValue(
                    'Education',
                    _draft.education,
                    _educationLevels,
                    (String v) => _draft = _draft.copyWith(education: v),
                  ),
                ),
                const _RowDivider(),
                _PreferenceRow(
                  label: tr('Profession'),
                  value: _draft.profession,
                  premium: true,
                  onTap: () => _pickValue(
                    'Profession',
                    _draft.profession,
                    _professionFields,
                    (String v) => _draft = _draft.copyWith(profession: v),
                  ),
                ),
                const _RowDivider(),
                _PreferenceRow(
                  label: tr('Location'),
                  value: _draft.location,
                  premium: true,
                  onTap: () => _pickValue(
                    'Location',
                    _draft.location,
                    _locations,
                    (String v) => _draft = _draft.copyWith(location: v),
                  ),
                ),
                if (AppConfig.guardianFeatures) const _RowDivider(),
                if (AppConfig.guardianFeatures) Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                  child: SwitchTile(
                    key: const Key('wali_verified_switch'),
                    icon: Icons.verified_user_outlined,
                    title: 'Wali-verified profiles only',
                    subtitle:
                        'Only show members whose guardian completed verification.',
                    value: _draft.waliVerifiedOnly,
                    onChanged: (bool value) => setState(
                      () => _draft = _draft.copyWith(waliVerifiedOnly: value),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
        ],
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: AppTheme.paper,
          border: Border(
            top: BorderSide(color: AppTheme.slate200.withValues(alpha: 0.8)),
          ),
        ),
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                _countText ?? tr('Counting…'),
                key: const Key('filter_match_count'),
                style: AppTheme.ts(11, FontWeight.w600, color: AppTheme.slate500),
              ),
              const SizedBox(height: 8),
              PrimaryButton(
                key: const Key('apply_filters'),
                label: tr('Apply'),
                onPressed: () {
                  final AppStore store = context.read<AppStore>();
                  // Unchanged filters close the page without reloading Today.
                  if (!_draft.sameAs(store.filters)) {
                    store.setFilters(_draft);
                    showAppSnack(
                      context,
                      tr('Filters applied — deck refreshed in sha Allah.'),
                      icon: Icons.filter_alt_rounded,
                    );
                  }
                  if (context.canPop()) {
                    context.pop();
                  } else {
                    context.go(AppRoutes.homeDiscovery);
                  }
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RowDivider extends StatelessWidget {
  const _RowDivider();

  @override
  Widget build(BuildContext context) {
    return Divider(
      height: 1,
      thickness: 1,
      color: AppTheme.slate100,
    );
  }
}

/// Full-bleed two-line row: bold label above, grey value below, optional
/// gold diamond for premium-gated preferences.
class _PreferenceRow extends StatelessWidget {
  const _PreferenceRow({
    super.key,
    required this.label,
    required this.value,
    required this.onTap,
    this.premium = false,
  });

  final String label;
  final String value;
  final VoidCallback onTap;
  final bool premium;

  @override
  Widget build(BuildContext context) {
    final bool isSet = value != MatchFilters.anyValue;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 13, 12, 13),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    label,
                    style: AppTheme.ts(
                      14,
                      FontWeight.w700,
                      color: AppTheme.slate900,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.ts(
                      12.5,
                      FontWeight.w600,
                      color: isSet ? AppTheme.brand : AppTheme.slate500,
                    ),
                  ),
                ],
              ),
            ),
            if (premium) ...<Widget>[
              const SizedBox(width: 8),
              const Icon(
                Icons.diamond_outlined,
                size: 15,
                color: AppTheme.goldAccent,
              ),
            ],
            const SizedBox(width: 4),
            const Icon(
              Icons.chevron_right_rounded,
              size: 20,
              color: AppTheme.slate400,
            ),
          ],
        ),
      ),
    );
  }
}
