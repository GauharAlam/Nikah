import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/backend.dart';
import '../l10n/app_strings.dart';
import '../models/agent_desk.dart';
import '../providers/app_store.dart';
import '../theme/app_theme.dart';
import '../widgets/app_buttons.dart';
import '../widgets/app_snacks.dart';
import '../widgets/frames.dart';
import '../widgets/menu_rows.dart';

/// Someone new whose number an agent wrote: who added them, what was written,
/// and what that agent would see. They say yes or no, and go on either way.
class AddedByScreen extends StatefulWidget {
  const AddedByScreen({super.key});

  @override
  State<AddedByScreen> createState() => _AddedByScreenState();
}

class _AddedByScreenState extends State<AddedByScreen> {
  bool _counts = false;
  bool? _sending;

  Future<void> _answer(bool agree) async {
    if (_sending != null) return;
    setState(() => _sending = agree);
    try {
      // The router goes on by itself once the question is answered.
      await context.read<AppStore>().answerAgentOffer(agree: agree, counts: _counts);
    } on Object catch (e) {
      if (mounted) showAppSnack(context, e is BackendException ? e.message : 'Something went wrong. Please try again.');
    } finally {
      if (mounted) setState(() => _sending = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppStore store = context.watchStore(const <StoreArea>{StoreArea.session});
    final AgentOffer? offer = store.agentOffer;
    // Answered: the next page is on its way.
    if (offer == null) return const Scaffold();

    Widget row(IconData icon, String label, String value) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 11),
          child: Row(
            children: <Widget>[
              Icon(icon, size: 20, color: AppTheme.brand),
              const SizedBox(width: 12),
              // Both may wrap on a small phone with large text.
              Expanded(flex: 2, child: Text(label, style: AppTheme.ts(13.5, FontWeight.w500, color: AppTheme.slate500))),
              const SizedBox(width: 12),
              Expanded(
                flex: 3,
                child: Text(value, textAlign: TextAlign.end, style: AppTheme.ts(14.5, FontWeight.w700, color: AppTheme.slate900)),
              ),
            ],
          ),
        );
    Widget point(IconData icon, Color color, String text) => Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Icon(icon, size: 19, color: color),
              const SizedBox(width: 10),
              Expanded(child: Text(text, style: AppTheme.ts(13.5, FontWeight.w500, color: AppTheme.slate700, height: 1.4))),
            ],
          ),
        );

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: <Widget>[
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(22, 22, 22, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    const Align(alignment: Alignment.centerLeft, child: IconTile(Icons.diversity_1_rounded, dark: true)),
                    const SizedBox(height: 14),
                    Text(
                      trArgs('{agent} added you to MyQalb', <String, Object>{'agent': offer.agent}),
                      key: const Key('added_by_title'),
                      style: AppTheme.serif(28, color: AppTheme.night, height: 1.18),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      tr('Nobody can see you yet. If you say yes, you fill in the rest and can change everything below.'),
                      style: AppTheme.ts(14, FontWeight.w500, color: AppTheme.slate600, height: 1.45),
                    ),
                    const SizedBox(height: 18),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: AppTheme.slate200),
                      ),
                      child: Column(
                        children: <Widget>[
                          row(Icons.person_outline_rounded, tr('Name'), offer.name),
                          const Divider(height: 1, color: AppTheme.slate200),
                          row(offer.groom ? Icons.face_6_outlined : Icons.face_3_outlined, tr('Profile of'),
                              offer.groom ? tr('Groom (a man)') : tr('Bride (a woman)')),
                          const Divider(height: 1, color: AppTheme.slate200),
                          row(Icons.location_city_outlined, tr('City'),
                              <String>[offer.city, offer.state].where((String s) => s.isNotEmpty).join(', ')),
                        ],
                      ),
                    ),
                    const SizedBox(height: 22),
                    Text(trArgs('If you say yes, {agent}', <String, Object>{'agent': offer.agent}),
                        style: AppTheme.ts(15, FontWeight.w800, color: AppTheme.slate900)),
                    const SizedBox(height: 11),
                    point(Icons.check_circle_outline_rounded, AppTheme.success, tr('sees if your profile is being filled in, checked or live')),
                    point(Icons.block_rounded, AppTheme.danger, tr('never sees your chats, photos, ID, or whom you like')),
                    point(Icons.block_rounded, AppTheme.danger, tr('cannot send or answer a proposal for you')),
                    const SizedBox(height: 6),
                    MenuGroup(children: <Widget>[
                      MenuSwitchRow(
                        key: const Key('added_by_counts'),
                        icon: Icons.numbers_rounded,
                        title: tr('Also show my numbers'),
                        subtitle: tr('How many proposals and matches I have. Never with whom.'),
                        value: _counts,
                        onChanged: (bool v) => setState(() => _counts = v),
                      ),
                    ]),
                    const SizedBox(height: 12),
                    Text(tr('You can change this later in Settings. If you say no, what they wrote is deleted.'), style: AppTheme.bodySmall),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 8, 22, 10),
              child: Column(
                children: <Widget>[
                  PrimaryButton(
                    key: const Key('added_by_yes'),
                    label: tr('Yes, go on'),
                    progress: _sending == true,
                    onPressed: _sending == null ? () => unawaited(_answer(true)) : null,
                  ),
                  const SizedBox(height: 4),
                  TextButton(
                    key: const Key('added_by_no'),
                    onPressed: _sending == null ? () => unawaited(_answer(false)) : null,
                    child: Text(_sending == false ? tr('Please wait…') : tr('No, I will make my own profile')),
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
