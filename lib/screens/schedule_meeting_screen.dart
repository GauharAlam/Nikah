// Agree a time for a family meeting with a matched member. The server owns
// every proposal and answer; this screen shows them and sends requests.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/backend.dart';
import '../l10n/app_strings.dart';
import '../models/match_profile.dart';
import '../models/meeting.dart';
import '../providers/app_store.dart';
import '../services/chat_text.dart';
import '../theme/app_theme.dart';
import '../widgets/app_banners.dart';
import '../widgets/app_buttons.dart';
import '../widgets/app_card.dart';
import '../widgets/app_snacks.dart';

/// What each way of meeting is, in words that promise nothing the app does not do.
(String, String) _formatText(MeetingFormat format) => switch (format) {
      MeetingFormat.video => (tr('Video call'), tr('Both families can join on camera.')),
      MeetingFormat.audio => (tr('Voice call'), tr('A phone conversation, with no video.')),
      MeetingFormat.inPerson => (
          tr('Meet in person'),
          tr('Choose a public or family place, and bring a relative.'),
        ),
    };

class ScheduleMeetingScreen extends StatefulWidget {
  const ScheduleMeetingScreen({required this.matchId, super.key});

  final String matchId;

  @override
  State<ScheduleMeetingScreen> createState() => _ScheduleMeetingScreenState();
}

class _ScheduleMeetingScreenState extends State<ScheduleMeetingScreen> {
  final TextEditingController _dateController = TextEditingController();
  final TextEditingController _timeController = TextEditingController();
  final TextEditingController _notesController = TextEditingController();
  late final Stream<List<MeetingSlot>> _meetings =
      context.read<AppStore>().watchMeetings(widget.matchId);

  MeetingFormat _format = MeetingFormat.video;
  DateTime? _date;
  TimeOfDay? _time;
  bool _busy = false;

  /// The proposal being answered with a different time, if any.
  MeetingSlot? _replacing;

