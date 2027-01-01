import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import '../models/ward_profile.dart';
import '../theme/app_theme.dart';
import 'picker_sheets.dart';

/// The permanent and the current address, as city, state and country. Shared
/// by making a profile and Edit Profile. Members see the city and state only.
class AddressFields extends StatelessWidget {
  const AddressFields({
    super.key,
    required this.value,
    required this.onChanged,
    required this.label,
  });

  final WardProfile value;
  final ValueChanged<WardProfile> onChanged;

  /// The screen's own field label, so both screens look the same as before.
  final Widget Function(String text, bool required) label;

  @override
  Widget build(BuildContext context) {
    final WardProfile d = value;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        label(tr('Permanent address'), true),
        PickerField(
          key: const Key('pick_home'),
          icon: Icons.home_outlined,
          value: d.permanentAddress,
          hint: tr('City, state and country'),
          onTap: () async {
            final PickedLocation? p = await showLocationSheet(
              context,
              title: tr('Your permanent address'),
              initial: PickedLocation(d.country, d.homeState, d.city),
            );
            if (p != null) onChanged(d.copyWith(country: p.country, homeState: p.region, city: p.city));
          },
        ),
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(tr('Where your family home is. Members see the city and state only.'),
              style: AppTheme.bodySmall),
        ),
        label(tr('Current address'), !d.workSameAsHome),
        SwitchListTile(
          key: const Key('current_same_as_home'),
          contentPadding: EdgeInsets.zero,
          title: Text(tr('Same as permanent address')),
          subtitle: Text(tr('Turn off if you live somewhere else now, for work or study.'), style: AppTheme.bodySmall),
          value: d.workSameAsHome,
          onChanged: (bool on) => onChanged(on
              ? d.copyWith(workSameAsHome: true)
              // Start from the permanent address, as most change only the city.
              : d.copyWith(
                  workSameAsHome: false,
                  workCity: d.workCity == d.city ? '' : d.workCity,
                  currentCountry: d.currentCountry.isEmpty ? d.country : d.currentCountry,
                )),
        ),
        if (!d.workSameAsHome)
          PickerField(
            key: const Key('pick_work'),
            icon: Icons.location_city_outlined,
            value: d.workCity.isEmpty ? '' : d.currentAddress,
            hint: tr('Where you live now'),
            onTap: () async {
              final PickedLocation? p = await showLocationSheet(
                context,
                title: tr('Your current address'),
                initial: PickedLocation(d.currentCountry, d.currentState, d.workCity),
              );
              if (p != null) {
                onChanged(d.copyWith(currentCountry: p.country, currentState: p.region, workCity: p.city));
              }
            },
          ),
      ],
    );
  }
}
