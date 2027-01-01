import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../data/backend.dart';
import '../../l10n/app_strings.dart';
import '../../models/agent_desk.dart';
import '../../providers/app_store.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_buttons.dart';
import '../../widgets/app_inputs.dart';
import '../../widgets/frames.dart';
import '../../widgets/picker_sheets.dart';
import '../expert/desk_parts.dart' show DeskNote, deskOutlined;
import 'agent_parts.dart';

/// An agent writes the few details of someone who agreed, then sends them the
/// link. Everything else is filled in by that person.
class AgentAddScreen extends StatefulWidget {
  const AgentAddScreen({super.key});

  @override
  State<AgentAddScreen> createState() => _AgentAddScreenState();
}

class _AgentAddScreenState extends State<AgentAddScreen> {
  final GlobalKey<FormState> _form = GlobalKey<FormState>();
  final TextEditingController _name = TextEditingController();
  final TextEditingController _age = TextEditingController();
  final TextEditingController _phone = TextEditingController();
  bool? _groom;
  PickedLocation? _place;
  bool _graduate = false;
  bool _agreed = false;
  bool _tried = false;
  bool _busy = false;
  String? _error;

  /// Added, with the number still at hand to open their WhatsApp.
  NewAgentPerson? _done;

  @override
  void dispose() {
    _name.dispose();
    _age.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _pickPlace() async {
    FocusScope.of(context).unfocus();
    final PickedLocation? p = await showLocationSheet(
      context,
      title: tr('Their city'),
      initial: _place ?? const PickedLocation('India', '', ''),
    );
    if (p != null && mounted) setState(() => _place = p);
  }

  Future<void> _add(AgentDesk desk) async {
    setState(() {
      _tried = true;
      _error = null;
    });
    final bool ok = _form.currentState?.validate() ?? false;
    final PickedLocation? place = _place;
    if (!ok || _groom == null || place == null || place.city.isEmpty || !_agreed || (desk.graduatesOnly && !_graduate)) return;
    final NewAgentPerson person = NewAgentPerson(
      name: _name.text.trim(),
      groom: _groom!,
      age: int.parse(_age.text),
      city: place.city,
      // Their family home is taken to be in India only when it was chosen there.
      state: place.country == 'India' ? place.region : '',
      phone: _phone.text,
      graduate: _graduate,
      agreed: _agreed,
    );
    setState(() => _busy = true);
    try {
      await context.read<AppStore>().addAgentPerson(person);
      if (mounted) setState(() => _done = person);
    } on Object catch (e) {
      if (mounted) setState(() => _error = e is BackendException ? tr(e.message) : tr('Something went wrong. Please try again.'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _again() => setState(() {
        _name.clear();
        _age.clear();
        _phone.clear();
        _groom = null;
        _place = null;
        _graduate = _agreed = _tried = false;
        _done = null;
      });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(tr('Add a person'))),
      body: AgentLoader(
        builder: (BuildContext context, AppStore store, AgentDesk desk) {
          final NewAgentPerson? done = _done;
          return SafeArea(child: done == null ? _fields(desk) : _Added(person: done, desk: desk, onAgain: _again));
        },
      ),
    );
  }

  Widget _missing(String text) => Padding(
        padding: const EdgeInsets.only(top: 6, left: 4),
        child: Text(text, style: AppTheme.ts(12, FontWeight.w600, color: AppTheme.danger)),
      );

  Widget _label(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(text, style: AppTheme.ts(13, FontWeight.w700, color: AppTheme.slate700)),
      );

  Widget _fields(AgentDesk desk) {
    Widget who(String key, bool groom, String label, IconData icon) {
      final bool on = _groom == groom;
      return Expanded(
        child: Semantics(
          button: true,
          selected: on,
          child: Material(
            color: on ? AppTheme.night : Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
              side: BorderSide(color: on ? AppTheme.night : AppTheme.slate200, width: 1.4),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              key: Key(key),
              onTap: () => setState(() => _groom = groom),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
                child: Column(
                  children: <Widget>[
                    Icon(icon, size: 28, color: on ? AppTheme.gold : AppTheme.brand),
                    const SizedBox(height: 6),
                    Text(label,
                        textAlign: TextAlign.center,
                        style: AppTheme.ts(13.5, FontWeight.w700, color: on ? AppTheme.gold : AppTheme.slate800)),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    final PickedLocation? place = _place;
    return Form(
      key: _form,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            DeskNote(tr('Only these few details. They add their photos, family, work and ID themselves.')),
            const SizedBox(height: 20),
            _label(tr('Who is getting married?')),
            Row(
              children: <Widget>[
                who('agent_bride', false, tr('Bride (a woman)'), Icons.face_3_outlined),
                const SizedBox(width: 12),
                who('agent_groom', true, tr('Groom (a man)'), Icons.face_6_outlined),
              ],
            ),
            if (_tried && _groom == null) _missing(tr('Choose one.')),
            const SizedBox(height: 20),
            AppTextField(
              key: const Key('agent_name'),
              label: tr('Full name'),
              controller: _name,
              icon: Icons.person_outline_rounded,
              textInputAction: TextInputAction.next,
              inputFormatters: <TextInputFormatter>[LengthLimitingTextInputFormatter(80)],
              validator: (String? v) => (v ?? '').trim().length < 2 ? tr('Enter a name.') : null,
            ),
            const SizedBox(height: 14),
            AppTextField(
              key: const Key('agent_age'),
              label: tr('Age'),
              controller: _age,
              icon: Icons.cake_outlined,
              keyboardType: TextInputType.number,
              textInputAction: TextInputAction.next,
              inputFormatters: <TextInputFormatter>[FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(2)],
              validator: (String? v) => (int.tryParse(v ?? '') ?? 0) < 18 ? context.read<AppStore>().ageRule : null,
            ),
            const SizedBox(height: 14),
            Padding(
              padding: const EdgeInsets.only(bottom: 7),
              child: Text(tr('City').toUpperCase(), style: AppTheme.ts(10.5, FontWeight.w700, color: AppTheme.slate500, letterSpacing: 1.1)),
            ),
            PickerField(
              key: const Key('agent_city'),
              icon: Icons.location_city_outlined,
              value: place == null ? '' : <String>[place.city, place.region].where((String s) => s.isNotEmpty).join(', '),
              hint: tr('Where their family home is'),
              onTap: () => unawaited(_pickPlace()),
            ),
            if (_tried && (place == null || place.city.isEmpty)) _missing(tr('Choose their city.')),
            const SizedBox(height: 14),
            AppTextField(
              key: const Key('agent_phone'),
              label: tr('Their mobile number (WhatsApp)'),
              hint: '98765 43210',
              controller: _phone,
              icon: Icons.phone_outlined,
              keyboardType: TextInputType.phone,
              inputFormatters: <TextInputFormatter>[FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(10)],
              validator: (String? v) => RegExp(r'^[6-9]\d{9}$').hasMatch(v ?? '') ? null : tr('Write a mobile number of 10 digits.'),
            ),
            const SizedBox(height: 6),
            Text(tr('They sign in with this number, so it must be their own. We do not keep it on your list.'), style: AppTheme.bodySmall),
            const SizedBox(height: 10),
            if (desk.graduatesOnly) ...<Widget>[
              CheckboxListTile(
                key: const Key('agent_graduate'),
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                title: Text(tr('They have a degree, or are studying for one.'), style: AppTheme.body),
                value: _graduate,
                onChanged: (bool? v) => setState(() => _graduate = v ?? false),
              ),
              if (_tried && !_graduate) _missing(tr('MyQalb is for people with a degree, or studying for one.')),
            ],
            CheckboxListTile(
              key: const Key('agent_agreed'),
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              title: Text(tr('I asked them, and they agreed that I add them.'), style: AppTheme.body),
              value: _agreed,
              onChanged: (bool? v) => setState(() => _agreed = v ?? false),
            ),
            if (_tried && !_agreed) _missing(tr('Ask them first. Add them only when they agree.')),
            if (_error != null) ...<Widget>[
              const SizedBox(height: 12),
              Semantics(
                liveRegion: true,
                child: Text(_error!, key: const Key('agent_error'), style: AppTheme.ts(13.5, FontWeight.w700, color: AppTheme.danger)),
              ),
            ],
            const SizedBox(height: 20),
            PrimaryButton(
              key: const Key('agent_save'),
              label: tr('Add and get the link'),
              progress: _busy,
              onPressed: () => unawaited(_add(desk)),
            ),
          ],
        ),
      ),
    );
  }
}

class _Added extends StatelessWidget {
  const _Added({required this.person, required this.desk, required this.onAgain});

  final NewAgentPerson person;
  final AgentDesk desk;
  final VoidCallback onAgain;

  @override
  Widget build(BuildContext context) {
    final String text = agentInvite(name: person.name, hint: person.phone.substring(6), agent: desk.name);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const Center(child: IconTile(Icons.check_rounded, dark: true, size: 60)),
          const SizedBox(height: 16),
          Text(
            trArgs('{name} is on your list', <String, Object>{'name': person.name}),
            key: const Key('agent_added'),
            textAlign: TextAlign.center,
            style: AppTheme.serif(25, color: AppTheme.night, height: 1.2),
          ),
          const SizedBox(height: 8),
          Text(
            trArgs('Now send them the link. They have {n} days to say yes.', <String, Object>{'n': desk.waitDays}),
            textAlign: TextAlign.center,
            style: AppTheme.body,
          ),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: AppTheme.brandSoft, borderRadius: BorderRadius.circular(18)),
            child: Text(text, key: const Key('agent_message'), style: AppTheme.ts(13.5, FontWeight.w500, color: AppTheme.slate800, height: 1.45)),
          ),
          const SizedBox(height: 18),
          SendOnWhatsApp(label: tr('Send on WhatsApp'), text: text, phone: person.phone),
          const SizedBox(height: 6),
          OutlinedButton(key: const Key('agent_again'), style: deskOutlined, onPressed: onAgain, child: Text(tr('Add another person'))),
          TextButton(key: const Key('agent_back'), onPressed: () => context.pop(), child: Text(tr('Back to my list'))),
        ],
      ),
    );
  }
}
