import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../data/backend.dart';
import '../l10n/app_strings.dart';
import '../models/partner_prefs.dart';
import '../providers/app_store.dart';
import '../theme/app_theme.dart';
import '../widgets/app_buttons.dart';
import '../widgets/app_snacks.dart';
import '../widgets/partner_prefs_fields.dart';

/// Who the member is looking for. Private, and live as soon as it is saved.
class PartnerPreferencesScreen extends StatefulWidget {
  const PartnerPreferencesScreen({super.key});

  @override
  State<PartnerPreferencesScreen> createState() => _PartnerPreferencesScreenState();
}

class _PartnerPreferencesScreenState extends State<PartnerPreferencesScreen> {
  late PartnerPrefs _saved;
  late PartnerPrefs _draft;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _saved = context.read<AppStore>().profile?.partnerPrefs ?? const PartnerPrefs();
    _draft = _saved;
  }

  Future<void> _save() async {
    setState(() => _busy = true);
    try {
      await context.read<AppStore>().updatePartnerPrefs(_draft);
      if (!mounted) return;
      _saved = _draft;
      showSuccessSnack(context, tr('Preferences saved. Your introductions are being refreshed.'));
      if (context.canPop()) context.pop();
    } on BackendException catch (e) {
      if (mounted) showAppSnack(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool changed = _draft != _saved;
    return Scaffold(
      backgroundColor: AppTheme.canvas,
      appBar: AppBar(
        title: Text(tr('Partner preferences')),
        actions: <Widget>[
          if (!_draft.isEmpty)
            TextButton(
              key: const Key('partner_prefs_clear'),
              onPressed: _busy ? null : () => setState(() => _draft = const PartnerPrefs()),
              child: Text(tr('Clear all'), style: AppTheme.ts(13, FontWeight.w800, color: AppTheme.slate700)),
            ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          children: <Widget>[
            Text(
              tr('Introductions are chosen from these, best matches first.'),
              style: AppTheme.bodySmall,
            ),
            PartnerPrefsFields(value: _draft, onChanged: (PartnerPrefs v) => setState(() => _draft = v)),
            const SizedBox(height: 22),
            PrimaryButton(
              key: const Key('partner_prefs_save'),
              label: _busy ? tr('Saving…') : tr('Save'),
              icon: Icons.check_rounded,
              progress: _busy,
              onPressed: changed && !_busy ? _save : null,
            ),
          ],
        ),
      ),
    );
  }
}
