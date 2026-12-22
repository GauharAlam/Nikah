// Creating an account, or signing in: Google, a phone number, or an email and a
// password. The router moves on once signed in; a new account made with an
// email proves it on the next page.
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
import '../widgets/app_inputs.dart';
import '../widgets/arch.dart';
import '../widgets/google_logo.dart';

/// For the validator of a field where a new password is chosen.
String? newPasswordProblem(String? v) =>
    (v ?? '').length < kPasswordMin ? trArgs('Use at least {n} characters.', <String, Object>{'n': kPasswordMin}) : null;

/// The small arch, title and line at the top of the pages about signing in.
class LoginHeader extends StatelessWidget {
  const LoginHeader({super.key, required this.icon, required this.title, required this.text});

  final IconData icon;
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        ArchFrame(
          point: 0.3,
          borderColor: AppTheme.goldAccent,
          child: Container(
            width: 52,
            height: 66,
            color: AppTheme.night,
            alignment: const Alignment(0, 0.4),
            child: Icon(icon, size: 23, color: AppTheme.goldAccent),
          ),
        ),
        const SizedBox(height: 16),
        Text(title, style: AppTheme.serif(30, color: AppTheme.night, height: 1.15)),
        const SizedBox(height: 6),
        Text(text, style: AppTheme.ts(14, FontWeight.w500, color: AppTheme.slate600, height: 1.45)),
      ],
    );
  }
}

/// An error or good news under a form.
class LoginMessage extends StatelessWidget {
  const LoginMessage(this.text, {super.key, this.good = false});

  final String text;
  final bool good;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Text(text, style: AppTheme.ts(13, FontWeight.w600, color: good ? AppTheme.success : AppTheme.danger, height: 1.4)),
    );
  }
}

class EmailSignInScreen extends StatefulWidget {
  const EmailSignInScreen({super.key, this.join = false});

  /// Opens on making a new account.
  final bool join;

  @override
  State<EmailSignInScreen> createState() => _EmailSignInScreenState();
}

class _EmailSignInScreenState extends State<EmailSignInScreen> {
  final GlobalKey<FormState> _form = GlobalKey<FormState>();
  final TextEditingController _email = TextEditingController();
  final TextEditingController _password = TextEditingController();
  late bool _join = widget.join;

