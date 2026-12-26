/// Who from the member's family is in their chats, and how to add someone.
library;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../app_router.dart';
import '../data/backend.dart';
import '../l10n/app_strings.dart';
import '../providers/app_store.dart';
import '../screens/family_circle_screen.dart';
import '../theme/app_theme.dart';

/// Opens the sheet. True once a family member was let into the chats, or
/// invited to be. With [needed], a chat waits for a wali: only [waliRelationships] count.
Future<bool> showWaliSheet(BuildContext context, AppStore store, {bool needed = false}) async {
  bool allowed = false;
  final bool? invite = await showModalBottomSheet<bool>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    builder: (_) => _WaliSheet(store: store, needed: needed, onAllowed: () => allowed = true),
  );
  if (invite != true || !context.mounted) return allowed;
  return await showFamilyInvite(context, store,
          permissions: const <String>{'view_shortlist', 'read_chats'}, waliOnly: needed) ||
      allowed;
}

class _WaliSheet extends StatefulWidget {
  const _WaliSheet({required this.store, required this.needed, required this.onAllowed});

  final AppStore store;
  final bool needed;
  final VoidCallback onAllowed;

  @override
  State<_WaliSheet> createState() => _WaliSheetState();
}

class _WaliSheetState extends State<_WaliSheet> {
  String? _busy;
  String? _error;

  Future<void> _set(FamilyMember m, bool on) async {
    setState(() {
      _busy = m.uid;
      _error = null;
    });
    final Set<String> next = m.permissions.toSet();
    on ? next.add('read_chats') : next.remove('read_chats');
    try {
      await widget.store.updateGuardianPermissions(m.uid, next.toList());
      if (on) widget.onAllowed();
    } on BackendException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
    if (mounted) setState(() => _busy = null);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.store,
      builder: (BuildContext context, _) {
        final FamilyAdmin admin = widget.store.familyAdmin;
        final List<FamilyInvitation> waiting = admin.invitations
            .where((FamilyInvitation i) => i.isPending && i.permissions.contains('read_chats'))
            .toList();
        return SafeArea(
          child: SingleChildScrollView(
            key: const Key('wali_sheet'),
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(tr('Your wali in your chats'), style: AppTheme.serif(23, color: AppTheme.night)),
                const SizedBox(height: 6),
                Text(
                  tr('Whoever you let in can read and write in all your open chats. Their messages always show their name, and the other person is told.'),
                  style: AppTheme.ts(13, FontWeight.w500, color: AppTheme.slate600, height: 1.45),
                ),
                const SizedBox(height: 14),
                for (final FamilyMember m in admin.members)
                  _Person(
                    name: m.name,
                    relationship: m.relationship,
                    note: <String>[
                      m.permissions.contains('read_chats') ? tr('Can read and write in your chats') : tr('Not in your chats'),
                      if (widget.needed && !waliRelationships.contains(m.relationship)) tr('Does not count as your wali'),
                    ].join(' · '),
                    trailing: _busy == m.uid
                        ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4))
                        : Switch(
                            key: Key('wali_allow_${m.uid}'),
                            value: m.permissions.contains('read_chats'),
                            onChanged: _busy == null ? (bool on) => _set(m, on) : null,
                          ),
                  ),
                for (final FamilyInvitation i in waiting)
                  _Person(
                    key: Key('wali_waiting_${i.id}'),
                    name: i.name,
                    relationship: i.relationship,
                    note: tr('Invited. They come in once they enter the code.'),
                    trailing: const Icon(Icons.hourglass_top_rounded, size: 20, color: AppTheme.slate500),
                  ),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(tr(_error!), style: AppTheme.ts(13, FontWeight.w600, color: AppTheme.danger)),
                  ),
                const SizedBox(height: 4),
                FilledButton.icon(
                  key: const Key('wali_invite'),
                  style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
                  onPressed: () => Navigator.of(context).pop(true),
                  icon: const Icon(Icons.person_add_alt_1_rounded, size: 19),
                  label: Text(admin.members.isEmpty ? tr('Invite my wali') : tr('Invite someone else')),
                ),
                TextButton(
                  key: const Key('wali_circle'),
                  onPressed: () {
                    final GoRouter router = GoRouter.of(context);
                    Navigator.of(context).pop();
                    router.push(AppRoutes.familyCircle);
                  },
                  child: Text(tr('Open Family Circle')),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _Person extends StatelessWidget {
  const _Person({super.key, required this.name, required this.relationship, required this.note, required this.trailing});

  final String name;
  final String relationship;
  final String note;
  final Widget trailing;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
      decoration: BoxDecoration(
        color: AppTheme.paper,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.slate200),
      ),
      child: Row(
        children: <Widget>[
          CircleAvatar(
            radius: 20,
            backgroundColor: AppTheme.brandSoft,
            child: Text(
              name.isEmpty ? '?' : name.characters.first.toUpperCase(),
              style: AppTheme.ts(16, FontWeight.w800, color: AppTheme.night),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  '$name · ${tr(familyRelationships[relationship] ?? relationship)}',
                  style: AppTheme.ts(14, FontWeight.w800, color: AppTheme.slate900),
                ),
                const SizedBox(height: 2),
                Text(note, style: AppTheme.ts(12, FontWeight.w500, color: AppTheme.slate600, height: 1.35)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          trailing,
        ],
      ),
    );
  }
}
