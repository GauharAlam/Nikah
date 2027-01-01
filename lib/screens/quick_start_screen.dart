// Quick start: the few details needed to look around MyQalb before making a
// full profile. Name, email, a verified mobile number when that is switched on
// (otherwise optional), who they are looking for, who the profile is for, and
// that person's date of birth. Someone too young to marry goes no further. The
// full profile form starts from these.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../app_router.dart';
import '../data/backend.dart';
import '../l10n/app_strings.dart';
import '../models/ward_profile.dart';
import '../providers/app_store.dart';
import '../theme/app_theme.dart';
import '../widgets/profile_form.dart';
import '../widgets/app_inputs.dart';
import '../widgets/app_snacks.dart';
import '../widgets/frames.dart';
import '../widgets/picker_sheets.dart';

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
  DateTime? _born;

  /// They asked to go on, and the person is too young to marry.
  bool _tooYoung = false;

  /// Started before the date of birth was asked here, so only that is missing.
  bool _returning = false;

  @override
  void initState() {
    super.initState();
    final WardProfile p = context.read<AppStore>().profile ?? const WardProfile();
    _name = TextEditingController(text: p.displayName);
    _email = TextEditingController(text: p.email);
    // A profile for a man looks for a bride.
    if (p.hasGender) _seeking = p.gender == Gender.male ? Gender.female : Gender.male;
    _forWhom = p.managedBy == 'family' ? 'family' : 'self';
    _born = p.dateOfBirth;
    _returning = p.quickStart;
    _tooYoung = p.quickStart && _born != null && !context.read<AppStore>().oldEnough(p);
  }

  /// A changed answer is looked at again only when they ask to go on.
  void _answer(VoidCallback change) => setState(() {
        change();
        _tooYoung = false;
      });

  Future<void> _pickBorn() async {
    FocusScope.of(context).unfocus();
    final DateTime? picked = await pickBirthDate(context, _born);
    if (picked != null && mounted) _answer(() => _born = picked);
  }

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    super.dispose();
  }

  Future<void> _continue(AppStore store) async {
    setState(() => _tried = true);
    final bool phoneOk = !store.requirePhone || store.verifiedPhone.isNotEmpty;
    if (!(_form.currentState?.validate() ?? false) || _seeking == null || _born == null || !phoneOk) {
      if (!phoneOk) showAppSnack(context, tr('Verify your mobile number to continue.'));
      return;
    }
    final WardProfile next = (store.profile ?? const WardProfile()).copyWith(
      displayName: _name.text.trim(),
      // Kept in small letters, so a later Google sign-in with it can find this account.
      email: _email.text.trim().toLowerCase(),
      // Looking for a bride means the profile is a groom's.
      gender: _seeking == Gender.female ? Gender.male : Gender.female,
      hasGender: true,
      managedBy: _forWhom,
      dateOfBirth: _born,
      quickStart: true,
    );
    // Nothing about someone too young is saved.
    if (!store.oldEnough(next)) {
      setState(() => _tooYoung = true);
      return;
    }
    setState(() => _saving = true);
    try {
      await store.saveDraft(next);
      if (mounted) context.go(_returning ? AppRoutes.homeDiscovery : AppRoutes.registered);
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

    // A tile with an icon over its label; the chosen one turns midnight.
    Widget choice(String key, String label, IconData icon, bool selected, VoidCallback onTap, {String? sub}) => Expanded(
          child: Semantics(
            selected: selected,
            button: true,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              decoration: BoxDecoration(
                color: selected ? AppTheme.night : Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: selected ? AppTheme.night : AppTheme.slate200, width: 1.4),
                boxShadow: selected
                    ? <BoxShadow>[BoxShadow(color: AppTheme.night.withValues(alpha: 0.18), blurRadius: 16, offset: const Offset(0, 6))]
                    : null,
              ),
              child: Material(
                type: MaterialType.transparency,
                child: InkWell(
                  key: Key(key),
                  borderRadius: BorderRadius.circular(20),
                  onTap: onTap,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
                    child: Column(
                      children: <Widget>[
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: selected ? Colors.white.withValues(alpha: 0.1) : AppTheme.brandSoft,
                          ),
                          child: Icon(icon, size: 26, color: selected ? AppTheme.gold : AppTheme.brand),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          label,
                          textAlign: TextAlign.center,
                          style: AppTheme.ts(14, FontWeight.w700, color: selected ? AppTheme.gold : AppTheme.slate800),
                        ),
                        if (sub != null)
                          Text(
                            sub,
                            textAlign: TextAlign.center,
                            style: AppTheme.ts(12.5, FontWeight.w600,
                                color: selected ? Colors.white.withValues(alpha: 0.75) : AppTheme.slate500),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );

    return Scaffold(
      body: SafeArea(
        child: Form(
          key: _form,
          // Short enough to build at once, so Continue always exists.
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(22, 18, 22, 28),
            child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              const Align(
                alignment: Alignment.centerLeft,
                child: IconTile(Icons.waving_hand_outlined, dark: true),
              ),
              const SizedBox(height: 14),
              Text(tr('Welcome to MyQalb'), style: AppTheme.serif(30, color: AppTheme.night, height: 1.15)),
              const SizedBox(height: 6),
              Text(
                _returning
                    ? tr('We now ask everyone for a date of birth. Add it below to go on.')
                    : tr('A few details and you can look around. You make your full profile when you are ready.'),
                style: AppTheme.ts(13.5, FontWeight.w500, color: AppTheme.slate500, height: 1.45),
              ),
              if (store.existingAccount != null) ...<Widget>[
                const SizedBox(height: 18),
                _ExistingAccountCard(found: store.existingAccount!),
              ],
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
                validator: emailProblem,
              ),
              const SizedBox(height: 12),
              _PhoneRow(phone: phone, required: store.requirePhone, missing: _tried && store.requirePhone && phone.isEmpty),
              const SizedBox(height: 22),
              Text(tr('I am looking for'), style: AppTheme.ts(13, FontWeight.w700, color: AppTheme.slate700)),
              const SizedBox(height: 8),
              Row(
                children: <Widget>[
                  choice('quick_bride', tr('A bride'), Icons.face_3_outlined, _seeking == Gender.female,
                      () => _answer(() => _seeking = Gender.female), sub: tr('Ladki · a woman')),
                  const SizedBox(width: 12),
                  choice('quick_groom', tr('A groom'), Icons.face_6_outlined, _seeking == Gender.male,
                      () => _answer(() => _seeking = Gender.male), sub: tr('Ladka · a man')),
                ],
              ),
              // Says it the other way round too: whose profile this is.
              GenderNote(gender: _seeking == null ? null : (_seeking == Gender.female ? Gender.male : Gender.female)),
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
                  choice('quick_self', tr('Myself'), Icons.person_outline_rounded, _forWhom == 'self', () => setState(() => _forWhom = 'self')),
                  const SizedBox(width: 12),
                  choice('quick_family', tr('A family member'), Icons.family_restroom_rounded, _forWhom == 'family', () => setState(() => _forWhom = 'family')),
                ],
              ),
              const SizedBox(height: 20),
              Text(
                _forWhom == 'family' ? tr('Date of birth of the person getting married') : tr('Your date of birth'),
                style: AppTheme.ts(13, FontWeight.w700, color: AppTheme.slate700),
              ),
              const SizedBox(height: 8),
              PickerField(
                key: const Key('quick_dob'),
                icon: Icons.cake_outlined,
                value: birthDateText(_born),
                hint: tr('Select the date of birth'),
                onTap: () => unawaited(_pickBorn()),
              ),
              Padding(
                padding: const EdgeInsets.only(top: 6, left: 4),
                child: _tried && _born == null
                    ? Text(tr('Choose the date of birth.'), style: AppTheme.ts(12, FontWeight.w600, color: AppTheme.danger))
                    : Text(tr('Members see the age, never the date.'), style: AppTheme.ts(12, FontWeight.w500, color: AppTheme.slate500)),
              ),
              if (_tooYoung) ...<Widget>[
                const SizedBox(height: 16),
                _TooYoungCard(rule: store.ageRule, onLogOut: store.signOut),
              ],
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
              const SizedBox(height: 18),
              const Divider(height: 1, color: AppTheme.slate200),
              const SizedBox(height: 12),
              // A father or brother who came only to help needs none of the above.
              OutlinedButton.icon(
                key: const Key('have_family_code'),
                style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(50)),
                onPressed: () => context.push(AppRoutes.familyView),
                icon: const Icon(Icons.family_restroom_rounded, size: 19),
                label: Text(tr('I have a family code')),
              ),
              const SizedBox(height: 6),
              Text(
                tr('For a wali or parent who was invited by a family member.'),
                textAlign: TextAlign.center,
                style: AppTheme.ts(12, FontWeight.w500, color: AppTheme.slate500),
              ),
            ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Shown in place of going on when the person is too young to marry, with the
/// two ways to leave.
class _TooYoungCard extends StatelessWidget {
  const _TooYoungCard({required this.rule, required this.onLogOut});
  final String rule;
  final VoidCallback onLogOut;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: Container(
        key: const Key('quick_too_young'),
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 6),
        decoration: BoxDecoration(color: AppTheme.dangerBg, borderRadius: BorderRadius.circular(16)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Icon(Icons.info_outline_rounded, size: 20, color: AppTheme.danger),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(rule, style: AppTheme.ts(13.5, FontWeight.w700, color: AppTheme.danger, height: 1.4)),
                      const SizedBox(height: 4),
                      Text(
                        tr('You cannot use MyQalb yet. Our team also checks the date on the ID.'),
                        style: AppTheme.ts(12.5, FontWeight.w500, color: AppTheme.slate700, height: 1.4),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            Wrap(
              alignment: WrapAlignment.end,
              children: <Widget>[
                TextButton(key: const Key('quick_log_out'), onPressed: onLogOut, child: Text(tr('Log out'))),
                TextButton(
                  key: const Key('quick_delete'),
                  onPressed: () => context.push(AppRoutes.deleteAccount),
                  child: Text(tr('Delete Account')),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// The verified mobile number, or the way to verify one (Google sign-ins have
/// none). Optional unless [required].
class _PhoneRow extends StatelessWidget {
  const _PhoneRow({required this.phone, required this.required, required this.missing});

  final String phone;
  final bool required;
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
                Text(
                  required || phone.isNotEmpty ? tr('Mobile number') : tr('Mobile number (optional)'),
                  style: AppTheme.ts(11.5, FontWeight.w700, color: AppTheme.slate500),
                ),
                Text(
                  phone.isEmpty ? (required ? tr('Not verified yet') : tr('Not added')) : phone,
                  style: AppTheme.ts(14.5, FontWeight.w700, color: AppTheme.slate900),
                ),
              ],
            ),
          ),
          if (phone.isEmpty)
            TextButton(
              key: const Key('quick_verify_phone'),
              onPressed: () => context.push(AppRoutes.verifyPhone),
              child: Text(required ? tr('Verify') : tr('Add')),
            ),
        ],
      ),
    );
  }
}

/// Shown when this new account looks like a second one made by mistake: the
/// person already has an account, made with their mobile number (or another
/// Google address), with this email on it.
class _ExistingAccountCard extends StatefulWidget {
  const _ExistingAccountCard({required this.found});

  final ExistingAccount found;

  @override
  State<_ExistingAccountCard> createState() => _ExistingAccountCardState();
}

class _ExistingAccountCardState extends State<_ExistingAccountCard> {
  bool _busy = false;

  Future<void> _go() async {
    final AppStore store = context.read<AppStore>();
    final GoRouter router = GoRouter.of(context);
    setState(() => _busy = true);
    try {
      await store.useExistingAccount();
      if (widget.found.byPhone) {
        router.go(AppRoutes.landing);
        unawaited(router.push(AppRoutes.signIn));
      }
    } on Object {
      if (mounted) {
        setState(() => _busy = false);
        showAppSnack(context, tr('Something went wrong. Please try again.'));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool phone = widget.found.byPhone;
    return Container(
      key: const Key('existing_account'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.brandSoft,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppTheme.brand.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Icon(Icons.manage_accounts_rounded, color: AppTheme.brand),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  tr('You already have an account'),
                  style: AppTheme.ts(15.5, FontWeight.w800, color: AppTheme.slate900),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            trArgs(
              phone
                  ? 'It was made with the mobile number {hint}. Sign in with it to see your profile.'
                  : 'It was made with Google ({hint}). Sign in with it to see your profile.',
              <String, Object>{'hint': widget.found.hint},
            ),
            style: AppTheme.ts(13.5, FontWeight.w500, color: AppTheme.slate700, height: 1.4),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            key: const Key('existing_account_go'),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(46),
              shape: const StadiumBorder(),
            ),
            onPressed: _busy ? null : _go,
            icon: Icon(phone ? Icons.phone_outlined : Icons.g_mobiledata_rounded),
            label: Text(
              _busy
                  ? tr('Please wait…')
                  : phone
                      ? tr('Sign in with my mobile number')
                      : tr('Continue with Google'),
            ),
          ),
        ],
      ),
    );
  }
}