  @override
  void dispose() {
    _dateController.dispose();
    _timeController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _date ?? DateTime.now(),
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 60)),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _date = picked;
      _dateController.text = AppStore.fmtDate(picked);
    });
  }

  Future<void> _pickTime() async {
    final TimeOfDay? picked =
        await showTimePicker(context: context, initialTime: _time ?? TimeOfDay.now());
    if (picked == null || !mounted) return;
    setState(() {
      _time = picked;
      _timeController.text =
          AppStore.fmtTime(DateTime(1, 1, 1, picked.hour, picked.minute));
    });
  }

  /// Runs a server call and says what happened only once it has an answer.
  Future<bool> _run(Future<void> Function() call, String done) async {
    setState(() => _busy = true);
    try {
      await call();
    } on Object catch (e) {
      if (!mounted) return false;
      setState(() => _busy = false);
      showAppSnack(
        context,
        e is BackendException ? e.message : tr('Something went wrong. Please try again.'),
        icon: Icons.warning_amber_rounded,
      );
      return false;
    }
    if (!mounted) return true;
    setState(() => _busy = false);
    showSuccessSnack(context, done);
    return true;
  }

  Future<void> _submit() async {
    final DateTime? date = _date;
    final TimeOfDay? time = _time;
    if (date == null || time == null) return;
    final String notes = _notesController.text.trim();
    final String? problem = meetingNoteProblem(notes, video: _format == MeetingFormat.video);
    if (problem != null) {
      showAppSnack(context, tr(problem), icon: Icons.warning_amber_rounded);
      return;
    }
    final DateTime at = DateTime(date.year, date.month, date.day, time.hour, time.minute);
    if (!at.isAfter(DateTime.now())) {
      showAppSnack(context, tr('Choose a time in the future.'), icon: Icons.warning_amber_rounded);
      return;
    }
    final AppStore store = context.read<AppStore>();
    final MeetingSlot? replacing = _replacing;
    final bool sent = await _run(
      () => replacing == null
          ? store.proposeMeeting(widget.matchId, at: at, format: _format, notes: notes)
          : store.respondMeeting(widget.matchId, replacing.id, 'reschedule',
              at: at, format: _format, notes: notes),
      tr('Time sent. They will be asked to answer.'),
    );
    if (!sent || !mounted) return;
    setState(() {
      _replacing = null;
      _date = null;
      _time = null;
      _dateController.clear();
      _timeController.clear();
      _notesController.clear();
    });
  }

  Future<void> _answer(MeetingSlot slot, String action, String done) => _run(
        () => context.read<AppStore>().respondMeeting(widget.matchId, slot.id, action),
        done,
      );

  bool get _canSubmit => _date != null && _time != null && !_busy;

  @override
  Widget build(BuildContext context) {
    final MatchProfile match = context.read<AppStore>().profileById(widget.matchId);
    final MeetingSlot? replacing = _replacing;

    return Scaffold(
      backgroundColor: AppTheme.paper,
      appBar: AppBar(title: Text(tr('Plan a family meeting'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: <Widget>[
          InfoBanner(
            icon: Icons.info_outline_rounded,
            variant: InfoVariant.gold,
            text: tr('This only agrees a time. The app does not host the call or share an address, so settle how you will join in your chat.'),
          ),
          StreamBuilder<List<MeetingSlot>>(
            stream: _meetings,
            builder: (_, AsyncSnapshot<List<MeetingSlot>> snap) {
              final List<MeetingSlot> live =
                  (snap.data ?? const <MeetingSlot>[]).where((MeetingSlot m) => m.isLive).toList();
              if (live.isEmpty) return const SizedBox.shrink();
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  const SizedBox(height: 18),
                  SectionHeader(
                    tr('Times so far'),
                    subtitle: trArgs('With {name}', <String, Object>{'name': match.firstName}),
                  ),
                  const SizedBox(height: 10),
                  for (final MeetingSlot slot in live)
                    _SlotCard(
                      key: Key('meeting_${slot.id}'),
                      slot: slot,
                      busy: _busy,
                      onAccept: () => _answer(slot, 'accept', tr('Meeting agreed.')),
                      onDecline: () => _answer(slot, 'decline', tr('You declined that time.')),
                      onCancel: () => _answer(slot, 'cancel', tr('Meeting cancelled.')),
                      onSuggest: () => setState(() {
                        _replacing = slot;
                        _format = slot.format;
                      }),
                    ),
                ],
              );
            },
          ),
          const SizedBox(height: 22),
          SectionHeader(
            replacing == null ? tr('Suggest a time') : tr('Suggest another time'),
            subtitle: replacing == null
                ? tr('Pick how you would like to meet, then a date and time.')
                : tr('This replaces the time they suggested.'),
          ),
          const SizedBox(height: 12),
          ...MeetingFormat.values.map(
            (MeetingFormat format) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _FormatTile(
                format: format,
                selected: _format == format,
                onSelect: () => setState(() => _format = format),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: _PickerField(
                  key: const Key('meeting_date'),
                  label: tr('Date'),
                  controller: _dateController,
                  hint: tr('Pick a date'),
                  icon: Icons.event_outlined,
                  suffix: Icons.calendar_month_outlined,
                  onTap: _pickDate,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _PickerField(
                  key: const Key('meeting_time'),
                  label: tr('Time'),
                  controller: _timeController,
                  hint: tr('Pick a time'),
                  icon: Icons.schedule_outlined,
                  suffix: Icons.access_time_outlined,
                  onTap: _pickTime,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _PickerField(
            key: const Key('meeting_notes'),
            label: tr('Notes (optional)'),
            controller: _notesController,
            hint: _format == MeetingFormat.video
                ? tr('Who will join, and a Google Meet link if you have one')
                : tr('Who will join, or anything they should know'),
            icon: Icons.notes_rounded,
            maxLength: 300,
            maxLines: 4,
          ),
          const SizedBox(height: 24),
          PrimaryButton(
            key: const ValueKey<String>('submit_meeting'),
            label: replacing == null ? tr('Send this time') : tr('Send the new time'),
            icon: Icons.send_rounded,
            progress: _busy,
            onPressed: _canSubmit ? _submit : null,
          ),
          if (replacing != null)
            TextButton(
              onPressed: () => setState(() => _replacing = null),
              child: Text(tr('Keep their time instead')),
            ),
        ],
      ),
    );
  }
}

/// One proposed or agreed time, with the answers this member may give.
class _SlotCard extends StatelessWidget {
  const _SlotCard({
    super.key,
    required this.slot,
    required this.busy,
    required this.onAccept,
    required this.onDecline,
    required this.onCancel,
    required this.onSuggest,
  });

  final MeetingSlot slot;
  final bool busy;
  final VoidCallback onAccept;
  final VoidCallback onDecline;
  final VoidCallback onCancel;
  final VoidCallback onSuggest;

  @override
  Widget build(BuildContext context) {
    final bool agreed = slot.status == MeetingSlotStatus.accepted;
    final Uri? call = agreed && slot.format == MeetingFormat.video ? meetLinkIn(slot.notes) : null;
    final String state = agreed
        ? tr('Agreed')
        : slot.proposedByMe
            ? tr('Waiting for their answer')
            : tr('Waiting for your answer');
    return AppCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            '${AppStore.fmtDate(slot.at)} · ${AppStore.fmtTime(slot.at)}',
            style: AppTheme.ts(15, FontWeight.w800, color: AppTheme.slate900),
          ),
          const SizedBox(height: 3),
          Text(
            '${_formatText(slot.format).$1} · $state',
            style: AppTheme.ts(12.5, FontWeight.w600, color: agreed ? AppTheme.brand : AppTheme.slate500),
          ),
          if (slot.notes.isNotEmpty) ...<Widget>[
            const SizedBox(height: 6),
            Text(slot.notes, style: AppTheme.bodySmall),
          ],
          const SizedBox(height: 4),
          Wrap(
            spacing: 4,
            children: <Widget>[
              if (call != null)
                TextButton.icon(
                  key: const Key('meeting_join'),
                  onPressed: () => unawaited(launchUrl(call, mode: LaunchMode.externalApplication)),
                  icon: const Icon(Icons.videocam_outlined, size: 18),
                  label: Text(tr('Open Google Meet')),
                ),
              // Only the person asked may answer; the server enforces the same.
              if (!agreed && !slot.proposedByMe) ...<Widget>[
                TextButton(
                  key: const Key('meeting_accept'),
                  onPressed: busy ? null : onAccept,
                  child: Text(tr('Accept')),
                ),
                TextButton(onPressed: busy ? null : onSuggest, child: Text(tr('Another time'))),
                TextButton(onPressed: busy ? null : onDecline, child: Text(tr('Decline'))),
              ],
              if (agreed || slot.proposedByMe)
                TextButton(
                  key: const Key('meeting_cancel'),
                  onPressed: busy ? null : onCancel,
                  child: Text(agreed ? tr('Cancel meeting') : tr('Withdraw')),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Hand-built single-select radio row for a MeetingFormat option.
class _FormatTile extends StatelessWidget {
  const _FormatTile({
    required this.format,
    required this.selected,
    required this.onSelect,
  });

  final MeetingFormat format;
  final bool selected;
  final VoidCallback onSelect;

  static IconData _iconFor(MeetingFormat format) => switch (format) {
        MeetingFormat.video => Icons.video_camera_front_outlined,
        MeetingFormat.audio => Icons.phone_in_talk_outlined,
        MeetingFormat.inPerson => Icons.groups_outlined,
      };

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onSelect,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: selected
                ? AppTheme.brand.withValues(alpha: 0.07)
                : Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? AppTheme.brand : AppTheme.slate200.withValues(alpha: 0.7),
              width: selected ? 1.6 : 1,
            ),
          ),
          child: Row(
            children: <Widget>[
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: selected ? AppTheme.brand : AppTheme.slate100,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(
                  _iconFor(format),
                  size: 20,
                  color: selected ? Colors.white : AppTheme.slate600,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      _formatText(format).$1,
                      style: AppTheme.ts(
                        14,
                        FontWeight.w700,
                        color: selected ? AppTheme.night : AppTheme.slate800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _formatText(format).$2,
                      style: AppTheme.ts(
                        11.5,
                        FontWeight.w500,
                        color: AppTheme.slate500,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              _RadioDot(selected: selected),
            ],
          ),
        ),
      ),
    );
  }
}

/// Custom radio indicator (filled ring + inner dot when selected).
class _RadioDot extends StatelessWidget {
  const _RadioDot({required this.selected});

  final bool selected;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 20,
      height: 20,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: selected ? AppTheme.brand : Colors.white,
        border: Border.all(
          color: selected ? AppTheme.brand : AppTheme.slate300,
          width: 2,
        ),
      ),
      child: selected
          ? Padding(
              padding: const EdgeInsets.all(4),
              child: Container(
                decoration: const BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                ),
              ),
            )
          : null,
    );
  }
}

