import 'package:flutter/material.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:provider/provider.dart';

import '../data/option_lists.dart';
import '../l10n/app_strings.dart';
import '../providers/app_store.dart';
import '../theme/app_theme.dart';
import 'app_snacks.dart';

class _SheetHeader extends StatelessWidget {
  const _SheetHeader(this.title);
  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 8, 4),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              title,
              style: AppTheme.ts(17, FontWeight.w800, color: AppTheme.slate900),
            ),
          ),
          IconButton(
            tooltip: tr('Close'),
            icon: const Icon(Icons.close_rounded),
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
    );
  }
}

/// Lets the member choose the app language.
Future<void> pickLanguage(BuildContext context) async {
  final AppStore store = context.read<AppStore>();
  final String? picked = await showOptionSheet(
    context,
    title: tr('Language'),
    options: AppStrings.languageLabels,
  );
  if (picked == null) return;
  store.setLanguage(
    AppLanguage.values.firstWhere((AppLanguage l) => l.label == picked),
  );
}

/// Asks for a date of birth, the year first. Dates that are too recent are not
/// hidden, as that would only tell someone too young which year to choose.
Future<DateTime?> pickBirthDate(BuildContext context, DateTime? current) {
  final DateTime now = DateTime.now();
  return showDatePicker(
    context: context,
    helpText: tr('Date of birth'),
    initialDate: current ?? DateTime(now.year - 25),
    firstDate: DateTime(now.year - 80),
    lastDate: now,
    initialDatePickerMode: DatePickerMode.year,
  );
}

/// A date of birth as it is shown to its owner, or empty.
String birthDateText(DateTime? d) => d == null ? '' : '${d.day}/${d.month}/${d.year}';

/// A tappable row that shows a picked value, or [hint] while empty.
class PickerField extends StatelessWidget {
  const PickerField({
    super.key,
    required this.icon,
    required this.value,
    required this.hint,
    required this.onTap,
  });

  final IconData icon;
  final String value;
  final String hint;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final bool filled = value.isNotEmpty;
    final bool still = MediaQuery.maybeDisableAnimationsOf(context) == true;
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: AnimatedContainer(
        // Turns a little teal once answered.
        duration: still ? Duration.zero : const Duration(milliseconds: 260),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: filled ? AppTheme.brand.withValues(alpha: 0.45) : AppTheme.slate200),
        ),
        child: Row(
          children: <Widget>[
            Icon(icon, size: 20, color: AppTheme.brand),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                value.isEmpty ? hint : tr(value),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppTheme.ts(
                  14.5,
                  FontWeight.w600,
                  color: value.isEmpty ? AppTheme.slate400 : AppTheme.slate900,
                ),
              ),
            ),
            AnimatedSwitcher(
              duration: still ? Duration.zero : const Duration(milliseconds: 220),
              transitionBuilder: (Widget c, Animation<double> a) => ScaleTransition(scale: a, child: c),
              child: filled
                  ? const Icon(Icons.check_circle_rounded, key: ValueKey<bool>(true), size: 20, color: AppTheme.brand)
                  : const Icon(Icons.chevron_right_rounded, key: ValueKey<bool>(false), color: AppTheme.slate400),
            ),
          ],
        ),
      ),
    );
  }
}

/// Single choice from a list.
Future<String?> showOptionSheet(
  BuildContext context, {
  required String title,
  required List<String> options,
  String? Function(String option)? subtitleOf,
}) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: Colors.white,
    builder: (BuildContext ctx) => ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(ctx).height * 0.75,
      ),
      child: _OptionList(title: title, options: options, subtitleOf: subtitleOf),
    ),
  );
}

/// A list to pick one from. A long one gets a search box, which also looks in
/// each option's second line, so "champaran" finds Bettiah.
class _OptionList extends StatefulWidget {
  const _OptionList({required this.title, required this.options, this.subtitleOf});

  final String title;
  final List<String> options;
  final String? Function(String option)? subtitleOf;

  @override
  State<_OptionList> createState() => _OptionListState();
}

