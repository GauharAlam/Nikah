import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../app_router.dart';
import '../../data/backend.dart';
import '../../data/option_lists.dart';
import '../../l10n/app_strings.dart';
import '../../models/partner_prefs.dart';
import '../../models/verification_doc.dart';
import '../../models/ward_profile.dart';
import '../../providers/app_store.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_buttons.dart';
import '../../widgets/interests_fields.dart';
import '../../widgets/app_snacks.dart';
import '../../widgets/onboarding_shell.dart';
import '../../widgets/partner_prefs_fields.dart';
import '../../widgets/photo_manager.dart';
import '../../widgets/upload_progress.dart';
import '../../services/privacy_shield.dart';
import '../../widgets/picker_sheets.dart';

/// The six profile steps. Each Next saves the draft, so a member resumes
/// where they stopped, on any device.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  static const int _maxPhotos = 6;

  late WardProfile _d;
  late int _step;
  bool _busy = false;
  String? _error;
  late final TextEditingController _name;
  late final TextEditingController _company;
  late final TextEditingController _invite;
  late final TextEditingController _about;
  late final TextEditingController _familyBackground;
  late final TextEditingController _familyLocation;
  late final TextEditingController _career;
  late final TextEditingController _subjectPhone;

  /// Saves what has been filled in a moment after the last change, so leaving
  /// by mistake never loses it. Coming back opens the same step, as it was.
  Timer? _autosave;
  bool _dirty = false;
  late final AppStore _store;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _d = context.read<AppStore>().profile ?? const WardProfile(phoneCode: '+91');
    _step = _d.onboardingStep.clamp(1, OnboardingShell.totalSteps);
    _name = TextEditingController(text: _d.displayName);
    _company = TextEditingController(text: _d.company);
    _invite = TextEditingController(text: _d.inviteCode);
    _about = TextEditingController(text: _d.aboutMe);
    _familyBackground = TextEditingController(text: _d.familyBackground);
    _familyLocation = TextEditingController(text: _d.familyLocation);
    _career = TextEditingController(text: _d.careerDescription);
    _subjectPhone = TextEditingController(text: _d.subjectPhone);
    _store = context.read<AppStore>();
    for (final TextEditingController c in _typed) {
      c.addListener(_scheduleSave);
    }
    // The app going to the background (home button, a call, being swiped
    // away) saves at once, rather than waiting for the timer.
    _lifecycle = AppLifecycleListener(onHide: _saveNow, onPause: _saveNow);
  }

  List<TextEditingController> get _typed => <TextEditingController>[
        _name, _company, _invite, _about, _familyBackground, _familyLocation, _career, _subjectPhone,
      ];

  /// Whatever is on screen, with the step the member is on.
  WardProfile get _snapshot => _withTyped().copyWith(onboardingStep: _step);

  void _scheduleSave() {
    _dirty = true;
    _autosave?.cancel();
    _autosave = Timer(const Duration(milliseconds: 1200), _saveNow);
  }

  /// Saves now if anything changed since the last save. A failed save is
  /// quiet: the next change or Next tries again, and Next says if it fails.
  Future<void> _saveNow() async {
    _autosave?.cancel();
    _autosave = null;
    if (!_dirty || _busy || !_store.isSignedIn) return;
    _dirty = false;
    try {
      await _store.saveDraft(_snapshot);
    } on Object {
      _dirty = true; // Kept on screen; tried again with the next change.
    }
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _autosave?.cancel();
    if (_dirty) {
      // Saved after this frame: the store tells the router, which may not
      // rebuild while this screen is being taken down.
      final WardProfile snapshot = _snapshot;
      if (_store.isSignedIn) scheduleMicrotask(() => _store.saveDraft(snapshot).catchError((Object _) {}));
    }
    _name.dispose();
    _company.dispose();
    _invite.dispose();
    _about.dispose();
    _familyBackground.dispose();
    _familyLocation.dispose();
    _career.dispose();
    _subjectPhone.dispose();
    super.dispose();
  }

  void _set(WardProfile next) {
    setState(() {
      _d = next;
      _error = null;
    });
    _scheduleSave();
  }

  WardProfile _withTyped() => _d.copyWith(
        displayName: _name.text.trim(),
        company: _company.text.trim(),
        inviteCode: _invite.text.trim().toUpperCase(),
        aboutMe: _about.text.trim(),
        familyBackground: _familyBackground.text.trim(),
        familyLocation: _familyLocation.text.trim(),
        careerDescription: _career.text.trim(),
        subjectPhone: _subjectPhone.text.trim(),
      );

  /// What stops the current step being completed, if anything.
  String? _problem(WardProfile d) {
    final AppStore store = context.read<AppStore>();
    switch (_step) {
      case 1:
        if (d.displayName.length < 2) return tr('Enter your full name.');
        if (!d.hasGender) return tr('Select your gender.');
        if (d.dateOfBirth == null) return tr('Select your date of birth.');
        if ((d.age ?? 0) < 18) return tr('You must be at least 18.');
        if (d.maritalStatus.isEmpty) return tr('Select your marital status.');
        if (d.marriageReadiness.isEmpty) return tr('Select your marriage readiness.');
        if (d.maritalStatus != OptionLists.maritalStatus.first && d.children.isEmpty) {
          return tr('Tell us about children.');
        }
        if (d.city.isEmpty) return tr('Choose your home city.');
        if (store.requirePhone && store.verifiedPhone.isEmpty) return tr('Verify your phone number.');
      case 2:
        if (d.managedBy == 'family' && !d.candidateConsent) {
          return tr('Confirm that the person has agreed to this profile.');
        }
        if (d.managedBy == 'family' && !RegExp(r'^\+[1-9]\d{6,14}$').hasMatch(d.subjectPhone)) {
          return tr('Enter their phone number, starting with the country code.');
        }
        if (d.height.isEmpty) return tr('Select your height.');
        if (d.madhab.isEmpty) return tr('Select your school of thought.');
      case 3:
        // Your future partner: everything on it is optional.
        break;
      case 4:
        if (d.almaMaters.isEmpty) return tr('Select your alma mater.');
        if (d.qualification.isEmpty) return tr('Select your qualification.');
        if (store.graduatesOnly && OptionLists.qualifications[d.qualification] == false) {
          return tr('This community is for graduates and degree students.');
        }
        if (d.profession.isEmpty) return tr('Select your profession.');
        if (!d.workSameAsHome && d.workCity.isEmpty) return tr('Choose your current city.');
      case 5:
        if (d.photos.isEmpty) return tr('Add at least one photo.');
      case 6:
        final VerificationDoc id = store.verificationDocs
            .firstWhere((VerificationDoc x) => x.id == 'name-proof');
        if (store.requireIdProof && id.status.needsUpload) {
          return tr('Upload your ID to continue.');
        }
      case 7:
        if (!d.intentConfirmed) return tr('Confirm that you are here for marriage.');
        if (!d.dataConsent) return tr('Agree to how your details are used.');
    }
    return null;
  }

  Future<void> _next() async {
    if (_busy) return;
    final WardProfile typed = _withTyped();
    final String? problem = _problem(typed);
    setState(() => _error = problem);
    if (problem != null) return;
    _autosave?.cancel();
    _dirty = false;
    setState(() => _busy = true);
    final AppStore store = context.read<AppStore>();
    try {
      if (_step == OnboardingShell.totalSteps) {
        await store.saveDraft(typed);
        await store.submitProfile();
      } else {
        final WardProfile next = typed.copyWith(onboardingStep: _step + 1);
        await store.saveDraft(next);
        if (mounted) {
          setState(() {
            _d = next;
            _step++;
          });
        }
      }
    } on BackendException catch (e) {
      _dirty = true;
      if (mounted) showAppSnack(context, e.message);
    } on Object {
      _dirty = true;
      if (mounted) showAppSnack(context, 'Could not save. Please try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// One step back, keeping everything filled in on this one.
  void _back() {
    if (_busy) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _d = _withTyped();
      _error = null;
      _step--;
    });
    _dirty = true;
    _saveNow();
  }

  /// Leaves the profile for now. It is saved first, so the member can come back
  /// and carry on from this step.
  Future<void> _exit() async {
    if (_busy) return;
    FocusScope.of(context).unfocus();
    await _saveNow();
    if (!mounted) return;
    showAppSnack(context, tr('Saved. You can finish your profile any time.'));
    final ReviewStage stage = _store.reviewStage;
    context.go(stage == ReviewStage.changesRequested || stage == ReviewStage.rejected
        ? AppRoutes.reviewStatus
        : AppRoutes.homeDiscovery);
  }

  Future<void> _pickDob() async {
    final DateTime now = DateTime.now();
    final DateTime latest = DateTime(now.year - 18, now.month, now.day);
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _d.dateOfBirth ?? DateTime(now.year - 25),
      firstDate: DateTime(now.year - 80),
      lastDate: latest,
    );
    if (picked != null) _set(_d.copyWith(dateOfBirth: picked));
  }

  Future<void> _uploadAll(List<XFile> files) async {
    if (files.isEmpty || !mounted) return;
    final AppStore store = context.read<AppStore>();
    setState(() => _busy = true);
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
      _set(_d.copyWith(photos: <String>[..._d.photos, ...stored]));
      await store.saveDraft(_d);
    } on BackendException catch (e) {
      if (mounted) showAppSnack(context, e.message);
    } on Object {
      if (mounted) showAppSnack(context, 'Upload failed. Please try again.');
    } finally {
      if (mounted) {
        setState(() => _busy = false);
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
    _set(_d.copyWith(photos: next));
    try {
      await context.read<AppStore>().saveDraft(_d);
    } on Object {
      if (mounted) showAppSnack(context, 'Could not save. Please try again.');
    }
  }

  Future<void> _removePhoto(String stored) async {
    final AppStore store = context.read<AppStore>();
    try {
      await store.removePhoto(stored);
      _set(_d.copyWith(photos: _d.photos.where((String p) => p != stored).toList()));
    } on Object {
      if (mounted) showAppSnack(context, 'Could not remove that photo.');
    }
  }

  Widget _label(String text, {bool required = false, int? count, int? max}) {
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
          const Spacer(),
          if (max != null) Text('$count/$max', style: AppTheme.bodySmall),
        ],
      ),
    );
  }

  Widget _picker({
    required Key key,
    required IconData icon,
    required String value,
    required String hint,
    required VoidCallback onTap,
  }) {
    return PickerField(key: key, icon: icon, value: value, hint: hint, onTap: onTap);
  }

  Future<void> _choose(String title, List<String> options, void Function(String) apply) async {
    final String? v = await showOptionSheet(context, title: title, options: options);
    if (v != null) apply(v);
  }

  Widget _whoStep() {
    Widget option(String value, IconData icon, String title, String body) {
      final bool on = _d.managedBy == value;
      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: InkWell(
          key: Key('who_$value'),
          borderRadius: BorderRadius.circular(16),
          onTap: () => _set(_d.copyWith(managedBy: value)),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: on ? AppTheme.brand : AppTheme.slate200, width: on ? 1.6 : 1),
            ),
            child: Row(
              children: <Widget>[
                Icon(icon, color: AppTheme.brand),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(title, style: AppTheme.ts(15.5, FontWeight.w800, color: AppTheme.slate900)),
                      const SizedBox(height: 2),
                      Text(body, style: AppTheme.bodySmall),
                    ],
                  ),
                ),
                Icon(
                  on ? Icons.check_circle_rounded : Icons.radio_button_unchecked,
                  color: on ? AppTheme.brand : AppTheme.slate300,
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Column(
      children: <Widget>[
        option('self', Icons.person_outline_rounded, tr('Myself'), tr('I am creating this profile for myself')),
        option('family', Icons.people_outline_rounded, tr('A family Member'), tr('I am helping a family member')),
        if (_d.managedBy == 'family')
          CheckboxListTile(
            key: const Key('candidate_consent'),
            contentPadding: EdgeInsets.zero,
            title: Text(tr('The person this profile is for has agreed to it and is 18 or older.')),
            value: _d.candidateConsent,
            onChanged: (bool? v) => _set(_d.copyWith(candidateConsent: v ?? false)),
          ),
        if (_d.managedBy == 'family') ...<Widget>[
          _label(tr('Their phone number'), required: true),
          TextField(
            key: const Key('subject_phone'),
            controller: _subjectPhone,
            keyboardType: TextInputType.phone,
            inputFormatters: <TextInputFormatter>[LengthLimitingTextInputFormatter(16)],
            decoration: const InputDecoration(hintText: '+91…'),
          ),
          const SizedBox(height: 6),
          Text(
            tr('They will confirm this profile from their own phone before it can go live.'),
            style: AppTheme.bodySmall,
          ),
        ],
      ],
    );
  }

  Widget _basicsStep() {
    final DateTime? dob = _d.dateOfBirth;
    final String home = <String>[_d.city, _d.homeState]
        .where((String s) => s.isNotEmpty)
        .join(', ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _label(tr('Full name'), required: true, count: _name.text.length, max: 20),
        TextField(
          key: const Key('full_name'),
          controller: _name,
          textCapitalization: TextCapitalization.words,
          inputFormatters: <TextInputFormatter>[LengthLimitingTextInputFormatter(20)],
          decoration: InputDecoration(hintText: tr('Enter your full name')),
          onChanged: (_) => setState(() {}),
        ),
        _label(tr('Gender'), required: true),
        _picker(
          key: const Key('pick_gender'),
          icon: Icons.wc_rounded,
          value: _d.hasGender ? _d.gender.title : '',
          hint: tr('Select your gender'),
          onTap: () => _choose(tr('Select gender'), <String>['Male', 'Female'], (String v) {
            _set(_d.copyWith(
              hasGender: true,
              gender: v == 'Male' ? Gender.male : Gender.female,
            ));
          }),
        ),
        _label(tr('Date of birth'), required: true),
        _picker(
          key: const Key('pick_dob'),
          icon: Icons.calendar_month_outlined,
          value: dob == null ? '' : '${dob.day}/${dob.month}/${dob.year}',
          hint: tr('Select your date of birth'),
          onTap: _pickDob,
        ),
        _label(tr('Marital status'), required: true),
        _picker(
          key: const Key('pick_marital'),
          icon: Icons.favorite_border_rounded,
          value: _d.maritalStatus,
          hint: tr('Select marital status'),
          onTap: () => _choose(tr('Marital Status'), OptionLists.maritalStatus,
              (String v) => _set(_d.copyWith(maritalStatus: v))),
        ),
        _label(tr('Marriage readiness'), required: true),
        _picker(
          key: const Key('pick_readiness'),
          icon: Icons.schedule_rounded,
          value: _d.marriageReadiness,
          hint: tr('Select marriage readiness'),
          onTap: () => _choose(tr('Marriage readiness'), OptionLists.marriageReadiness,
              (String v) => _set(_d.copyWith(marriageReadiness: v))),
        ),
        if (_d.maritalStatus.isNotEmpty &&
            _d.maritalStatus != OptionLists.maritalStatus.first) ...<Widget>[
          _label(tr('Children'), required: true),
          _picker(
            key: const Key('pick_children'),
            icon: Icons.child_care_rounded,
            value: _d.children,
            hint: tr('Select'),
            onTap: () => _choose(tr('Children'), OptionLists.children,
                (String v) => _set(_d.copyWith(children: v))),
          ),
        ],
        _label(tr('Home city'), required: true),
        _picker(
          key: const Key('pick_home'),
          icon: Icons.home_outlined,
          value: home,
          hint: tr('Choose home city'),
          onTap: () async {
            final PickedLocation? p = await showLocationSheet(
              context,
              title: tr('Your home city'),
              initial: PickedLocation(_d.country, _d.homeState, _d.city),
            );
            if (p != null) {
              _set(_d.copyWith(country: p.country, homeState: p.region, city: p.city));
            }
          },
        ),
        _label(tr('Preferred language')),
        _picker(
          key: const Key('pick_language'),
          icon: Icons.translate_rounded,
          value: _d.preferredLanguage,
          hint: tr('Select language'),
          onTap: () => _choose(tr('Preferred language'), OptionLists.languages,
              (String v) => _set(_d.copyWith(preferredLanguage: v))),
        ),
        _label(tr('Phone number'), required: context.watch<AppStore>().requirePhone),
        _phoneRow(),
      ],
    );
  }

  Widget _phoneRow() {
    final String phone = context.watch<AppStore>().verifiedPhone;
    if (phone.isNotEmpty) {
      return ListTile(
        key: const Key('phone_verified'),
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.verified_rounded, color: AppTheme.brand),
        title: Text(phone),
        subtitle: Text(tr('Verified. Never shown without your consent.')),
      );
    }
    return ListTile(
      key: const Key('verify_phone'),
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Icons.phone_iphone_rounded, color: AppTheme.goldDeep),
      title: Text(tr('Verify your phone number')),
      subtitle: Text(context.watch<AppStore>().requirePhone
          ? tr('Needed before you can submit your profile.')
          : tr('Optional. Without one, your email is shared when you accept a contact request.')),
      trailing: const Icon(Icons.chevron_right_rounded),
      onTap: () => context.push(AppRoutes.verifyPhone),
    );
  }

  Widget _workCity() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _label(tr('Work city')),
        if (!_d.workSameAsHome)
          _picker(
            key: const Key('pick_work'),
            icon: Icons.work_outline_rounded,
            value: _d.workCity,
            hint: tr('Current city'),
            onTap: () async {
              final PickedLocation? p =
                  await showLocationSheet(context, title: tr('Your current city'));
              if (p != null) _set(_d.copyWith(workCity: p.city));
            },
          ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(tr('Same as home city')),
          subtitle: Text(tr('Turn off if you live or work in a different city.')),
          value: _d.workSameAsHome,
          onChanged: (bool v) => _set(_d.copyWith(workSameAsHome: v)),
        ),
      ],
    );
  }

  Widget _text(
    String key,
    String label,
    String hint,
    TextEditingController controller, {
    int lines = 1,
    int max = 300,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _label(label),
        TextField(
          key: Key(key),
          controller: controller,
          maxLines: lines,
          inputFormatters: <TextInputFormatter>[LengthLimitingTextInputFormatter(max)],
          decoration: InputDecoration(hintText: hint),
        ),
      ],
    );
  }

  Widget _personalFamilyStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(tr('Who is looking for a Nikah match?'),
            style: AppTheme.ts(14.5, FontWeight.w800, color: AppTheme.slate900)),
        const SizedBox(height: 10),
        _whoStep(),
        _label(tr('Height'), required: true),
        _picker(
          key: const Key('pick_height'),
          icon: Icons.height_rounded,
          value: _d.height,
          hint: tr('Select your height'),
          onTap: () => _choose(tr('Height'), OptionLists.heights,
              (String v) => _set(_d.copyWith(height: v))),
        ),
        _text('about_me', tr('About you'), tr('A few lines in your own words'), _about, lines: 3, max: 1000),
        _label(tr('Caste (optional)')),
        _picker(
          key: const Key('pick_caste'),
          icon: Icons.people_outline_rounded,
          value: _d.caste,
          hint: tr('Select caste'),
          onTap: () => _choose('Caste', OptionLists.castes,
              (String v) => _set(_d.copyWith(caste: v))),
        ),
        if (_d.caste.isNotEmpty && _d.caste != OptionLists.noCaste)
          SwitchListTile(
            key: const Key('show_caste'),
            contentPadding: EdgeInsets.zero,
            title: Text(tr('Show caste on my profile')),
            value: _d.showCaste,
            onChanged: (bool v) => _set(_d.copyWith(showCaste: v)),
          ),
        _label(tr('Sect (optional)')),
        _picker(
          key: const Key('pick_sect'),
          icon: Icons.mosque_outlined,
          value: _d.sect,
          hint: tr('Select sect'),
          onTap: () => _choose('Sect', OptionLists.sects,
              (String v) => _set(_d.copyWith(sect: v))),
        ),
        _label(tr('School of thought'), required: true),
        _picker(
          key: const Key('pick_madhab'),
          icon: Icons.menu_book_outlined,
          value: _d.madhab,
          hint: tr('Select school of thought'),
          onTap: () => _choose(tr('School of thought'), OptionLists.madhabs,
              (String v) => _set(_d.copyWith(madhab: v))),
        ),
        const SizedBox(height: 18),
        Text(tr('Your family'), style: AppTheme.ts(14.5, FontWeight.w800, color: AppTheme.slate900)),
        Text(tr('Optional. Shared only with people you match with.'), style: AppTheme.bodySmall),
        _label(tr('Family type')),
        _picker(
          key: const Key('pick_family_type'),
          icon: Icons.home_work_outlined,
          value: _d.familyType,
          hint: tr('Select'),
          onTap: () => _choose(tr('Family type'), OptionLists.familyTypes,
              (String v) => _set(_d.copyWith(familyType: v))),
        ),
        _label(tr('Family values')),
        _picker(
          key: const Key('pick_family_values'),
          icon: Icons.volunteer_activism_outlined,
          value: _d.familyValues,
          hint: tr('Select'),
          onTap: () => _choose(tr('Family values'), OptionLists.familyValues,
              (String v) => _set(_d.copyWith(familyValues: v))),
        ),
        _label(tr('Total number of brothers')),
        _picker(
          key: const Key('pick_brothers'),
          icon: Icons.man_outlined,
          value: _d.brothers,
          hint: tr('Select'),
          onTap: () => _choose(tr('Total number of brothers'), OptionLists.siblingNumbers,
              (String v) => _set(_d.copyWith(brothers: v))),
        ),
        _label(tr('Total number of sisters')),
        _picker(
          key: const Key('pick_sisters'),
          icon: Icons.woman_outlined,
          value: _d.sisters,
          hint: tr('Select'),
          onTap: () => _choose(tr('Total number of sisters'), OptionLists.siblingNumbers,
              (String v) => _set(_d.copyWith(sisters: v))),
        ),
        _text('family_location', tr('Family location'), tr('City or town'), _familyLocation, max: 100),
        _text('family_background', tr('Family background'), tr('A short summary'), _familyBackground, lines: 3, max: 800),
        InterestsFields(draft: _d, onChanged: _set),
      ],
    );
  }

  Widget _educationStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _label(tr('Alma mater'), required: true),
        _picker(
          key: const Key('pick_alma'),
          icon: Icons.account_balance_outlined,
          value: _d.almaMaters.join(', '),
          hint: tr('Select Alma Mater'),
          onTap: () async {
            final List<String>? v =
                await showAlmaMaterSheet(context, selected: _d.almaMaters);
            if (v != null) _set(_d.copyWith(almaMaters: v));
          },
        ),
        _label(tr('Education (completed / pursuing)'), required: true),
        _picker(
          key: const Key('pick_qualification'),
          icon: Icons.school_outlined,
          value: _d.qualification,
          hint: tr('Select qualification'),
          onTap: () => _choose('Qualification', OptionLists.qualifications.keys.toList(),
              (String v) => _set(_d.copyWith(qualification: v))),
        ),
        _label(tr('Education status')),
        _picker(
          key: const Key('pick_education_status'),
          icon: Icons.history_edu_outlined,
          value: _d.educationStatus,
          hint: tr('Select'),
          onTap: () => _choose(tr('Education status'), OptionLists.educationStatuses,
              (String v) => _set(_d.copyWith(educationStatus: v))),
        ),
        _label(tr('Graduation year')),
        _picker(
          key: const Key('pick_graduation_year'),
          icon: Icons.event_outlined,
          value: _d.graduationYear,
          hint: tr('Select'),
          onTap: () => _choose(
            tr('Graduation year'),
            <String>[for (int y = DateTime.now().year + 6; y >= 1970; y--) '$y'],
            (String v) => _set(_d.copyWith(graduationYear: v)),
          ),
        ),
        if (OptionLists.qualifications[_d.qualification] == false) ...<Widget>[
          const SizedBox(height: 6),
          Text(
            tr('This community is for graduates and degree students.'),
            style: AppTheme.ts(12.5, FontWeight.w600, color: AppTheme.danger),
          ),
        ],
        _label(tr('Profession'), required: true),
        _picker(
          key: const Key('pick_profession'),
          icon: Icons.work_outline_rounded,
          value: _d.profession,
          hint: tr('Select profession'),
          onTap: () => _choose(tr('Profession'), OptionLists.professions,
              (String v) => _set(_d.copyWith(profession: v))),
        ),
        _label(tr('Employment status')),
        _picker(
          key: const Key('pick_employment'),
          icon: Icons.badge_outlined,
          value: _d.employmentStatus,
          hint: tr('Select'),
          onTap: () => _choose(tr('Employment status'), OptionLists.employmentStatuses,
              (String v) => _set(_d.copyWith(employmentStatus: v))),
        ),
        _label(tr('Income range')),
        _picker(
          key: const Key('pick_income'),
          icon: Icons.currency_rupee_rounded,
          value: _d.incomeRange,
          hint: tr('Select'),
          onTap: () => _choose(tr('Income range'), OptionLists.incomeRanges,
              (String v) => _set(_d.copyWith(incomeRange: v))),
        ),
        _label(tr('Company / business name'), count: _company.text.length, max: 40),
        TextField(
          key: const Key('company'),
          controller: _company,
          inputFormatters: <TextInputFormatter>[LengthLimitingTextInputFormatter(40)],
          decoration: InputDecoration(hintText: tr('Employer, business, or institution')),
          onChanged: (_) => setState(() {}),
        ),
        _workCity(),
        _text('career', tr('About your work'), tr('A few lines about your career'), _career, lines: 3, max: 800),
      ],
    );
  }

  Widget _photoStep() {
    Widget avoid(String text) => Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const Icon(Icons.close_rounded, size: 15, color: AppTheme.danger),
              const SizedBox(width: 10),
              Flexible(
                child: Text(text, style: AppTheme.ts(14, FontWeight.w600, color: AppTheme.slate600)),
              ),
            ],
          ),
        );
    return Column(
      children: <Widget>[
        PhotoManager(
          photos: _d.photos,
          rejected: context.watch<AppStore>().rejectedPhotos,
          onRemove: _removePhoto,
          onReorder: _reorderPhotos,
          onAdd: _busy ? null : _pickPhotos,
          slots: _maxPhotos,
        ),
        const SizedBox(height: 6),
        TextButton.icon(
          key: const Key('take_photo'),
          onPressed: _busy ? null : _takePhoto,
          icon: const Icon(Icons.photo_camera_outlined),
          label: Text(tr('Take a photo')),
        ),
        const SizedBox(height: 6),
        Material(
          color: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: const BorderSide(color: AppTheme.slate200),
          ),
          clipBehavior: Clip.antiAlias,
          child: SwitchListTile(
            key: const Key('photos_after_match'),
            contentPadding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
            title: Text(tr('Mask my profile'), style: AppTheme.ts(15, FontWeight.w700, color: AppTheme.slate900)),
            subtitle: Text(tr('Others see a blurred photo until you match'), style: AppTheme.bodySmall),
            value: _d.photoPrivacy == 'matches',
            onChanged: (bool v) =>
                _set(_d.copyWith(photoPrivacy: v ? 'matches' : 'everyone')),
          ),
        ),
        const SizedBox(height: 18),
        Align(
          alignment: Alignment.centerLeft,
          child: Text(tr('PLEASE AVOID'), style: AppTheme.ts(11.5, FontWeight.w800, color: AppTheme.slate400)),
        ),
        const SizedBox(height: 10),
        avoid(tr('AI-edited or filtered photos')),
        avoid(tr('Blurry or dark photos')),
        avoid(tr('Group photos')),
        const SizedBox(height: 16),
        Text(tr('Who sees your photos'),
            style: AppTheme.ts(13.5, FontWeight.w800, color: AppTheme.brand)),
        Text(
          // Test builds allow screenshots, so they make no promise about them.
          PrivacyShield.blocksScreenshots
              ? tr('Only reviewed photos are shown. We block screenshots where the phone allows it, but no app can prevent every copy.')
              : tr('Only reviewed photos are shown. No app can prevent every copy, so share photos you are comfortable with.'),
          style: AppTheme.bodySmall,
        ),
      ],
    );
  }

  Widget _verificationStep() {
    final AppStore store = context.watch<AppStore>();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          store.requireIdProof
              ? tr('Your ID is needed to go live. Our team reviews it and it is never shown to members.')
              : tr('Upload documents to earn the verified badge.'),
          style: AppTheme.bodySmall,
        ),
        const SizedBox(height: 6),
        for (final VerificationDoc doc in store.verificationDocs)
          ListTile(
            key: Key('step_doc_${doc.id}'),
            contentPadding: EdgeInsets.zero,
            title: Text(doc.title),
            subtitle: Text(doc.rejectionReason.isEmpty
                ? doc.status.label
                : '${doc.status.label}: ${doc.rejectionReason}'),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => context.push(AppRoutes.verifyProfile),
          ),
        const SizedBox(height: 10),
        Text(
          tr('A badge means our team reviewed the evidence you sent. It is not a background check or a guarantee.'),
          style: AppTheme.bodySmall,
        ),
      ],
    );
  }

  /// Step 3: who they hope to marry, on a page of its own.
  Widget _partnerStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Container(
          key: const Key('partner_step_note'),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppTheme.goldAccent.withValues(alpha: 0.18),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Icon(Icons.favorite_border_rounded, size: 20, color: AppTheme.goldDeep),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  tr('This page is about the person you hope to marry, not about you. All of it is optional, and you can change it any time from the Me tab.'),
                  style: AppTheme.ts(13, FontWeight.w600, color: AppTheme.slate700),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        PartnerPrefsFields(
          value: _d.partnerPrefs,
          onChanged: (PartnerPrefs v) => _set(_d.copyWith(partnerPrefs: v)),
        ),
      ],
    );
  }

  Widget _reviewStep() {
    Widget row(IconData icon, String k, String v) => v.isEmpty
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Icon(icon, size: 16, color: AppTheme.brand),
                const SizedBox(width: 8),
                SizedBox(width: 100, child: Text(k, style: AppTheme.bodySmall)),
                Expanded(
                  child: Text(v, style: AppTheme.ts(13.5, FontWeight.w600, color: AppTheme.slate900)),
                ),
              ],
            ),
          );
    Widget section(String title, int step, List<Widget> rows) => Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(title, style: AppTheme.ts(14.5, FontWeight.w800, color: AppTheme.slate900)),
                  ),
                  TextButton(
                    key: Key('edit_step_$step'),
                    onPressed: () {
                      setState(() => _step = step);
                      _scheduleSave();
                    },
                    child: Text(tr('Edit')),
                  ),
                ],
              ),
              ...rows,
            ],
          ),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        section(tr('Basic information'), 1, <Widget>[
          row(Icons.person_outline_rounded, tr('Name'), _d.displayName),
          row(Icons.favorite_border_rounded, tr('Status'), tr(_d.maritalStatus)),
          row(Icons.event_available_outlined, tr('Readiness'), tr(_d.marriageReadiness)),
          row(Icons.place_outlined, tr('Home'), <String>[_d.city, _d.homeState, _d.country].where((String s) => s.isNotEmpty).join(', ')),
        ]),
        section(tr('Personal and family'), 2, <Widget>[
          row(Icons.edit_note_rounded, tr('Managed by'), _d.managedBy == 'family' ? tr('A family Member') : tr('Myself')),
          row(Icons.groups_outlined, tr('Caste'), _d.caste),
          row(Icons.height_rounded, tr('Height'), _d.height),
          row(Icons.home_outlined, tr('Family type'), _d.familyType),
          row(Icons.home_work_outlined, tr('Family location'), _d.familyLocation),
        ]),
        section(tr('Your future partner'), 3, <Widget>[
          row(Icons.favorite_border_rounded, tr('Looking for'), partnerPrefsSummary(_d.partnerPrefs)),
        ]),
        section(tr('Education & profession'), 4, <Widget>[
          row(Icons.account_balance_outlined, tr('Alma mater'), _d.almaMaters.join(', ')),
          row(Icons.school_outlined, tr('Education'), _d.qualification),
          row(Icons.work_outline_rounded, tr('Profession'), <String>[_d.profession, _d.company].where((String s) => s.isNotEmpty).join(', ')),
        ]),
        section(tr('Photos'), 5, <Widget>[
          row(Icons.photo_library_outlined, tr('Photos'), '${_d.photos.length}'),
          row(
            Icons.visibility_outlined,
            tr('Who sees them'),
            _d.photoPrivacy == 'matches' ? tr('Only people you match with') : tr('Members who see your profile'),
          ),
        ]),
        ListTile(
          key: const Key('add_deen'),
          contentPadding: EdgeInsets.zero,
          title: Text(tr('Deen and values (optional)')),
          subtitle: Text(tr('Prayer, Quran and lifestyle')),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () async {
            final AppStore s = context.read<AppStore>();
            await s.saveDraft(_withTyped());
            if (!mounted) return;
            await context.push(AppRoutes.practice);
            if (mounted && s.profile != null) _set(s.profile!);
          },
        ),
        const SizedBox(height: 8),
        TextField(
          key: const Key('invite_code_input'),
          controller: _invite,
          maxLength: 6,
          textCapitalization: TextCapitalization.characters,
          decoration: InputDecoration(
            hintText: tr('Invite code (optional)'),
            counterText: '',
          ),
        ),
        CheckboxListTile(
          key: const Key('confirm_intent'),
          contentPadding: EdgeInsets.zero,
          title: Text(tr('I am here for marriage, and my details are true.')),
          value: _d.intentConfirmed,
          onChanged: (bool? v) => _set(_d.copyWith(intentConfirmed: v ?? false)),
        ),
        CheckboxListTile(
          key: const Key('confirm_consent'),
          contentPadding: EdgeInsets.zero,
          title: Text(
            tr('I agree that my details, photos and documents are used for review and matching, '
            'as described in the Privacy Policy.'),
          ),
          value: _d.dataConsent,
          onChanged: (bool? v) => _set(_d.copyWith(dataConsent: v ?? false)),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final (String title, String? subtitle, Widget body) = switch (_step) {
      1 => (tr('Basic information'), null, _basicsStep()),
      2 => (tr('Personal and family'), null, _personalFamilyStep()),
      3 => (tr('Your future partner'), tr('Who you are looking for'), _partnerStep()),
      4 => (tr('Education & profession'), null, _educationStep()),
      5 => (tr('Add your photos'), tr('Add at least one clear photo of yourself. The first is your main photo.'), _photoStep()),
      6 => (tr('Verification'), null, _verificationStep()),
      _ => (tr('Review and submit'), 'Our team checks every profile.', _reviewStep()),
    };
    final bool needsPhotos = _step == 5 && _d.photos.isEmpty;
    // Back goes to the previous step; on the first step it saves and leaves.
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, _) {
        if (didPop) return;
        _step > 1 ? _back() : _exit();
      },
      child: OnboardingShell(
        step: _step,
        title: title,
        subtitle: subtitle,
        onBack: _step > 1 ? _back : _exit,
        backIcon: _step > 1 ? Icons.arrow_back_rounded : Icons.close_rounded,
        backTooltip: _step > 1 ? tr('Back') : tr('Save and exit'),
        bottom: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  _error!,
                  key: const Key('onboarding_error'),
                  textAlign: TextAlign.center,
                  style: AppTheme.ts(13, FontWeight.w600, color: AppTheme.danger),
                ),
              ),
            Row(
              children: <Widget>[
                if (_step > 1) ...<Widget>[
                  SizedBox(
                    height: 54,
                    child: OutlinedButton.icon(
                      key: const Key('onboarding_back'),
                      style: OutlinedButton.styleFrom(
                        shape: const StadiumBorder(),
                        padding: const EdgeInsets.symmetric(horizontal: 18),
                      ),
                      onPressed: _busy ? null : _back,
                      icon: const Icon(Icons.arrow_back_rounded, size: 18),
                      label: Text(tr('Back')),
                    ),
                  ),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: PrimaryButton(
                    key: const Key('onboarding_next'),
                    label: _busy
                        ? tr('Please wait…')
                        : needsPhotos
                            ? tr('Add photos')
                            : _step == OnboardingShell.totalSteps
                                ? tr('Submit for review')
                                : tr('Next'),
                    icon: needsPhotos ? Icons.add_photo_alternate_outlined : Icons.arrow_forward_rounded,
                    progress: _busy,
                    onPressed: _busy ? null : (needsPhotos ? _pickPhotos : _next),
                  ),
                ),
              ],
            ),
          ],
        ),
        child: body,
      ),
    );
  }
}
