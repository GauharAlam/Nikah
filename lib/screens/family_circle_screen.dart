import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../app_router.dart';
import '../config/app_config.dart';
import '../data/backend.dart';
import '../l10n/app_strings.dart';
import '../models/phone_number.dart';
import '../providers/app_store.dart';
import '../theme/app_theme.dart';
import '../widgets/app_buttons.dart';
import '../widgets/app_card.dart';
import '../widgets/app_snacks.dart';
import '../widgets/empty_state.dart';

const Map<String, String> familyOpinionLabels = <String, String>{
  'good': 'Looks good',
  'discuss': 'Let us discuss',
  'no': 'Not suitable',
};

/// [familyPermissionLabels] as the family member reads them.
const Map<String, String> _guardianCan = <String, String>{
  'view_shortlist': 'See the profiles they share and give your opinion',
  'view_profile': 'See a summary of their profile',
  'view_proposals': 'See the proposals they receive',
  'manage_proposals': 'Answer proposals for them',
  'read_chats': 'Read and write in their chats',
};

const Map<String, String> _historyLabels = <String, String>{
  'invited': 'Invitation sent',
  'resent': 'Invitation sent again',
  'cancelled': 'Invitation cancelled',
  'rejected': 'Invitation declined',
  'joined': 'Joined your circle',
  'permissions_changed': 'Access changed',
  'removed': 'Removed from your circle',
  'proposal_accepted': 'Accepted a proposal for you',
  'proposal_declined': 'Declined a proposal for you',
};

/// Permissions as tick boxes. Used when inviting and when changing access.
class _PermissionPicker extends StatelessWidget {
  const _PermissionPicker({required this.selected, required this.onChanged});

  final Set<String> selected;
  final ValueChanged<Set<String>> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        for (final MapEntry<String, String> p in familyPermissionLabels.entries)
          CheckboxListTile(
            key: Key('perm_${p.key}'),
            contentPadding: EdgeInsets.zero,
            title: Text(tr(p.value)),
            subtitle: p.key == 'read_chats'
                ? Text(tr('They can read and send messages in your chats. Both people in each chat are told. You can turn it off at any time.'))
                : null,
            value: selected.contains(p.key),
            onChanged: (bool? v) => onChanged(
              v == true ? <String>{...selected, p.key} : selected.difference(<String>{p.key}),
            ),
          ),
      ],
    );
  }
}

/// The message that brings a family member in: every step, in order.
Future<void> _shareInvitation(String code, String name) => SharePlus.instance.share(ShareParams(
      text: trArgs(
        'Assalamu alaikum {name}. Please join my family circle on {app}.\n\n1. Install the app: {link}\n2. Sign in with this phone number.\n3. Tap "I have a family code" and enter {code}\n\nThe code works for 7 days.',
        <String, Object>{'name': name, 'app': AppBrand.name, 'link': AppConfig.appLink, 'code': code},
      ),
    ));

/// Asks whom to invite and what they may do, then shares their code. True once
/// the invitation was made.
Future<bool> showFamilyInvite(
  BuildContext context,
  AppStore store, {
  Set<String> permissions = const <String>{'view_shortlist'},
  bool waliOnly = false,
}) async {
  final bool? sent = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: Colors.white,
    builder: (_) => _InviteSheet(store: store, permissions: permissions, waliOnly: waliOnly),
  );
  if (sent == true && context.mounted) showSuccessSnack(context, tr('Invitation ready to share.'));
  return sent == true;
}

/// The owner's hub: who is in the circle, what each person can do, and the
/// record of every change. The owner can remove anyone at any time.
class FamilyCircleScreen extends StatelessWidget {
  const FamilyCircleScreen({super.key});


