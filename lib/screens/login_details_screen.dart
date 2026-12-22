// The email and password of the account. Everyone passes here once (see
// LoginStep): someone who joined with an email opens the link we sent, and
// someone who joined with Google or a phone chooses an email and a password.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../app_router.dart';
import '../data/backend.dart';
import '../l10n/app_strings.dart';
import '../providers/app_store.dart';
import '../theme/app_theme.dart';
import '../widgets/app_buttons.dart';
import '../widgets/app_card.dart';
import '../widgets/app_inputs.dart';
import '../widgets/app_snacks.dart';
import 'email_signin_screen.dart';

class LoginDetailsScreen extends StatefulWidget {
  const LoginDetailsScreen({super.key, this.fromSettings = false});

  /// Opened by choice, so it can be left.
  final bool fromSettings;

  @override
  State<LoginDetailsScreen> createState() => _LoginDetailsScreenState();
}

class _LoginDetailsScreenState extends State<LoginDetailsScreen> with WidgetsBindingObserver {
  static const int _resendSeconds = 45;

  final GlobalKey<FormState> _form = GlobalKey<FormState>();
  late final TextEditingController _email;
  final TextEditingController _password = TextEditingController();
  Timer? _timer;
  int _cooldown = 0;
  bool _busy = false;
  String? _error;
  String? _good;

  /// The address a link went to, while we wait for it to be opened.
  String? _sentTo;