class _OptionListState extends State<_OptionList> {
  static const int _searchFrom = 12;
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final String q = _query.trim().toLowerCase();
    final List<String> shown = q.isEmpty
        ? widget.options
        : widget.options.where((String o) {
            final String sub = widget.subtitleOf?.call(o) ?? '';
            return tr(o).toLowerCase().contains(q) || o.toLowerCase().contains(q) || sub.toLowerCase().contains(q);
          }).toList();
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          _SheetHeader(widget.title),
          if (widget.options.length > _searchFrom)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: TextField(
                key: const Key('option_search'),
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search_rounded),
                  hintText: tr('Search…'),
                ),
                onChanged: (String v) => setState(() => _query = v),
              ),
            ),
          const Divider(height: 1),
          Flexible(
            child: shown.isEmpty
                ? Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(tr('Nothing matches. Try another spelling.'), style: AppTheme.bodySmall),
                  )
                : ListView.separated(
                    shrinkWrap: true,
                    itemCount: shown.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (_, int i) {
                      final String? sub = widget.subtitleOf?.call(shown[i]);
                      return ListTile(
                        title: Text(tr(shown[i])),
                        subtitle: sub == null ? null : Text(sub, style: AppTheme.bodySmall),
                        onTap: () => Navigator.of(context).pop(shown[i]),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

/// Searchable university picker: up to [max] picks, grouped by country.
Future<List<String>?> showAlmaMaterSheet(
  BuildContext context, {
  required List<String> selected,
  int max = 2,
}) {
  return showModalBottomSheet<List<String>>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: Colors.white,
    builder: (_) => _AlmaMaterSheet(selected: selected, max: max),
  );
}

class _AlmaMaterSheet extends StatefulWidget {
  const _AlmaMaterSheet({required this.selected, required this.max});
  final List<String> selected;
  final int max;

  @override
  State<_AlmaMaterSheet> createState() => _AlmaMaterSheetState();
}

class _AlmaMaterSheetState extends State<_AlmaMaterSheet> {
  late final List<String> _picked = <String>[...widget.selected];
  String _query = '';

  void _toggle(String name) {
    setState(() {
      if (_picked.remove(name)) return;
      if (_picked.length < widget.max) _picked.add(name);
    });
  }

  Widget _row(String name) => CheckboxListTile(
        value: _picked.contains(name),
        title: Text(name),
        onChanged: (_) => _toggle(name),
      );

  @override
  Widget build(BuildContext context) {
    final String q = _query.toLowerCase();
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.82,
      child: SafeArea(
        child: Column(
          children: <Widget>[
            _SheetHeader(tr('Select Alma Mater')),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: TextField(
                key: const Key('alma_search'),
                decoration: InputDecoration(
                  prefixIcon: Icon(Icons.search_rounded),
                  hintText: tr('Search universities...'),
                ),
                onChanged: (String v) => setState(() => _query = v),
              ),
            ),
            Expanded(
              child: ListView(
                children: <Widget>[
                  _row(OptionLists.otherUniversity),
                  for (final MapEntry<String, List<String>> group
                      in OptionLists.universityGroups.entries) ...<Widget>[
                    if (group.value.any((String u) => u.toLowerCase().contains(q)))
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                        child: Text(
                          group.key,
                          style: AppTheme.ts(12.5, FontWeight.w800, color: AppTheme.brand),
                        ),
                      ),
                    for (final String u in group.value)
                      if (u.toLowerCase().contains(q)) _row(u),
                  ],
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
              child: Row(
                children: <Widget>[
                  Text(trArgs('{count}/{max} selected', <String, Object>{'count': _picked.length, 'max': widget.max}),
                      style: AppTheme.bodySmall),
                  const Spacer(),
                  FilledButton(
                    key: const Key('alma_done'),
                    onPressed: () => Navigator.of(context).pop(_picked),
                    child: Text(tr('Done')),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class PickedLocation {
  const PickedLocation(this.country, this.region, this.city);
  final String country;
  final String region;
  final String city;
}

/// Country → region → city picker, with coarse current location.
Future<PickedLocation?> showLocationSheet(
  BuildContext context, {
  required String title,
  PickedLocation? initial,
}) {
  return showModalBottomSheet<PickedLocation>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: Colors.white,
    builder: (_) => _LocationSheet(title: title, initial: initial),
  );
}

class _LocationSheet extends StatefulWidget {
  const _LocationSheet({required this.title, this.initial});
  final String title;
  final PickedLocation? initial;

  @override
  State<_LocationSheet> createState() => _LocationSheetState();
}

class _LocationSheetState extends State<_LocationSheet> {
  late String _country = widget.initial?.country ?? '';
  late String _region = widget.initial?.region ?? '';
  late String _city = widget.initial?.city ?? '';
  bool _locating = false;

  Future<void> _useCurrent() async {
    setState(() => _locating = true);
    try {
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        if (mounted) {
          showAppSnack(context, 'Location is off. Choose your city below.');
        }
        return;
      }
      final Position at = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.low),
      );
      final List<Placemark> places =
          await Geocoding().placemarkFromCoordinates(at.latitude, at.longitude);
      if (places.isEmpty || !mounted) return;
      setState(() {
        _country = places.first.country ?? '';
        _region = places.first.administrativeArea ?? '';
        _city = places.first.locality ?? places.first.subAdministrativeArea ?? '';
      });
    } on Object {
      if (mounted) {
        showAppSnack(context, 'Could not find your location. Choose it below.');
      }
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  Widget _row(IconData icon, String label, String value, String hint, VoidCallback? onTap) {
    final bool enabled = onTap != null;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppTheme.slate200),
          ),
          child: Row(
            children: <Widget>[
              Icon(icon, size: 19, color: enabled ? AppTheme.brand : AppTheme.slate400),
              const SizedBox(width: 10),
              Text(
                label,
                style: AppTheme.ts(
                  14.5,
                  FontWeight.w600,
                  color: enabled ? AppTheme.slate900 : AppTheme.slate400,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  value.isEmpty ? hint : value,
                  textAlign: TextAlign.end,
                  overflow: TextOverflow.ellipsis,
                  style: AppTheme.bodySmall,
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: AppTheme.slate400),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final Map<String, List<String>> regions =
        OptionLists.locations[_country] ?? const <String, List<String>>{};
    final List<String> cities = regions[_region] ?? const <String>[];
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          _SheetHeader(widget.title),
          const Divider(height: 1),
          TextButton.icon(
            onPressed: _locating ? null : _useCurrent,
            icon: const Icon(Icons.my_location_rounded, size: 18),
            label: Text(_locating ? tr('Finding you…') : tr('Use current location')),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              children: <Widget>[
                _row(Icons.public_rounded, 'Country', _country, tr('Select country'), () async {
                  final String? v = await showOptionSheet(
                    context,
                    title: tr('Country'),
                    options: OptionLists.locations.keys.toList(),
                  );
                  if (v != null) {
                    setState(() {
                      _country = v;
                      _region = '';
                      _city = '';
                    });
                  }
                }),
                _row(
                  Icons.map_outlined,
                  'State / Region',
                  _region,
                  tr('Select state or region'),
                  regions.isEmpty
                      ? null
                      : () async {
                          final String? v = await showOptionSheet(
                            context,
                            title: tr('State / Region'),
                            options: regions.keys.toList(),
                          );
                          if (v != null) {
                            setState(() {
                              _region = v;
                              _city = '';
                            });
                          }
                        },
                ),
                _row(
                  Icons.location_city_outlined,
                  'City',
                  _city,
                  tr('Select city'),
                  cities.isEmpty
                      ? null
                      : () async {
                          final String region = _region;
                          final String? v = await showOptionSheet(
                            context,
                            title: tr('City'),
                            options: cities,
                            subtitleOf: (String city) {
                              final String? district = OptionLists.districtOf(region, city);
                              return district == null
                                  ? null
                                  : trArgs('{name} district', <String, Object>{'name': district});
                            },
                          );
                          if (v != null) setState(() => _city = v);
                        },
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _city.isEmpty
                    ? null
                    : () => Navigator.of(context)
                        .pop(PickedLocation(_country, _region, _city)),
                child: Text(tr('Done')),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A searchable list to choose several from, up to [max]. Null when closed
/// without Done.
Future<List<String>?> showMultiOptionSheet(
  BuildContext context, {
  required String title,
  required List<String> options,
  required List<String> selected,
  required int max,
  String keyPrefix = 'multi',
}) {
  return showModalBottomSheet<List<String>>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: Colors.white,
    builder: (_) => _MultiOptionSheet(
      title: title, options: options, selected: selected, max: max, keyPrefix: keyPrefix,
    ),
  );
}

class _MultiOptionSheet extends StatefulWidget {
  const _MultiOptionSheet({
    required this.title,
    required this.options,
    required this.selected,
    required this.max,
    required this.keyPrefix,
  });
  final String title;
  final List<String> options;
  final List<String> selected;
  final int max;
  final String keyPrefix;

  @override
  State<_MultiOptionSheet> createState() => _MultiOptionSheetState();
}

class _MultiOptionSheetState extends State<_MultiOptionSheet> {
  late final List<String> _picked = <String>[...widget.selected];
  String _query = '';

  void _toggle(String option) {
    setState(() {
      if (_picked.remove(option)) return;
      if (_picked.length < widget.max) _picked.add(option);
    });
  }

  @override
  Widget build(BuildContext context) {
    final String q = _query.trim().toLowerCase();
    final List<String> shown = widget.options
        .where((String o) => o.toLowerCase().contains(q) || tr(o).toLowerCase().contains(q))
        .toList();
    final bool full = _picked.length >= widget.max;
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.82,
      child: SafeArea(
        child: Column(
          children: <Widget>[
            _SheetHeader(widget.title),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: TextField(
                key: Key('${widget.keyPrefix}_search'),
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search_rounded),
                  hintText: tr('Search'),
                ),
                onChanged: (String v) => setState(() => _query = v),
              ),
            ),
            Expanded(
              child: ListView(
                children: <Widget>[
                  for (final String o in shown)
                    CheckboxListTile(
                      key: Key('${widget.keyPrefix}_$o'),
                      value: _picked.contains(o),
                      title: Text(tr(o)),
                      // A full list still lets one be taken off.
                      enabled: _picked.contains(o) || !full,
                      onChanged: (_) => _toggle(o),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      trArgs('{count}/{max} selected', <String, Object>{'count': _picked.length, 'max': widget.max}),
                      overflow: TextOverflow.ellipsis,
                      style: AppTheme.bodySmall,
                    ),
                  ),
                  if (_picked.isNotEmpty)
                    TextButton(
                      key: Key('${widget.keyPrefix}_clear'),
                      onPressed: () => setState(_picked.clear),
                      child: Text(tr('Clear')),
                    ),
                  FilledButton(
                    key: Key('${widget.keyPrefix}_done'),
                    onPressed: () => Navigator.of(context).pop(_picked),
                    child: Text(tr('Done')),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
