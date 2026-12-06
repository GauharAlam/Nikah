import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/app_strings.dart';
import '../models/ward_profile.dart';
import '../providers/app_store.dart';
import '../theme/app_theme.dart';
import '../widgets/how_to_use_sheet.dart';

/// The member's number and how it is shared.
class ContactDetailsScreen extends StatelessWidget {
  const ContactDetailsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final AppStore store = context.watch<AppStore>();
    final WardProfile? p = store.profile;
    return Scaffold(
      backgroundColor: AppTheme.paper,
      appBar: AppBar(
        title: Text(tr('Contact Details')),
        actions: <Widget>[
          IconButton(
            tooltip: tr('How to use'),
            icon: const Icon(Icons.help_outline_rounded),
            onPressed: () => showHowToUseSheet(context, store),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: <Widget>[
          ListTile(
            leading: const Icon(Icons.phone_outlined),
            title: Text(tr('Contact number')),
            subtitle: Text(p?.e164Phone.isEmpty ?? true ? tr('Not added') : p!.e164Phone),
          ),
          ListTile(
            leading: Icon(Icons.swap_horiz_rounded),
            title: Text(tr('Sharing preference')),
            subtitle: Text(
              p?.e164Phone.isEmpty ?? true
                  ? tr('Manual approval. Without a number, your email is shared only when you accept a request.')
                  : tr('Manual approval. Your number is shared only when you accept a request.'),
            ),
          ),
        ],
      ),
    );
  }
}
