// Quick start: the few details needed to look around Nikah before making a
// full profile. Name, email, a verified mobile number, who they are looking
// for, and who the profile is for. The full profile form starts from these.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../app_router.dart';
import '../l10n/app_strings.dart';
import '../models/ward_profile.dart';
import '../providers/app_store.dart';
import '../theme/app_theme.dart';
import '../widgets/app_inputs.dart';
import '../widgets/app_snacks.dart';
import '../widgets/arch.dart';

class QuickStartScreen extends StatefulWidget {
  const QuickStartScreen({super.key});

  @override
  State<QuickStartScreen> createState() => _QuickStartScreenState();
}

class _QuickStartScreenState extends State<QuickStartScreen> {
  final GlobalKey<FormState> _form = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _email;
  Gender? _seeking;
  String _forWhom = 'self';
  bool _saving = false;
  bool _tried = false;

  static final RegExp _emailPattern = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]{2,}$');

  @override
  void initState() {
    super.initState();
    final WardProfile p = context.read<AppStore>().profile ?? const WardProfile();
    _name = TextEditingController(text: p.displayName);
    _email = TextEditingController(text: p.email);
    // A profile for a man looks for a bride.
    if (p.hasGender) _seeking = p.gender == Gender.male ? Gender.female : Gender.male;
    _forWhom = p.managedBy == 'family' ? 'family' : 'self';
  }

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    super.dispose();
  }

  Future<void> _continue(AppStore store) async {
    setState(() => _tried = true);
    final bool phoneOk = store.verifiedPhone.isNotEmpty;
    if (!(_form.currentState?.validate() ?? false) || _seeking == null || !phoneOk) {
      if (!phoneOk) showAppSnack(context, tr('Verify your mobile number to continue.'));
      return;
    }
    setState(() => _saving = true);
    final WardProfile current = store.profile ?? const WardProfile();
    try {
      await store.saveDraft(current.copyWith(
        displayName: _name.text.trim(),
        email: _email.text.trim(),
        // Looking for a bride means the profile is a groom's.
        gender: _seeking == Gender.female ? Gender.male : Gender.female,
        hasGender: true,
        managedBy: _forWhom,
        quickStart: true,
      ));
      if (mounted) context.go(AppRoutes.homeDiscovery);
    } on Object {
      if (mounted) showAppSnack(context, tr('Could not save. Check your connection and try again.'));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppStore store = context.watchStore(const <StoreArea>{StoreArea.session, StoreArea.profile});
    final String phone = store.verifiedPhone;

    Widget choice(String key, String label, bool selected, VoidCallback onTap) => Expanded(
          child: Material(
            color: selected ? AppTheme.night : Colors.white,
            shape: StadiumBorder(side: BorderSide(color: selected ? AppTheme.night : AppTheme.slate300)),
            child: InkWell(
              key: Key(key),
              customBorder: const StadiumBorder(),
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 13),
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  style: AppTheme.ts(14, FontWeight.w700, color: selected ? AppTheme.gold : AppTheme.slate700),
                ),
              ),
            ),
          ),
        );

    return Scaffold(
      backgroundColor: AppTheme.paper,
      body: SafeArea(
        child: Form(
          key: _form,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(22, 18, 22, 28),
            children: <Widget>[
              Align(
                alignment: Alignment.centerLeft,
                child: ArchFrame(
                  point: 0.3,
                  borderColor: AppTheme.goldAccent,
                  child: Container(
                    width: 44,
                    height: 56,
                    color: AppTheme.night,
                    alignment: const Alignment(0, 0.4),
                    child: const Icon(Icons.waving_hand_outlined, size: 20, color: AppTheme.goldAccent),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(tr('Welcome to Nikah'), style: AppTheme.serif(30, color: AppTheme.night, height: 1.15)),
              const SizedBox(height: 6),
              Text(
                tr('A few details and you can look around. You make your full profile when you are ready.'),
                style: AppTheme.ts(13.5, FontWeight.w500, color: AppTheme.slate500, height: 1.45),
              ),
              const SizedBox(height: 22),
              AppTextField(
                key: const Key('quick_name'),
                label: tr('Name'),
                hint: tr('Full name of the person seeking marriage'),
                controller: _name,
                icon: Icons.person_outline_rounded,
                textInputAction: TextInputAction.next,
                inputFormatters: <TextInputFormatter>[LengthLimitingTextInputFormatter(80)],
                validator: (String? v) => (v ?? '').trim().length < 2 ? tr('Enter a name.') : null,
              ),
              const SizedBox(height: 12),
              AppTextField(
                key: const Key('quick_email'),
                label: tr('Email'),
                hint: 'name@example.com',
                controller: _email,
                icon: Icons.mail_outline_rounded,
                keyboardType: TextInputType.emailAddress,
                inputFormatters: <TextInputFormatter>[LengthLimitingTextInputFormatter(120)],
                validator: (String? v) => _emailPattern.hasMatch((v ?? '').trim()) ? null : tr('Enter a valid email address.'),
              ),
              const SizedBox(height: 12),
              _PhoneRow(phone: phone, missing: _tried && phone.isEmpty),
              const SizedBox(height: 22),
              Text(tr('I am looking for'), style: AppTheme.ts(13, FontWeight.w700, color: AppTheme.slate700)),
              const SizedBox(height: 8),
              Row(
                children: <Widget>[
                  choice('quick_bride', tr('A bride'), _seeking == Gender.female, () => setState(() => _seeking = Gender.female)),
                  const SizedBox(width: 10),
                  choice('quick_groom', tr('A groom'), _seeking == Gender.male, () => setState(() => _seeking = Gender.male)),
                ],
              ),
              if (_tried && _seeking == null)
                Padding(
                  padding: const EdgeInsets.only(top: 6, left: 4),
                  child: Text(tr('Choose one.'), style: AppTheme.ts(12, FontWeight.w600, color: AppTheme.danger)),
                ),
              const SizedBox(height: 20),
              Text(tr('This profile is for'), style: AppTheme.ts(13, FontWeight.w700, color: AppTheme.slate700)),
              const SizedBox(height: 8),
              Row(
                children: <Widget>[
                  choice('quick_self', tr('Myself'), _forWhom == 'self', () => setState(() => _forWhom = 'self')),
                  const SizedBox(width: 10),
                  choice('quick_family', tr('A family member'), _forWhom == 'family', () => setState(() => _forWhom = 'family')),
                ],
              ),
              const SizedBox(height: 28),
              FilledButton(
                key: const Key('quick_continue'),
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(54)),
                onPressed: _saving ? null : () => unawaited(_continue(store)),
                child: Text(_saving ? tr('Please wait…') : tr('Continue')),
              ),
              const SizedBox(height: 12),
              Text(
                tr('Your email and number are never shown to other members.'),
                textAlign: TextAlign.center,
                style: AppTheme.ts(12, FontWeight.w500, color: AppTheme.slate500),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The verified mobile number, or the way to verify one (Google sign-ins have none).
class _PhoneRow extends StatelessWidget {
  const _PhoneRow({required this.phone, required this.missing});

  final String phone;
  final bool missing;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('quick_phone'),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: missing ? AppTheme.danger : AppTheme.slate200),
      ),
      child: Row(
        children: <Widget>[
          Icon(phone.isEmpty ? Icons.phone_outlined : Icons.verified_rounded,
              size: 20, color: phone.isEmpty ? AppTheme.slate500 : AppTheme.success),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(tr('Mobile number'), style: AppTheme.ts(11.5, FontWeight.w700, color: AppTheme.slate500)),
                Text(
                  phone.isEmpty ? tr('Not verified yet') : phone,
                  style: AppTheme.ts(14.5, FontWeight.w700, color: AppTheme.slate900),
                ),
              ],
            ),
          ),
          if (phone.isEmpty)
            TextButton(
              key: const Key('quick_verify_phone'),
              onPressed: () => context.push(AppRoutes.verifyPhone),
              child: Text(tr('Verify')),
            ),
        ],
      ),
    );
  }
}