  /// They joined with an email and a password: only the link is missing.
  late final bool _proving;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final AppStore store = context.read<AppStore>();
    _proving = store.loginStep == LoginStep.proveEmail;
    _email = TextEditingController(text: store.loginEmail.isNotEmpty ? store.loginEmail : store.profile?.email ?? '');
    if (_proving) {
      _sentTo = store.unprovedEmail;
      // After the first frame, because it changes what is on the page.
      WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(_run(_send)));
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  /// Back from their email app: most likely they opened the link.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _sentTo != null) unawaited(_run((AppStore s) => _check(s, quiet: true)));
  }

  Future<void> _run(Future<void> Function(AppStore store) action) async {
    if (_busy || !mounted) return;
    setState(() {
      _busy = true;
      _error = null;
      _good = null;
    });
    try {
      await action(context.read<AppStore>());
    } on BackendException catch (e) {
      if (mounted) setState(() => _error = tr(e.message));
    } on Object {
      if (mounted) setState(() => _error = tr('Something went wrong. Please try again.'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _startCooldown() {
    _timer?.cancel();
    _cooldown = _resendSeconds;
    _timer = Timer.periodic(const Duration(seconds: 1), (Timer t) {
      if (_cooldown <= 1) t.cancel();
      if (mounted) setState(() => _cooldown--);
    });
  }

  /// Sends the link, or saves at once when the address needs none.
  Future<void> _send(AppStore store) async {
    if (_proving) {
      await store.sendEmailProof();
    } else {
      final String email = _email.text.trim().toLowerCase();
      if (store.loginEmail == email || !await store.sendLoginEmailLink(email)) return _check(store);
      _sentTo = email;
    }
    if (mounted) setState(_startCooldown);
  }

  Future<void> _check(AppStore store, {bool quiet = false}) async {
    final bool done = _proving ? await store.checkEmailProof() : await store.setLoginPassword(_password.text);
    if (!mounted) return;
    if (!done) {
      if (!quiet) setState(() => _error = tr('The link is not opened yet. Look in your email, and in spam.'));
      return;
    }
    TextInput.finishAutofillContext();
    if (widget.fromSettings) {
      showSuccessSnack(context, 'Saved. You can sign in with your email and password now.');
      context.pop();
    }
    // Otherwise the router moves on when the new sign-in arrives.
  }

  void _submit() {
    if (_form.currentState?.validate() ?? false) unawaited(_run(_send));
  }

  Future<void> _sendReset(AppStore store) async {
    await store.sendPasswordLink(store.loginEmail);
    if (mounted) setState(() => _good = tr('We sent you a link to choose a new password. Check spam too.'));
  }

  List<Widget> _messages() => <Widget>[
        if (_error != null) LoginMessage(_error!, key: const Key('login_error')),
        if (_good != null) LoginMessage(_good!, key: const Key('login_good'), good: true),
      ];

  /// The link is on its way.
  List<Widget> _waiting() => <Widget>[
        LoginHeader(
          icon: Icons.mark_email_unread_outlined,
          title: tr('Check your email'),
          text: trArgs('Open the link we send to {email}, then come back here.', <String, Object>{'email': _sentTo!}),
        ),
        const SizedBox(height: 22),
        AppCard(
          radius: 20,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              _Point(Icons.touch_app_outlined, tr('Tap the link in the email')),
              _Point(Icons.report_gmailerrorred_rounded, tr('Not there? Look in spam')),
              _Point(Icons.lock_outline_rounded, tr('It proves the email is yours, so nobody else can open your account'), last: true),
            ],
          ),
        ),
        ..._messages(),
        const SizedBox(height: 22),
        PrimaryButton(
          key: const Key('login_link_opened'),
          label: _busy ? tr('Please wait…') : tr('I opened the link'),
          progress: _busy,
          onPressed: _busy ? null : () => unawaited(_run(_check)),
        ),
        const SizedBox(height: 4),
        TextButton(
          key: const Key('login_resend'),
          onPressed: _busy || _cooldown > 0 ? null : () => unawaited(_run(_send)),
          child: Text(_cooldown > 0 ? trArgs('Send again in {s}s', <String, Object>{'s': _cooldown}) : tr('Send again')),
        ),
        if (!_proving)
          TextButton(
            key: const Key('login_change_email'),
            onPressed: _busy
                ? null
                : () => setState(() {
                      _sentTo = null;
                      _error = null;
                    }),
            child: Text(tr('Use a different email')),
          ),
      ];

  List<Widget> _choose(AppStore store) {
    final bool proved = store.loginEmail.isNotEmpty;
    return <Widget>[
      LoginHeader(
        icon: Icons.key_outlined,
        title: tr('Set your email and password'),
        text: widget.fromSettings
            ? tr('Then you can sign in with them too. Google and your phone number still work.')
            : tr('Every account needs them, once. Then sign in as you like: email, Google or your phone number.'),
      ),
      const SizedBox(height: 24),
      AppTextField(
        key: const Key('login_email'),
        label: tr('Email (your username)'),
        hint: 'name@example.com',
        controller: _email,
        icon: proved ? Icons.verified_outlined : Icons.mail_outline_rounded,
        readOnly: proved,
        keyboardType: TextInputType.emailAddress,
        textInputAction: TextInputAction.next,
        autofillHints: const <String>[AutofillHints.username, AutofillHints.email],
        inputFormatters: <TextInputFormatter>[LengthLimitingTextInputFormatter(120)],
        validator: emailProblem,
      ),
      const SizedBox(height: 14),
      PasswordField(
        key: const Key('login_password'),
        label: tr('Password'),
        hint: trArgs('At least {n} characters', <String, Object>{'n': kPasswordMin}),
        controller: _password,
        textInputAction: TextInputAction.done,
        autofillHints: const <String>[AutofillHints.newPassword],
        validator: newPasswordProblem,
        onSubmitted: _submit,
      ),
      ..._messages(),
      const SizedBox(height: 22),
      PrimaryButton(
        key: const Key('login_submit'),
        label: _busy ? tr('Please wait…') : (proved ? tr('Save and continue') : tr('Send me the link')),
        progress: _busy,
        onPressed: _busy ? null : _submit,
      ),
      const SizedBox(height: 12),
      Text(
        tr('Your email and number are never shown to other members.'),
        textAlign: TextAlign.center,
        style: AppTheme.ts(12, FontWeight.w500, color: AppTheme.slate500),
      ),
    ];
  }

  /// From Settings, with both set already.
  List<Widget> _set(AppStore store) => <Widget>[
        LoginHeader(
          icon: Icons.verified_user_outlined,
          title: tr('Email and password'),
          text: trArgs('You sign in with {email}.', <String, Object>{'email': store.loginEmail}),
        ),
        ..._messages(),
        const SizedBox(height: 22),
        PrimaryButton(
          key: const Key('login_change_password'),
          label: _busy ? tr('Please wait…') : tr('Email me a link to change my password'),
          progress: _busy,
          onPressed: _busy ? null : () => unawaited(_run(_sendReset)),
        ),
      ];

  @override
  Widget build(BuildContext context) {
    final AppStore store = context.watchStore(const <StoreArea>{StoreArea.session});
    return Scaffold(
      backgroundColor: AppTheme.paper,
      appBar: widget.fromSettings ? AppBar() : null,
      body: SafeArea(
        child: Form(
          key: _form,
          child: AutofillGroup(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(22, widget.fromSettings ? 4 : 26, 22, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  if (_sentTo != null)
                    ..._waiting()
                  else if (widget.fromSettings && store.hasPassword)
                    ..._set(store)
                  else
                    ..._choose(store),
                  if (!widget.fromSettings) ...<Widget>[
                    const SizedBox(height: 18),
                    const Divider(height: 1, color: AppTheme.slate200),
                    const SizedBox(height: 6),
                    // Our team can be written to only by an account the server answers.
                    if (!_proving)
                      TextButton.icon(
                        key: const Key('login_support'),
                        onPressed: () => context.push(AppRoutes.support),
                        icon: const Icon(Icons.support_agent_rounded, size: 19),
                        label: Text(tr('Need help? Chat with our team')),
                      ),
                    TextButton(
                      key: const Key('login_sign_out'),
                      onPressed: _busy ? null : store.signOut,
                      child: Text(tr('Use another account')),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Point extends StatelessWidget {
  const _Point(this.icon, this.text, {this.last = false});

  final IconData icon;
  final String text;
  final bool last;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: last ? 0 : 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(icon, size: 20, color: AppTheme.brand),
          const SizedBox(width: 12),
          Expanded(child: Text(text, style: AppTheme.ts(13.5, FontWeight.w600, color: AppTheme.slate700, height: 1.4))),
        ],
      ),
    );
  }
}