/// Labelled field mirroring AppTextField styling but adding suffixIcon and
/// multiline support (used for picker-only and notes inputs).
class _PickerField extends StatelessWidget {
  const _PickerField({
    super.key,
    required this.label,
    required this.controller,
    required this.hint,
    required this.icon,
    this.suffix,
    this.onTap,
    this.maxLength,
    this.maxLines = 1,
  });

  final String label;
  final TextEditingController controller;
  final String hint;
  final IconData icon;
  final IconData? suffix;
  final VoidCallback? onTap;
  final int? maxLength;
  final int maxLines;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          label.toUpperCase(),
          style: AppTheme.ts(
            10.5,
            FontWeight.w700,
            color: AppTheme.slate500,
            letterSpacing: 1.1,
          ),
        ),
        const SizedBox(height: 7),
        TextFormField(
          controller: controller,
          readOnly: onTap != null,
          onTap: onTap,
          maxLength: maxLength,
          maxLines: maxLines,
          style: AppTheme.ts(14.5, FontWeight.w600, color: AppTheme.slate900),
          decoration: InputDecoration(
            hintText: hint,
            prefixIcon: Icon(icon, size: 18, color: AppTheme.slate400),
            suffixIcon:
                suffix == null ? null : Icon(suffix, size: 18, color: AppTheme.brand),
            counterStyle: AppTheme.ts(10.5, FontWeight.w600, color: AppTheme.slate400),
          ),
        ),
      ],
    );
  }
}
