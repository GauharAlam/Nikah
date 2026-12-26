import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../app_router.dart';
import '../data/backend.dart';
import '../data/option_lists.dart';
import '../l10n/app_strings.dart';
import '../models/ward_profile.dart';
import '../providers/app_store.dart';
import '../theme/app_theme.dart';
import '../widgets/app_banners.dart';
import '../widgets/app_buttons.dart';
import '../widgets/interests_fields.dart';
import '../widgets/app_snacks.dart';
import '../widgets/live_photo.dart';
import '../widgets/photo_manager.dart';
import '../widgets/upload_progress.dart';
import '../widgets/address_fields.dart';
import '../widgets/picker_sheets.dart';
import '../widgets/profile_form.dart';

/// Lets an approved member change the profile they built in onboarding, with
/// the same pickers and the same fields. Nothing here is published until a
/// reviewer approves the edit.
class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  static const int _maxPhotos = 6;

  late WardProfile _d;
  late final TextEditingController _name;
  late final TextEditingController _company;
  late final TextEditingController _about;

  bool _dirty = false;
  bool _busy = false;
  bool _uploading = false;

  @override
  void initState() {
    super.initState();
    _d = context.read<AppStore>().profile ?? const WardProfile();
    _name = TextEditingController(text: _d.displayName);
    _company = TextEditingController(text: _d.company);
    _about = TextEditingController(text: _d.aboutMe);
  }

  @override
  void dispose() {
    _name.dispose();
    _company.dispose();
    _about.dispose();
    super.dispose();
  }

  void _set(WardProfile next) => setState(() {
        _d = next;
        _dirty = true;
      });

  void _typing() => setState(() => _dirty = true);

  WardProfile _withTyped() => _d.copyWith(
        displayName: _name.text.trim(),
        company: _company.text.trim(),
        aboutMe: _about.text.trim(),
      );

  Future<void> _choose(String title, List<String> options, void Function(String) apply) async {
    final String? v = await showOptionSheet(context, title: title, options: options);
    if (v != null) apply(v);
  }

  // ─── Photos ──────────────────────────────────────────────────────────────

  /// Photo changes are stored at once, as in onboarding, but only the photo
  /// list is written, so unsaved text on this screen stays unsaved.
  Future<void> _storePhotos(List<String> photos) {
    final AppStore store = context.read<AppStore>();
    _set(_d.copyWith(photos: photos));
    return store.saveDraft((store.profile ?? _d).copyWith(photos: photos));
  }

  Future<void> _uploadAll(List<XFile> files) async {
    if (files.isEmpty || !mounted) return;
    final AppStore store = context.read<AppStore>();
    setState(() {
      _busy = true;
      _uploading = true;
    });
    try {
      // The upload card shows a line per photo, and chimes when all are in.
      final List<String> stored = await runUpload<List<String>>(
        context,
        title: files.length > 1 ? tr('Uploading your photos') : tr('Uploading your photo'),
        files: files.length,
        task: (UploadReport report) async {
          final List<String> done = <String>[];
          for (int i = 0; i < files.length; i++) {
            done.add(await store.uploadPhoto(
              files[i].path,
              onProgress: (double p) => report((i + p) / files.length),
            ));
          }
          return done;
        },
      );
      await _storePhotos(<String>[..._d.photos, ...stored]);
    } on BackendException catch (e) {
      if (mounted) showAppSnack(context, e.message);
    } on Object {
      if (mounted) showAppSnack(context, tr('Upload failed. Please try again.'));
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _uploading = false;
        });
      }
    }
  }

  Future<void> _pickPhotos() async {
    final int room = _maxPhotos - _d.photos.length;
    if (room <= 0) return;
    final List<XFile> files = await ImagePicker().pickMultiImage(
      limit: room > 1 ? room : null,
      maxWidth: 1600,
      imageQuality: 85,
    );
    await _uploadAll(files.take(room).toList());
  }

  Future<void> _takePhoto() async {
    if (_d.photos.length >= _maxPhotos) return;
    final XFile? file = await ImagePicker().pickImage(
      source: ImageSource.camera,
      maxWidth: 1600,
      imageQuality: 85,
    );
    if (file != null) await _uploadAll(<XFile>[file]);
  }

  Future<void> _reorderPhotos(List<String> next) async {
    try {
      await _storePhotos(next);
    } on Object {
      if (mounted) showAppSnack(context, tr('Could not save. Please try again.'));
    }
  }

  Future<void> _removePhoto(String stored) async {
    // A published profile always needs a photo, so the last one is replaced,
    // never just removed.
    if (_d.photos.length <= 1) {
      showAppSnack(context, tr('Add another photo before removing this one.'));
      return;
    }
    final AppStore store = context.read<AppStore>();
    try {
      await store.removePhoto(stored);
      _set(_d.copyWith(photos: _d.photos.where((String p) => p != stored).toList()));
    } on Object {
      if (mounted) showAppSnack(context, tr('Could not remove that photo.'));
    }
  }

  // ─── Save ────────────────────────────────────────────────────────────────

  /// The first thing the server would refuse, so the member hears it here.
  String? _problem() {
    if (_name.text.trim().length < 3) return tr('Name is required');
    final Map<String, String> required = <String, String>{
      tr('Marital status'): _d.maritalStatus,
      tr('Marriage readiness'): _d.marriageReadiness,
      tr('Height'): _d.height,
      tr('Permanent address'): _d.city,
      if (!_d.workSameAsHome) tr('Current address'): _d.workCity,
      tr('Alma mater'): _d.almaMaters.join(),
      tr('Education'): _d.qualification,
      tr('Profession'): _d.profession,
      tr('School of thought'): _d.madhab,
    };
    for (final MapEntry<String, String> field in required.entries) {
      if (field.value.isEmpty) {
        return trArgs('Please fill in {field}.', <String, Object>{'field': field.key});
      }
    }
    if (_d.photos.isEmpty) return tr('Add at least one photo.');
    return null;
  }

  /// Saves the draft, then sends it for review, and reports success only when
  /// the server has accepted both.
  Future<void> _save() async {
    final String? problem = _problem();
    if (problem != null) {
      showAppSnack(context, problem, icon: Icons.warning_amber_rounded);
      return;
    }
    final AppStore store = context.read<AppStore>();
    setState(() => _busy = true);
    try {
      await store.saveDraft(_withTyped());
      await store.submitEdits();
    } on Object catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      showAppSnack(
        context,
        e is BackendException ? e.message : tr('Could not save. Please try again.'),
        icon: Icons.warning_amber_rounded,
      );
      return;
    }
    if (!mounted) return;
    showSuccessSnack(context, tr('Sent for review. Your profile changes once our team approves it.'));
    if (context.canPop()) context.pop();
  }

  // ─── Layout ──────────────────────────────────────────────────────────────

  Widget _heading(String text) => Padding(
        padding: const EdgeInsets.only(top: 22),
        child: Text(text, style: AppTheme.ts(14.5, FontWeight.w800, color: AppTheme.slate900)),
      );

  /// Whose profile it is. Fixed once sent, as matches and chats depend on it;
  /// a member who chose wrong writes to our team, with the words ready.
  Widget _fixedGender() {
    final String now = genderLabel(_d.gender);
    final String other = genderLabel(_d.gender == Gender.male ? Gender.female : Gender.male);
    return Container(
      key: const Key('fixed_gender'),
      padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
      decoration: BoxDecoration(
        color: AppTheme.slate100,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: <Widget>[
          const Icon(Icons.lock_outline_rounded, size: 18, color: AppTheme.slate500),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(now, style: AppTheme.ts(14, FontWeight.w700, color: AppTheme.slate900)),
                const SizedBox(height: 2),
                Text(tr('Cannot be changed here. If it is wrong, write to our team.'), style: AppTheme.bodySmall),
              ],
            ),
          ),
          TextButton(
            key: const Key('gender_wrong'),
            onPressed: () => context.push(
              AppRoutes.support,
              extra: trArgs('My profile says {now}, but it should be {other}. Please change it.',
                  <String, String>{'now': now, 'other': other}),
            ),
            child: Text(tr('Write to our team')),
          ),
        ],
      ),
    );
  }

  Widget _label(String text, {bool required = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 7, top: 12),
      child: Row(
        children: <Widget>[
          Flexible(
            child: Text(
              text.toUpperCase(),
              overflow: TextOverflow.ellipsis,
              style: AppTheme.ts(11, FontWeight.w800, color: AppTheme.brand, letterSpacing: 0.6),
            ),
          ),
          if (required)
            Text(' *', style: AppTheme.ts(12, FontWeight.w800, color: AppTheme.danger)),
        ],
      ),
    );
  }

  Widget _text(String key, TextEditingController controller, String hint, {int lines = 1, required int max}) {
    return TextField(
      key: Key(key),
      controller: controller,
      maxLines: lines,
      textCapitalization: lines == 1 ? TextCapitalization.words : TextCapitalization.sentences,
      inputFormatters: <TextInputFormatter>[LengthLimitingTextInputFormatter(max)],
      decoration: InputDecoration(hintText: hint),
      onChanged: (_) => _typing(),
    );
  }

  List<Widget> _photos() {
    return <Widget>[
      _heading(tr('Photos')),
      const SizedBox(height: 10),
      PhotoManager(
        photos: _d.photos,
        rejected: context.watch<AppStore>().rejectedPhotos,
        onRemove: _removePhoto,
        onReorder: _reorderPhotos,
        onAdd: _busy ? null : _pickPhotos,
        slots: _maxPhotos,
      ),
      if (_d.photos.length < _maxPhotos)
        TextButton.icon(
          key: const Key('take_photo'),
          onPressed: _busy ? null : _takePhoto,
          icon: const Icon(Icons.photo_camera_outlined),
          label: Text(tr('Take a photo')),
        ),
      const LivePhotoCard(),
    ];
  }

  List<Widget> _basics() {
    return <Widget>[
      _heading(tr('Basics')),
      _label(tr('Full name'), required: true),
      _text('full_name', _name, tr('Enter your full name'), max: 20),
      if (_d.hasGender) ...<Widget>[
        _label(tr('Profile of')),
        _fixedGender(),
      ],
      _label(tr('Marital status'), required: true),
      PickerField(
        key: const Key('pick_marital'),
        icon: Icons.favorite_border_rounded,
        value: _d.maritalStatus,
        hint: tr('Select marital status'),
        onTap: () => _choose(tr('Marital Status'), OptionLists.maritalStatus,
            (String v) => _set(_d.copyWith(maritalStatus: v))),
      ),
      if (_d.maritalStatus.isNotEmpty &&
          _d.maritalStatus != OptionLists.maritalStatus.first) ...<Widget>[
        _label(tr('Children')),
        PickerField(
          key: const Key('pick_children'),
          icon: Icons.child_care_rounded,
          value: _d.children,
          hint: tr('Select'),
          onTap: () => _choose(tr('Children'), OptionLists.children,
              (String v) => _set(_d.copyWith(children: v))),
        ),
      ],
      _label(tr('Marriage readiness'), required: true),
      PickerField(
        key: const Key('pick_readiness'),
        icon: Icons.schedule_rounded,
        value: _d.marriageReadiness,
        hint: tr('Select marriage readiness'),
        onTap: () => _choose(tr('Marriage readiness'), OptionLists.marriageReadiness,
            (String v) => _set(_d.copyWith(marriageReadiness: v))),
      ),
      _label(tr('Height'), required: true),
      PickerField(
        key: const Key('pick_height'),
        icon: Icons.height_rounded,
        value: _d.height,
        hint: tr('Select your height'),
        onTap: () => _choose(tr('Height'), OptionLists.heights,
            (String v) => _set(_d.copyWith(height: v))),
      ),
      _heading(tr('Address')),
      AddressFields(
        value: _d,
        onChanged: _set,
        label: (String text, bool required) => _label(text, required: required),
      ),
      _heading(tr('Deen and family')),
      _label(tr('Caste (optional)')),
      PickerField(
        key: const Key('pick_caste'),
        icon: Icons.people_outline_rounded,
        value: _d.caste,
        hint: tr('Select caste'),
        onTap: () => _choose('Caste', OptionLists.castes,
            (String v) => _set(_d.copyWith(caste: v))),
      ),
      _label(tr('Sect (optional)')),
      PickerField(
        key: const Key('pick_sect'),
        icon: Icons.mosque_outlined,
        value: _d.sect,
        hint: tr('Select sect'),
        onTap: () => _choose('Sect', OptionLists.sects,
            (String v) => _set(_d.copyWith(sect: v))),
      ),
      _label(tr('School of thought'), required: true),
      PickerField(
        key: const Key('pick_madhab'),
        icon: Icons.menu_book_outlined,
        value: _d.madhab,
        hint: tr('Select school of thought'),
        onTap: () => _choose(tr('School of thought'), OptionLists.madhabs,
            (String v) => _set(_d.copyWith(madhab: v))),
      ),
    ];
  }

  List<Widget> _education() {
    return <Widget>[
      _heading(tr('Education')),
      _label(tr('Alma mater'), required: true),
      PickerField(
        key: const Key('pick_alma'),
        icon: Icons.account_balance_outlined,
        value: _d.almaMaters.join(', '),
        hint: tr('Select Alma Mater'),
        onTap: () async {
          final List<String>? v = await showAlmaMaterSheet(context, selected: _d.almaMaters);
          if (v != null) _set(_d.copyWith(almaMaters: v));
        },
      ),
      _label(tr('Education (completed / pursuing)'), required: true),
      PickerField(
        key: const Key('pick_qualification'),
        icon: Icons.school_outlined,
        value: _d.qualification,
        hint: tr('Select qualification'),
        onTap: () => _choose('Qualification', OptionLists.qualifications.keys.toList(),
            (String v) => _set(_d.copyWith(qualification: v))),
      ),
      if (OptionLists.qualifications[_d.qualification] == false) ...<Widget>[
        const SizedBox(height: 6),
        Text(
          tr('This community is for graduates and degree students.'),
          style: AppTheme.ts(12.5, FontWeight.w600, color: AppTheme.danger),
        ),
      ],
      _label(tr('Profession'), required: true),
      PickerField(
        key: const Key('pick_profession'),
        icon: Icons.work_outline_rounded,
        value: _d.profession,
        hint: tr('Select profession'),
        onTap: () => _choose(tr('Profession'), OptionLists.professions,
            (String v) => _set(_d.copyWith(profession: v))),
      ),
      _label(tr('Income range')),
      PickerField(
        key: const Key('pick_income'),
        icon: Icons.currency_rupee_rounded,
        value: _d.incomeRange,
        hint: tr('Select'),
        onTap: () => _choose(tr('Income range'), OptionLists.incomeRanges,
            (String v) => _set(_d.copyWith(incomeRange: v))),
      ),
      _label(tr('Company / business name')),
      _text('company', _company, tr('Employer, business, or institution'), max: 40),
    ];
  }

  List<Widget> _family() {
    return <Widget>[
      _label(tr('Family type')),
      PickerField(
        key: const Key('pick_family_type'),
        icon: Icons.home_work_outlined,
        value: _d.familyType,
        hint: tr('Select'),
        onTap: () => _choose(tr('Family type'), OptionLists.familyTypes,
            (String v) => _set(_d.copyWith(familyType: v))),
      ),
      _label(tr('Family values')),
      PickerField(
        key: const Key('pick_family_values'),
        icon: Icons.volunteer_activism_outlined,
        value: _d.familyValues,
        hint: tr('Select'),
        onTap: () => _choose(tr('Family values'), OptionLists.familyValues,
            (String v) => _set(_d.copyWith(familyValues: v))),
      ),
      _label(tr('Total number of brothers')),
      PickerField(
        key: const Key('pick_brothers'),
        icon: Icons.man_outlined,
        value: _d.brothers,
        hint: tr('Select'),
        onTap: () => _choose(tr('Total number of brothers'), OptionLists.siblingNumbers,
            (String v) => _set(_d.copyWith(brothers: v))),
      ),
      _label(tr('Total number of sisters')),
      PickerField(
        key: const Key('pick_sisters'),
        icon: Icons.woman_outlined,
        value: _d.sisters,
        hint: tr('Select'),
        onTap: () => _choose(tr('Total number of sisters'), OptionLists.siblingNumbers,
            (String v) => _set(_d.copyWith(sisters: v))),
      ),
    ];
  }

  /// In their own words, and what they enjoy: the last part of "about you",
  /// as in the profile steps.
  List<Widget> _aboutYou() {
    return <Widget>[
      _heading(tr('About you')),
      _label(tr('In your own words')),
      _text('about_me', _about, tr('A few lines in your own words'), lines: 4, max: 1000),
      InterestsFields(draft: _d, onChanged: _set),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final bool canSave = _dirty && !_busy;
    return Scaffold(
      backgroundColor: AppTheme.paper,
      appBar: AppBar(
        title: Text(tr('Edit Biodata')),
        actions: <Widget>[
          IconButton(
            tooltip: tr('Save changes'),
            onPressed: canSave ? _save : null,
            icon: Icon(
              Icons.save_outlined,
              color: canSave ? AppTheme.brand : AppTheme.slate300,
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 120),
        children: <Widget>[
          ..._photos(),
          // In the order of the profile steps: everything about the member.
          ..._basics(),
          ..._family(),
          ..._education(),
          ..._aboutYou(),
          const SizedBox(height: 26),
          PrimaryButton(
            key: const Key('edit_save'),
            label: _busy && !_uploading ? tr('Saving…') : tr('Save Changes'),
            icon: Icons.check_rounded,
            progress: _busy && !_uploading,
            onPressed: canSave ? _save : null,
          ),
          const SizedBox(height: 14),
          InfoBanner(
            icon: Icons.fact_check_outlined,
            text: tr('Our team reviews every change before other members see it. Photo changes are saved as you make them.'),
            variant: InfoVariant.neutral,
            tight: true,
          ),
        ],
      ),
    );
  }
}