  Future<void> _edit(BuildContext context, AppStore store, FamilyMember member) async {
    Set<String> chosen = member.permissions.toSet();
    final bool? save = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext ctx, StateSetter set) => AlertDialog(
          title: Text(member.name),
          content: SingleChildScrollView(
            child: _PermissionPicker(selected: chosen, onChanged: (Set<String> v) => set(() => chosen = v)),
          ),
          actions: <Widget>[
            TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text(tr('Cancel'))),
            FilledButton(
              key: const Key('save_permissions'),
              onPressed: () => Navigator.of(ctx).pop(true),
              child: Text(tr('Save')),
            ),
          ],
        ),
      ),
    );
    if (save == true && context.mounted) {
      await _run(context, () => store.updateGuardianPermissions(member.uid, chosen.toList()));
    }
  }

  Future<void> _run(BuildContext context, Future<void> Function() action) async {
    try {
      await action();
    } on BackendException catch (e) {
      if (context.mounted) showAppSnack(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppStore store = context.watch<AppStore>();
    final FamilyState family = store.family;
    final FamilyAdmin admin = store.familyAdmin;
    final List<FamilyInvitation> pending =
        admin.invitations.where((FamilyInvitation i) => i.isPending).toList();
    return Scaffold(
      backgroundColor: AppTheme.paper,
      appBar: AppBar(title: Text(tr('Family Circle'))),
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: <Widget>[
          Text(
            tr('You decide what each family member can do. Nobody in your circle can see your documents or number, or take over your account. They see your chats only if you allow it, and the other person is told. You can remove anyone at any time.'),
            style: AppTheme.bodySmall,
          ),
          const SizedBox(height: 14),
          PrimaryButton(
            key: const Key('invite_family'),
            label: tr('Invite family'),
            icon: Icons.person_add_alt_1_rounded,
            onPressed: () => showFamilyInvite(context, store),
          ),
          const SizedBox(height: 18),
          for (final FamilyMember m in admin.members)
            ListTile(
              key: Key('family_member_${m.uid}'),
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.person_outline_rounded),
              title: Text('${m.name} · ${tr(familyRelationships[m.relationship] ?? m.relationship)}'),
              subtitle: Text(m.permissions.isEmpty
                  ? tr('No access')
                  : m.permissions.map((String p) => tr(familyPermissionLabels[p] ?? p)).join(', ')),
              isThreeLine: true,
              onTap: () => _edit(context, store, m),
              trailing: TextButton(
                key: Key('remove_${m.uid}'),
                onPressed: () => _run(context, () => store.removeGuardian(m.uid)),
                child: Text(tr('Remove')),
              ),
            ),
          if (pending.isNotEmpty) ...<Widget>[
            const SizedBox(height: 10),
            Text(tr('Waiting to join'), style: AppTheme.ts(16, FontWeight.w800, color: AppTheme.slate900)),
            for (final FamilyInvitation i in pending)
              ListTile(
                key: Key('invitation_${i.id}'),
                contentPadding: EdgeInsets.zero,
                title: Text(i.name),
                subtitle: Text(tr(familyRelationships[i.relationship] ?? i.relationship)),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    TextButton(
                      onPressed: () => _run(context, () async => _shareInvitation(await store.resendFamilyInvite(i.id), i.name)),
                      child: Text(tr('Resend')),
                    ),
                    TextButton(
                      onPressed: () => _run(context, () => store.cancelFamilyInvite(i.id)),
                      child: Text(tr('Cancel')),
                    ),
                  ],
                ),
              ),
          ],
          const SizedBox(height: 10),
          Text(tr('Shared with family'), style: AppTheme.ts(16, FontWeight.w800, color: AppTheme.slate900)),
          const SizedBox(height: 8),
          if (family.shortlist.isEmpty)
            EmptyState(
              icon: Icons.groups_outlined,
              title: tr('Nothing shared yet'),
              body: tr('Open a profile and tap the family icon to share it.'),
            ),
          for (final FamilyPick pick in family.shortlist)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(pick.title, style: AppTheme.ts(15, FontWeight.w800, color: AppTheme.slate900)),
                    Text(pick.summary, style: AppTheme.bodySmall),
                    for (final MapEntry<String, String> o in pick.opinions.entries)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          '${family.guardians[o.key] ?? tr('Family')}: ${tr(familyOpinionLabels[o.value] ?? '')}',
                          style: AppTheme.ts(12.5, FontWeight.w700, color: AppTheme.brand),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          if (admin.history.isNotEmpty) ...<Widget>[
            const SizedBox(height: 10),
            ExpansionTile(
              key: const Key('family_history'),
              tilePadding: EdgeInsets.zero,
              title: Text(tr('Access history')),
              children: <Widget>[
                for (final FamilyEvent e in admin.history)
                  ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(tr(_historyLabels[e.action] ?? e.action)),
                    subtitle: Text(AppStore.fmtDate(e.at)),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _InviteSheet extends StatefulWidget {
  const _InviteSheet({required this.store, required this.permissions, required this.waliOnly});

  final AppStore store;
  final Set<String> permissions;

  /// A chat waits for a wali, so only those who count can be chosen.
  final bool waliOnly;

  @override
  State<_InviteSheet> createState() => _InviteSheetState();
}

class _InviteSheetState extends State<_InviteSheet> {
  final TextEditingController _name = TextEditingController();
  final TextEditingController _phone = TextEditingController();
  String _relationship = 'father';
  late Set<String> _permissions = widget.permissions;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final String name = _name.text.trim();
    final String? phone = fullPhoneNumber(_phone.text);
    if (name.isEmpty || phone == null) {
      setState(() => _error = name.isEmpty ? 'Write their name.' : 'Enter a valid phone number.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final String code = await widget.store.createFamilyInvite(
        name: name,
        relationship: _relationship,
        phone: phone,
        permissions: _permissions.toList(),
      );
      await _shareInvitation(code, name);
      if (mounted) Navigator.of(context).pop(true);
    } on BackendException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.of(context).viewInsets.bottom + 20),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(tr('Invite family'), style: AppTheme.ts(18, FontWeight.w800, color: AppTheme.slate900)),
              const SizedBox(height: 12),
              TextField(
                key: const Key('invite_name'),
                controller: _name,
                maxLength: 40,
                decoration: InputDecoration(hintText: tr('Their name'), counterText: ''),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                key: const Key('invite_relationship'),
                initialValue: _relationship,
                items: <DropdownMenuItem<String>>[
                  for (final MapEntry<String, String> r in familyRelationships.entries)
                    if (!widget.waliOnly || waliRelationships.contains(r.key))
                      DropdownMenuItem<String>(value: r.key, child: Text(tr(r.value))),
                ],
                onChanged: (String? v) => setState(() => _relationship = v ?? _relationship),
              ),
              if (widget.waliOnly)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    tr('Only a man of your family counts as your wali. For a grandfather, choose Guardian.'),
                    key: const Key('invite_wali_note'),
                    style: AppTheme.bodySmall,
                  ),
                ),
              const SizedBox(height: 10),
              TextField(
                key: const Key('invite_phone'),
                controller: _phone,
                keyboardType: TextInputType.phone,
                decoration: InputDecoration(
                  hintText: tr('Their mobile number'),
                  prefixIcon: const Icon(Icons.phone_outlined),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                tr('They must sign in with this number: the code works for nobody else. Outside India, add the country code, such as +971.'),
                style: AppTheme.bodySmall,
              ),
              const SizedBox(height: 10),
              Text(tr('They can'), style: AppTheme.ts(14, FontWeight.w800, color: AppTheme.slate900)),
              _PermissionPicker(
                selected: _permissions,
                onChanged: (Set<String> v) => setState(() => _permissions = v),
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(tr(_error!), key: const Key('invite_error'), style: AppTheme.ts(13, FontWeight.w600, color: AppTheme.danger)),
                ),
              PrimaryButton(
                key: const Key('invite_send'),
                label: tr('Create invitation'),
                progress: _busy,
                onPressed: _busy ? null : _send,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The family member's side, and the person a family-made profile is about.
class FamilyViewScreen extends StatefulWidget {
  const FamilyViewScreen({super.key});

  @override
  State<FamilyViewScreen> createState() => _FamilyViewScreenState();
}

class _FamilyViewScreenState extends State<FamilyViewScreen> {
  final TextEditingController _code = TextEditingController();
  bool _busy = false;
  String? _error;
  FamilyOverview? _overview;
  List<FamilyChat>? _chats;
  String? _loadedFor;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } on BackendException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _loadOverview(AppStore store) {
    final String key = store.guardianView == null ? '' : store.uid;
    if (key.isEmpty || _loadedFor == key) return;
    _loadedFor = key;
    unawaited(() async {
      try {
        final FamilyOverview? o = await store.familyOverview();
        if (mounted) setState(() => _overview = o);
        if (o != null && o.permissions.contains('read_chats')) {
          final List<FamilyChat> chats = await store.familyChats();
          if (mounted) setState(() => _chats = chats);
        }
      } on BackendException catch (e) {
        if (mounted) setState(() => _error = e.message);
      }
    }());
  }

  Widget _codeForm(AppStore store) {
    final String code = _code.text.trim();
    final String phone = store.verifiedPhone;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(tr('Help your family with their nikah'), style: AppTheme.serif(26, color: AppTheme.night, height: 1.15)),
        const SizedBox(height: 6),
        Text(
          tr('Your son, daughter or relative sends you a code from their Nikah app. It connects you to their profile, and you see only what they allow.'),
          style: AppTheme.ts(13.5, FontWeight.w500, color: AppTheme.slate600, height: 1.45),
        ),
        const SizedBox(height: 18),
        _Step(
          number: 1,
          done: phone.isNotEmpty,
          title: tr('Your mobile number'),
          child: phone.isNotEmpty
              ? Text(
                  trArgs('You are signed in with {phone}. The code must have been sent to this number.', <String, Object>{'phone': phone}),
                  key: const Key('family_phone'),
                  style: AppTheme.ts(13, FontWeight.w500, color: AppTheme.slate600, height: 1.4),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Text(
                      tr('The code works only with the number it was sent to. Confirm your number first; it takes a minute.'),
                      style: AppTheme.ts(13, FontWeight.w500, color: AppTheme.slate600, height: 1.4),
                    ),
                    const SizedBox(height: 10),
                    FilledButton.icon(
                      key: const Key('family_verify_phone'),
                      style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                      onPressed: () => context.push(AppRoutes.verifyPhone),
                      icon: const Icon(Icons.phone_outlined, size: 18),
                      label: Text(tr('Confirm my number')),
                    ),
                  ],
                ),
        ),
        const SizedBox(height: 12),
        _Step(
          number: 2,
          done: false,
          title: tr('The code you were sent'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              TextField(
                key: const Key('family_code'),
                controller: _code,
                enabled: phone.isNotEmpty,
                textCapitalization: TextCapitalization.characters,
                maxLength: 6,
                textAlign: TextAlign.center,
                style: AppTheme.ts(22, FontWeight.w800, color: AppTheme.night, letterSpacing: 8),
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: tr('Family code'),
                  hintStyle: AppTheme.ts(14, FontWeight.w500, color: AppTheme.slate500),
                  counterText: '',
                ),
              ),
              if (_error != null) ...<Widget>[
                const SizedBox(height: 8),
                Text(tr(_error!), key: const Key('family_error'), style: AppTheme.ts(13, FontWeight.w600, color: AppTheme.danger, height: 1.35)),
              ],
              const SizedBox(height: 12),
              PrimaryButton(
                key: const Key('join_family'),
                label: tr('Connect me'),
                progress: _busy,
                onPressed: _busy || code.length != 6 ? null : () => _run(() => store.joinFamily(code)),
              ),
              TextButton(
                key: const Key('reject_family'),
                onPressed: _busy || code.length != 6 ? null : () => _run(() => store.rejectFamilyInvite(code)),
                child: Text(tr('Decline this invitation')),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(tr('Someone made a profile for you?'), style: AppTheme.ts(15, FontWeight.w800, color: AppTheme.slate900)),
              const SizedBox(height: 6),
              Text(tr('Enter their code above to say whether you agree. It will not go live without your yes.'), style: AppTheme.bodySmall),
              Row(
                children: <Widget>[
                  Expanded(
                    child: TextButton(
                      key: const Key('subject_agree'),
                      onPressed: _busy || code.length != 6 ? null : () => _run(() => store.confirmSubject(code, agree: true)),
                      child: Text(tr('I agree')),
                    ),
                  ),
                  Expanded(
                    child: TextButton(
                      key: const Key('subject_refuse'),
                      onPressed: _busy || code.length != 6 ? null : () => _run(() => store.confirmSubject(code, agree: false)),
                      child: Text(tr('I do not agree')),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _circle(AppStore store, FamilyState family) {
    final FamilyOverview? o = _overview;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Container(
          key: const Key('family_connected'),
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(gradient: AppTheme.brandWash, borderRadius: BorderRadius.circular(22)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  const Icon(Icons.family_restroom_rounded, color: AppTheme.gold),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(tr('You are connected'), style: AppTheme.serif(22, color: Colors.white)),
                  ),
                ],
              ),
              if (o?.profileSummary != null) ...<Widget>[
                const SizedBox(height: 12),
                Text(tr('Their profile'), style: AppTheme.ts(11.5, FontWeight.w700, color: AppTheme.moonlight)),
                const SizedBox(height: 2),
                Text(
                  o!.profileSummary!,
                  key: const Key('family_profile'),
                  style: AppTheme.ts(14.5, FontWeight.w700, color: Colors.white, height: 1.4),
                ),
              ],
              if (o != null) ...<Widget>[
                const SizedBox(height: 12),
                Text(tr('You can'), style: AppTheme.ts(11.5, FontWeight.w700, color: AppTheme.moonlight)),
                for (final String p in o.permissions)
                  Padding(
                    padding: const EdgeInsets.only(top: 5),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        const Icon(Icons.check_circle_rounded, size: 16, color: AppTheme.gold),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            tr(_guardianCan[p] ?? p),
                            style: AppTheme.ts(13, FontWeight.w600, color: Colors.white, height: 1.35),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 18),
        if (_chats != null) ...<Widget>[
          _section(tr('Their chats'), tr('You can read and write in these chats. Both people can see that you are there.')),
          if (_chats!.isEmpty) Text(tr('No open chats.'), key: const Key('family_chats_empty'), style: AppTheme.bodySmall),
          for (final FamilyChat c in _chats!)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: AppCard(
                key: Key('family_chat_${c.other}'),
                padding: const EdgeInsets.all(12),
                onTap: () => context.push(AppRoutes.familyChat(c.other, c.firstName)),
                child: Row(
                  children: <Widget>[
                    CircleAvatar(
                      radius: 20,
                      backgroundColor: AppTheme.brandSoft,
                      child: Text(
                        c.firstName.isEmpty ? '?' : c.firstName.characters.first.toUpperCase(),
                        style: AppTheme.ts(16, FontWeight.w800, color: AppTheme.night),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(c.firstName, style: AppTheme.ts(14.5, FontWeight.w800, color: AppTheme.slate900)),
                          if (c.lastMessage.isNotEmpty)
                            Text(c.lastMessage,
                                maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTheme.ts(12.5, FontWeight.w500, color: AppTheme.slate500)),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_right_rounded, color: AppTheme.slate400),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 14),
        ],
        if (o?.proposals != null) ...<Widget>[
          _section(tr('Proposals received')),
          if (o!.proposals!.isEmpty) Text(tr('Nothing is waiting.'), style: AppTheme.bodySmall),
          for (final FamilyProposal p in o.proposals!)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: AppCard(
                key: Key('family_proposal_${p.from}'),
                padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
                child: Row(
                  children: <Widget>[
                    Expanded(child: Text(p.summary, style: AppTheme.ts(13.5, FontWeight.w600, color: AppTheme.slate900, height: 1.35))),
                    if (o.permissions.contains('manage_proposals')) ...<Widget>[
                      IconButton(
                        tooltip: tr('Decline'),
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () => _answer(store, p.from, false),
                      ),
                      IconButton(
                        tooltip: tr('Accept'),
                        icon: const Icon(Icons.check_rounded, color: AppTheme.brand),
                        onPressed: () => _answer(store, p.from, true),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          const SizedBox(height: 14),
        ],
        _section(tr('Profiles shared with you')),
        if (family.shortlist.isEmpty)
          EmptyState(
            icon: Icons.groups_outlined,
            title: tr('Nothing shared yet'),
            body: tr('Profiles your family member shares will appear here.'),
          ),
        for (final FamilyPick pick in family.shortlist)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(pick.title, style: AppTheme.ts(15, FontWeight.w800, color: AppTheme.slate900)),
                  Text(pick.summary, style: AppTheme.bodySmall),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: <Widget>[
                      for (final MapEntry<String, String> op in familyOpinionLabels.entries)
                        ChoiceChip(
                          label: Text(tr(op.value)),
                          selected: pick.opinions[store.uid] == op.key,
                          onSelected: (_) => store.giveFamilyOpinion(pick.id, op.key),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        if (_error != null) Text(tr(_error!), style: AppTheme.ts(13, FontWeight.w600, color: AppTheme.danger)),
        TextButton(
          key: const Key('leave_family'),
          onPressed: () => _run(store.leaveFamily),
          child: Text(tr('Leave this family circle')),
        ),
      ],
    );
  }

  Widget _section(String title, [String? note]) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(title, style: AppTheme.ts(16, FontWeight.w800, color: AppTheme.slate900)),
            if (note != null) ...<Widget>[const SizedBox(height: 2), Text(note, style: AppTheme.bodySmall)],
          ],
        ),
      );

  Future<void> _answer(AppStore store, String from, bool accept) => _run(() async {
        await store.answerForMember(from, accept: accept);
        _loadedFor = null;
        _overview = null;
      });

  @override
  Widget build(BuildContext context) {
    final AppStore store = context.watch<AppStore>();
    final FamilyState? family = store.guardianView;
    _loadOverview(store);
    return Scaffold(
      backgroundColor: AppTheme.paper,
      appBar: AppBar(title: Text(tr('Family Circle'))),
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: <Widget>[
          if (family == null) _codeForm(store) else _circle(store, family),
          if (store.isSubjectOfProfile) ...<Widget>[
            const Divider(height: 28),
            Text(tr('You confirmed a profile made for you.'), style: AppTheme.bodySmall),
            TextButton(
              key: const Key('subject_withdraw'),
              onPressed: _busy ? null : () => _run(store.withdrawSubject),
              child: Text(tr('Withdraw my agreement and take it down')),
            ),
          ],
          // Opened from the Me tab there is a way back, and the tab has its own Log out.
          if (!context.canPop()) TextButton(onPressed: store.signOut, child: Text(tr('Log out'))),
        ],
      ),
    );
  }
}

/// One numbered step of connecting, with a tick once it is done.
class _Step extends StatelessWidget {
  const _Step({required this.number, required this.done, required this.title, required this.child});

  final int number;
  final bool done;
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 28,
                height: 28,
                alignment: Alignment.center,
                decoration: BoxDecoration(shape: BoxShape.circle, color: done ? AppTheme.brand : AppTheme.brandSoft),
                child: done
                    ? const Icon(Icons.check_rounded, size: 18, color: Colors.white)
                    : Text('$number', style: AppTheme.ts(14, FontWeight.w800, color: AppTheme.night)),
              ),
              const SizedBox(width: 10),
              Expanded(child: Text(title, style: AppTheme.ts(15, FontWeight.w800, color: AppTheme.slate900))),
            ],
          ),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }
}
