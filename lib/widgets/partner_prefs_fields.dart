import 'package:flutter/material.dart';

import '../data/india_places.dart';
import '../data/option_lists.dart';
import '../l10n/app_strings.dart';
import '../models/filters.dart';
import '../models/partner_prefs.dart';
import '../theme/app_theme.dart';
import 'picker_sheets.dart';

/// The partner preference form, shared by onboarding and the settings screen.
class PartnerPrefsFields extends StatelessWidget {
  const PartnerPrefsFields({super.key, required this.value, required this.onChanged});

  final PartnerPrefs value;
  final ValueChanged<PartnerPrefs> onChanged;

  static const int _floor = PartnerPrefs.ageFloor;
  static const int _ceiling = PartnerPrefs.ageCeiling;

  Widget _label(IconData icon, String text) => Padding(
        padding: const EdgeInsets.only(bottom: 7, top: 14),
        child: Row(
          children: <Widget>[
            Icon(icon, size: 15, color: AppTheme.brand),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                text.toUpperCase(),
                style: AppTheme.ts(11, FontWeight.w800, color: AppTheme.brand, letterSpacing: 0.6),
              ),
            ),
          ],
        ),
      );

  Widget _chips(String keyPrefix, List<String> options, List<String> chosen, ValueChanged<List<String>> apply) {
    return Wrap(
      spacing: 8,
      runSpacing: 10,
      children: options.map<Widget>((String option) {
        final bool selected = chosen.contains(option);
        return FilterChip(
          key: Key('${keyPrefix}_$option'),
          selected: selected,
          onSelected: (bool on) => apply(
            on ? <String>[...chosen, option] : chosen.where((String c) => c != option).toList(),
          ),
          backgroundColor: AppTheme.slate100,
          selectedColor: AppTheme.brand,
          checkmarkColor: Colors.white,
          side: BorderSide(color: selected ? AppTheme.brand : AppTheme.slate200),
          labelPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          label: Text(
            tr(option),
            style: AppTheme.ts(12, FontWeight.w700, color: selected ? Colors.white : AppTheme.slate700),
          ),
        );
      }).toList(),
    );
  }

  Future<void> _pickCaste(BuildContext context) async {
    final String? picked = await showOptionSheet(
      context,
      title: tr('Partner caste'),
      options: <String>[MatchFilters.anyValue, ...OptionLists.castes],
    );
    if (picked == null) return;
    onChanged(value.copyWith(caste: picked == MatchFilters.anyValue ? '' : picked));
  }

  Future<void> _pickStates(BuildContext context) async {
    final List<String>? picked = await showMultiOptionSheet(
      context,
      title: tr('States you are open to'),
      options: indiaCities.keys.toList()..sort(),
      selected: value.states,
      max: PartnerPrefs.maxStates,
      keyPrefix: 'partner_state',
    );
    if (picked != null) onChanged(value.copyWith(states: picked));
  }

  @override
  Widget build(BuildContext context) {
    final int min = value.minAge ?? _floor;
    final int max = value.maxAge ?? _ceiling;
    final bool anyAge = value.minAge == null && value.maxAge == null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(child: _label(Icons.cake_outlined, tr('Age'))),
            Padding(
              padding: const EdgeInsets.only(top: 14, bottom: 7),
              child: Text(
                anyAge ? tr('Any age') : trArgs('{min}-{max} years', <String, Object>{'min': min, 'max': max}),
                key: const Key('partner_age_text'),
                style: AppTheme.ts(12.5, FontWeight.w600, color: AppTheme.slate500),
              ),
            ),
          ],
        ),
        RangeSlider(
          key: const Key('partner_age'),
          values: RangeValues(min.toDouble(), max.toDouble()),
          min: _floor.toDouble(),
          max: _ceiling.toDouble(),
          divisions: _ceiling - _floor,
          labels: RangeLabels('$min', '$max'),
          activeColor: AppTheme.brand,
          inactiveColor: AppTheme.slate200,
          onChanged: (RangeValues v) => onChanged(value.withAges(v.start.round(), v.end.round())),
        ),
        _label(Icons.favorite_border_rounded, tr('Marital status')),
        _chips('partner_marital', OptionLists.maritalStatus, value.maritalStatuses,
            (List<String> v) => onChanged(value.copyWith(maritalStatuses: v))),
        _label(Icons.mosque_outlined, tr('Sect')),
        _chips('partner_sect', PartnerPrefs.sectOptions, value.sects,
            (List<String> v) => onChanged(value.copyWith(sects: v))),
        const SizedBox(height: 6),
        Text(tr('Choose none to see everyone.'), style: AppTheme.bodySmall),
        _label(Icons.groups_outlined, tr('Partner caste')),
        PickerField(
          key: const Key('pick_partner_caste'),
          icon: Icons.groups_outlined,
          value: value.caste,
          hint: tr('No preference'),
          onTap: () => _pickCaste(context),
        ),
        if (value.hasCaste)
          SwitchListTile(
            key: const Key('partner_caste_strict'),
            contentPadding: EdgeInsets.zero,
            title: Text(tr('Only show this caste')),
            subtitle: Text(
              value.casteStrict
                  ? tr('Only members who show this caste will appear.')
                  : tr('People of this caste come first. Others are still shown.'),
              style: AppTheme.bodySmall,
            ),
            value: value.casteStrict,
            onChanged: (bool on) => onChanged(value.copyWith(casteStrict: on)),
          ),
        _label(Icons.map_outlined, tr('Partner from which states')),
        PickerField(
          key: const Key('pick_partner_states'),
          icon: Icons.map_outlined,
          value: value.states.map(tr).join(', '),
          hint: tr('Anywhere'),
          onTap: () => _pickStates(context),
        ),
        const SizedBox(height: 6),
        Text(
          tr('Choose one or more, such as Delhi and Bihar. Their permanent or current address counts.'),
          style: AppTheme.bodySmall,
        ),
        if (value.states.isNotEmpty)
          SwitchListTile(
            key: const Key('partner_states_strict'),
            contentPadding: EdgeInsets.zero,
            title: Text(tr('Only show these states')),
            subtitle: Text(
              value.statesStrict
                  ? tr('Only members from these states will appear.')
                  : tr('People from these states come first. Others are still shown.'),
              style: AppTheme.bodySmall,
            ),
            value: value.statesStrict,
            onChanged: (bool on) => onChanged(value.copyWith(statesStrict: on)),
          ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppTheme.slate100,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Icon(Icons.lock_outline_rounded, size: 18, color: AppTheme.slate500),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  tr('Private. Nobody sees your preferences. People who fit them come first. Others may be shown after them.'),
                  style: AppTheme.bodySmall,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// One line for a settings row, such as "25-32 years · Sunni · Syed only".
String partnerPrefsSummary(PartnerPrefs p) {
  if (p.isEmpty) return tr('No preferences set');
  final List<String> parts = <String>[
    if (p.minAge != null || p.maxAge != null)
      trArgs('{min}-{max} years', <String, Object>{
        'min': p.minAge ?? PartnerPrefs.ageFloor,
        'max': p.maxAge ?? PartnerPrefs.ageCeiling,
      }),
    ...p.maritalStatuses.map(tr),
    ...p.sects.map(tr),
    if (p.hasCaste) p.casteStrict ? trArgs('{caste} only', <String, Object>{'caste': tr(p.caste)}) : tr(p.caste),
    if (p.states.isNotEmpty) _states(p),
  ];
  return parts.join(' · ');
}

/// "Delhi, Bihar", or "Delhi, Bihar +2" for more, and "only" when strict.
String _states(PartnerPrefs p) {
  final String names = p.states.take(2).map(tr).join(', ');
  final String all = p.states.length > 2 ? '$names +${p.states.length - 2}' : names;
  return p.statesStrict ? trArgs('{states} only', <String, Object>{'states': all}) : all;
}