  /// The email and password open only when asked for, so the page starts short.
  bool _byEmail = false;
  bool _busy = false;
  String? _error;
  String? _good;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function(AppStore store) action) async {
    if (_busy) return;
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

  void _google() => unawaited(_run((AppStore store) async {
        try {
          await store.signInWithGoogle();
        } on BackendException {
          rethrow;
        } on Object {
          throw const BackendException('Google sign-in did not complete.');
        }
      }));

  void _submit() {
    if (!(_form.currentState?.validate() ?? false)) return;
    final String email = _email.text.trim().toLowerCase();
    unawaited(_run((AppStore store) async {
      await (_join ? store.joinWithEmail(email, _password.text) : store.signInWithEmail(email, _password.text));
      TextInput.finishAutofillContext();
    }));
  }

  void _forgot() {
    final String email = _email.text.trim().toLowerCase();
    final String? problem = emailProblem(email);
    if (problem != null) {
      setState(() {
        _good = null;
        _error = tr('Type your email first, then tap Forgot password.');
      });
      return;
    }
    unawaited(_run((AppStore store) async {
      await store.sendPasswordLink(email);
      if (mounted) {
        setState(() => _good = trArgs('If {email} has an account, a link to choose a new password is on its way. Check spam too.',
            <String, Object>{'email': email}));
      }
    }));
  }

  Widget _way({required Key key, required Widget icon, required String label, required VoidCallback onPressed}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: OutlinedButton.icon(
        key: key,
        style: OutlinedButton.styleFrom(
          minimumSize: const Size.fromHeight(54),
          shape: const StadiumBorder(),
          backgroundColor: Colors.white,
          foregroundColor: AppTheme.slate900,
        ),
        onPressed: _busy ? null : onPressed,
        icon: SizedBox(width: 24, child: Center(child: icon)),
        label: Text(label, style: AppTheme.ts(15.5, FontWeight.w700)),
      ),
    );
  }

  /// The email and password, with their own button.
  List<Widget> _emailForm() => <Widget>[
        Padding(
          padding: const EdgeInsets.only(top: 6, bottom: 18),
          child: Row(
            children: <Widget>[
              const Expanded(child: Divider()),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Text(tr('or with your email'), style: AppTheme.bodySmall),
              ),
              const Expanded(child: Divider()),
            ],
          ),
        ),
        AppTextField(
          key: const Key('login_email'),
          label: tr('Email (your username)'),
          hint: 'name@example.com',
          controller: _email,
          icon: Icons.mail_outline_rounded,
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
          hint: _join ? trArgs('At least {n} characters', <String, Object>{'n': kPasswordMin}) : null,
          controller: _password,
          textInputAction: TextInputAction.done,
          autofillHints: <String>[_join ? AutofillHints.newPassword : AutofillHints.password],
          validator: _join ? newPasswordProblem : (String? v) => (v ?? '').isEmpty ? tr('Enter your password.') : null,
          onSubmitted: _submit,
        ),
        if (_join)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(tr('Your email is your username. We send a link to check that it is yours.'), style: AppTheme.bodySmall),
          )
        else
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              key: const Key('login_forgot'),
              onPressed: _busy ? null : _forgot,
              child: Text(tr('Forgot password?')),
            ),
          ),
      ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.paper,
      appBar: AppBar(),
      body: SafeArea(
        child: Form(
          key: _form,
          child: AutofillGroup(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(22, 4, 22, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  LoginHeader(
                    icon: _join ? Icons.person_add_alt_1_outlined : Icons.lock_open_rounded,
                    title: _join ? tr('Create your account') : tr('Welcome back'),
                    text: _join ? tr('Choose how you want to join.') : tr('Sign in the same way you joined.'),
                  ),
                  const SizedBox(height: 26),
                  // Google first: it needs no SMS code, which costs money for
                  // every phone sign-in.
                  _way(
                    key: const Key('signin_google'),
                    icon: const GoogleLogo(),
                    label: tr('Continue with Google'),
                    onPressed: _google,
                  ),
                  _way(
                    key: const Key('signin_phone'),
                    icon: const Icon(Icons.phone_outlined, size: 21),
                    label: tr('Continue with phone number'),
                    onPressed: () => context.push(AppRoutes.signIn),
                  ),
                  if (_byEmail)
                    ..._emailForm()
                  else
                    _way(
                      key: const Key('signin_email'),
                      icon: const Icon(Icons.mail_outline_rounded, size: 21),
                      label: tr('Continue with email'),
                      onPressed: () => setState(() {
                        _byEmail = true;
                        _error = null;
                      }),
                    ),
                  if (_error != null) LoginMessage(_error!, key: const Key('login_error')),
                  if (_good != null) LoginMessage(_good!, key: const Key('login_good'), good: true),
                  if (_byEmail) ...<Widget>[
                    const SizedBox(height: 18),
                    PrimaryButton(
                      key: const Key('login_submit'),
                      label: _busy ? tr('Please wait…') : (_join ? tr('Create account') : tr('Sign in')),
                      progress: _busy,
                      onPressed: _busy ? null : _submit,
                    ),
                  ] else if (_busy)
                    const Padding(
                      padding: EdgeInsets.only(top: 8),
                      child: Center(child: SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2.4))),
                    ),
                  const SizedBox(height: 6),
                  TextButton(
                    key: const Key('login_switch'),
                    onPressed: _busy
                        ? null
                        : () => setState(() {
                              _join = !_join;
                              _error = null;
                              _good = null;
                            }),
                    child: Text(_join ? tr('Already have an account? Sign in') : tr('New here? Create account')),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
