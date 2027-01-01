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
import '../../widgets/live_photo.dart';
import '../../widgets/onboarding_shell.dart';
import '../../widgets/partner_prefs_fields.dart';
import '../../widgets/profile_form.dart';
import '../../widgets/photo_manager.dart';
import '../../widgets/upload_progress.dart';
import '../../services/privacy_shield.dart';
import '../../widgets/address_fields.dart';
import '../../widgets/picker_sheets.dart';

/// The eight profile steps, in three parts: about the member (1 to 5), their
/// future partner (6), and the last checks (7 and 8). Each Next saves the
/// draft, so a member resumes where they stopped, on any device.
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

  /// Counts problems shown, so the message shakes each time.
  int _errors = 0;

  /// Which way the last move went, so the next step slides in from that side.
  bool _forward = true;

  /// A part just finished: the page between parts shows before the next step.
  ProfilePart? _breakAfter;

  /// Opened with Edit from the review: Next goes straight back to it.
  bool _fromReview = false;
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

  bool _livePhotoMissing(AppStore store) =>
      store.requireLivePhoto &&
      store.verificationDocs.any((VerificationDoc x) => x.id == VerificationDoc.livePhoto && x.status.needsUpload);

  /// What stops the current step being completed, if anything.
  String? _problem(WardProfile d) => _problemAt(_step, d);

  String? _problemAt(int step, WardProfile d) {
    final AppStore store = context.read<AppStore>();
    switch (step) {
      case 1:
        if (d.managedBy == 'family' && !d.candidateConsent) {
          return tr('Confirm that the person has agreed to this profile.');
        }
        if (d.managedBy == 'family' && !RegExp(r'^\+[1-9]\d{6,14}$').hasMatch(d.subjectPhone)) {
          return tr('Enter their phone number, starting with the country code.');
        }
        if (d.displayName.length < 2) return tr('Enter your full name.');
        if (!d.hasGender) return tr('Select your gender.');
        if (d.dateOfBirth == null) return tr('Select your date of birth.');
        if (!store.oldEnough(d)) return store.ageRule;
        if (d.height.isEmpty) return tr('Select your height.');
        if (d.maritalStatus.isEmpty) return tr('Select your marital status.');
        if (d.maritalStatus != OptionLists.maritalStatus.first && d.children.isEmpty) {
          return tr('Tell us about children.');
        }
        if (d.marriageReadiness.isEmpty) return tr('Select your marriage readiness.');
        if (store.requirePhone && store.verifiedPhone.isEmpty) return tr('Verify your phone number.');
      case 2:
        if (d.city.isEmpty) return tr('Choose your permanent address.');
        if (!d.workSameAsHome && d.workCity.isEmpty) return tr('Choose your current address.');
      case 3:
        if (d.madhab.isEmpty) return tr('Select your school of thought.');
        if (d.prayerFrequency == null) return tr('Tell us how regularly you pray.');
        if (d.quranComfort == null) return tr('Tell us how comfortable you are reciting the Quran.');
      case 4:
        if (d.almaMaters.isEmpty) return tr('Select your alma mater.');
        if (d.qualification.isEmpty) return tr('Select your qualification.');
        if (store.graduatesOnly && OptionLists.qualifications[d.qualification] == false) {
          return tr('This community is for graduates and degree students.');
        }
        if (d.profession.isEmpty) return tr('Select your profession.');
      case 5:
        if (d.photos.isEmpty) return tr('Add at least one photo.');
        if (_livePhotoMissing(store)) return tr('Take a live photo to continue.');
      case 6:
        // Your future partner: everything on it is optional.
        break;
      case 7:
        final VerificationDoc id = store.verificationDocs
            .firstWhere((VerificationDoc x) => x.id == 'name-proof');
        if (store.requireIdProof && id.status.needsUpload) {
          return tr('Upload your ID to continue.');
        }
      case 8:
        // A draft from an older build may have skipped a question asked since.
        for (int earlier = 1; earlier < 8; earlier++) {
          final String? missing = _problemAt(earlier, d);
          if (missing != null) return missing;
        }
        if (!d.intentConfirmed) return tr('Confirm that you are here for marriage.');
        if (!d.dataConsent) return tr('Agree to how your details are used.');
    }
    return null;
  }

  Future<void> _next() async {
    if (_busy) return;
    // The page between two parts only needs a tap to go on.
    if (_breakAfter != null) {
      setState(() {
        _breakAfter = null;
        _forward = true;
      });
      return;
    }
    final WardProfile typed = _withTyped();
    final String? problem = _problem(typed);
    setState(() {
      _error = problem;
      if (problem != null) _errors++;
    });
    if (problem != null) return;
    FocusScope.of(context).unfocus();
    _autosave?.cancel();
    _dirty = false;
    setState(() => _busy = true);
    final AppStore store = context.read<AppStore>();
    try {
      if (_step == OnboardingShell.totalSteps) {
        await store.saveDraft(typed);
        await store.submitProfile();
      } else {
        final int to = _fromReview ? OnboardingShell.totalSteps : _step + 1;
        final WardProfile next = typed.copyWith(onboardingStep: to);
        await store.saveDraft(next);
        if (mounted) {
          final ProfilePart from = ProfileStep.of(_step).part;
          setState(() {
            _d = next;
            _forward = true;
            // Finishing a part is marked with a page of its own.
            _breakAfter = !_fromReview && ProfileStep.of(to).part != from ? from : null;
            _fromReview = false;
            _step = to;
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
      _forward = false;
      _fromReview = false;
      // From the page between parts too, back is the last step of the part before.
      _step--;
      _breakAfter = null;
    });
    _dirty = true;
    _saveNow();
  }

  /// Opens one step from the review; Next brings the member back to it.
  void _edit(int step) {
    setState(() {
      _d = _withTyped();
      _forward = false;
      _fromReview = true;
      _step = step;
      _error = null;
    });
    _scheduleSave();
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
    final DateTime? picked = await pickBirthDate(context, _d.dateOfBirth);
    if (picked != null && mounted) _setIfOldEnough(_d.copyWith(dateOfBirth: picked));
  }

  /// Keeps a new date of birth or gender only if they are then old enough to
  /// marry. Typed answers save themselves, and a saved one that is too young
  /// would close the form.
  void _setIfOldEnough(WardProfile next) {
    final AppStore store = context.read<AppStore>();
    if (next.dateOfBirth == null || store.oldEnough(next)) {
      _set(next);
      return;
    }
    setState(() {
      _error = store.ageRule;
      _errors++;
    });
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

  Future<void> _choose(String title, List<String> options, void Function(String) apply) async {
    final String? v = await showOptionSheet(context, title: title, options: options);
    if (v != null) apply(v);
  }

  /// A typed answer, with its label and how much room is left.
  Widget _text(
    String key,
    String label,
    String hint,
    TextEditingController controller, {
    int lines = 1,
    int max = 300,
    bool required = false,
    bool counter = false,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        FieldLabel(label, required: required, count: counter ? controller.text.length : null, max: counter ? max : null),
        TextField(
          key: Key(key),
          controller: controller,
          maxLines: lines,
          minLines: 1,
          textCapitalization: lines > 1 ? TextCapitalization.sentences : TextCapitalization.words,
          inputFormatters: <TextInputFormatter>[LengthLimitingTextInputFormatter(max)],
          decoration: InputDecoration(hintText: hint),
          onChanged: counter ? (_) => setState(() {}) : null,
        ),
      ],
    );
  }

  // ─── Part 1: about you ──────────────────────────────────────────────────

  /// Step 1: who the profile is for, and the basics.
  Widget _basicsStep() {
    final bool family = _d.managedBy == 'family';
    return StaggerIn(
      children: <Widget>[
        FormCard(
          icon: Icons.person_search_rounded,
          title: tr('Who is looking for a Nikah match?'),
          children: <Widget>[
            ChoiceTile(
              key: const Key('who_self'),
              icon: Icons.person_rounded,
              title: tr('Myself'),
              body: tr('I am creating this profile for myself'),
              selected: !family,
              onTap: () => _set(_d.copyWith(managedBy: 'self')),
            ),
            ChoiceTile(
              key: const Key('who_family'),
              icon: Icons.people_rounded,
              title: tr('A family Member'),
              body: tr('I am helping a family member'),
              selected: family,
              onTap: () => _set(_d.copyWith(managedBy: 'family')),
            ),
            AnimatedSize(
              duration: motion(context, 260),
              curve: Curves.easeOutCubic,
              child: !family
                  ? const SizedBox(width: double.infinity)
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        const SizedBox(height: 6),
                        CheckboxListTile(
                          key: const Key('candidate_consent'),
                          contentPadding: EdgeInsets.zero,
                          controlAffinity: ListTileControlAffinity.leading,
                          title: Text(tr('The person this profile is for has agreed to it and is 18 or older.'),
                              style: AppTheme.ts(13.5, FontWeight.w600, color: AppTheme.slate700)),
                          value: _d.candidateConsent,
                          onChanged: (bool? v) => _set(_d.copyWith(candidateConsent: v ?? false)),
                        ),
                        FieldLabel(tr('Their phone number'), required: true),
                        TextField(
                          key: const Key('subject_phone'),
                          controller: _subjectPhone,
                          keyboardType: TextInputType.phone,
                          inputFormatters: <TextInputFormatter>[LengthLimitingTextInputFormatter(16)],
                          decoration: const InputDecoration(hintText: '+91…'),
                        ),
                        const SizedBox(height: 6),
                        Text(tr('They will confirm this profile from their own phone before it can go live.'),
                            style: AppTheme.bodySmall),
                      ],
                    ),
            ),
          ],
        ),
        FormCard(
          icon: Icons.badge_rounded,
          title: family ? tr('About them') : tr('About you'),
          children: <Widget>[
            _text('full_name', tr('Full name'), tr('Enter your full name'), _name,
                max: 20, required: true, counter: true),
            FieldLabel(tr('Gender'), required: true),
            ChoicePills(
              keyPrefix: 'gender',
              options: const <String>['Male', 'Female'],
              value: _d.hasGender ? _d.gender.title : '',
              labels: <String, String>{
                'Male': genderLabel(Gender.male),
                'Female': genderLabel(Gender.female),
              },
              onChanged: (String v) =>
                  _setIfOldEnough(_d.copyWith(hasGender: true, gender: v == 'Male' ? Gender.male : Gender.female)),
            ),
            GenderNote(gender: _d.hasGender ? _d.gender : null),
            FieldLabel(tr('Date of birth'), required: true),
            PickerField(
              key: const Key('pick_dob'),
              icon: Icons.cake_outlined,
              value: birthDateText(_d.dateOfBirth),
              hint: tr('Select your date of birth'),
              onTap: _pickDob,
            ),
            FieldLabel(tr('Height'), required: true),
            PickerField(
              key: const Key('pick_height'),
              icon: Icons.height_rounded,
              value: _d.height,
              hint: tr('Select your height'),
              onTap: () => _choose(tr('Height'), OptionLists.heights, (String v) => _set(_d.copyWith(height: v))),
            ),
          ],
        ),
        FormCard(
          icon: Icons.favorite_rounded,
          title: tr('Marriage'),
          children: <Widget>[
            FieldLabel(tr('Marital status'), required: true),
            ChoicePills(
              keyPrefix: 'marital',
              options: OptionLists.maritalStatus,
              value: _d.maritalStatus,
              onChanged: (String v) => _set(_d.copyWith(maritalStatus: v)),
            ),
            AnimatedSize(
              duration: motion(context, 260),
              curve: Curves.easeOutCubic,
              child: _d.maritalStatus.isEmpty || _d.maritalStatus == OptionLists.maritalStatus.first
                  ? const SizedBox(width: double.infinity)
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        FieldLabel(tr('Children'), required: true),
                        ChoicePills(
                          keyPrefix: 'children',
                          options: OptionLists.children,
                          value: _d.children,
                          onChanged: (String v) => _set(_d.copyWith(children: v)),
                        ),
                      ],
                    ),
            ),
            FieldLabel(tr('Marriage readiness'), required: true),
            ChoicePills(
              keyPrefix: 'readiness',
              options: OptionLists.marriageReadiness,
              value: _d.marriageReadiness,
              onChanged: (String v) => _set(_d.copyWith(marriageReadiness: v)),
            ),
          ],
        ),
        FormCard(
          icon: Icons.phone_iphone_rounded,
          title: tr('Phone number'),
          subtitle: context.watch<AppStore>().requirePhone
              ? tr('Needed before you can submit your profile.')
              : tr('Optional. Without one, your email is shared when you accept a contact request.'),
          children: <Widget>[_phoneRow()],
        ),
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
        title: Text(phone, style: AppTheme.ts(15, FontWeight.w700, color: AppTheme.slate900)),
        subtitle: Text(tr('Verified. Never shown without your consent.'), style: AppTheme.bodySmall),
      );
    }
    return ListTile(
      key: const Key('verify_phone'),
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Icons.sms_outlined, color: AppTheme.goldDeep),
      title: Text(tr('Verify your phone number'), style: AppTheme.ts(15, FontWeight.w700, color: AppTheme.slate900)),
      trailing: const Icon(Icons.chevron_right_rounded),
      onTap: () => context.push(AppRoutes.verifyPhone),
    );
  }

  /// Step 2: where home is, now and always.
  Widget _addressStep() {
    return StaggerIn(
      children: <Widget>[
        FormCard(
          icon: Icons.home_rounded,
          title: tr('Your address'),
          children: <Widget>[
            AddressFields(
              value: _d,
              onChanged: _set,
              label: (String text, bool required) => FieldLabel(text, required: required),
            ),
          ],
        ),
        FormCard(
          icon: Icons.translate_rounded,
          title: tr('Family and language'),
          children: <Widget>[
            _text('family_location', tr('Family location'), tr('City or town'), _familyLocation, max: 100),
            FieldLabel(tr('Preferred language')),
            PickerField(
              key: const Key('pick_language'),
              icon: Icons.translate_rounded,
              value: _d.preferredLanguage,
              hint: tr('Select language'),
              onTap: () => _choose(tr('Preferred language'), OptionLists.languages,
                  (String v) => _set(_d.copyWith(preferredLanguage: v))),
            ),
          ],
        ),
      ],
    );
  }

  void _toggleLifestyle(String option) {
    final List<String> now = _d.halalLifestyle;
    _set(_d.copyWith(
      halalLifestyle: now.contains(option)
          ? now.where((String o) => o != option).toList()
          : <String>[...now, option],
    ));
  }

  /// Step 3: what they follow, how they practise, and their family.
  Widget _deenFamilyStep() {
    return StaggerIn(
      children: <Widget>[
        FormCard(
          icon: Icons.mosque_rounded,
          title: tr('Your deen'),
          children: <Widget>[
            FieldLabel(tr('School of thought'), required: true),
            ChoicePills(
              keyPrefix: 'madhab',
              options: OptionLists.madhabs,
              value: _d.madhab,
              onChanged: (String v) => _set(_d.copyWith(madhab: v)),
            ),
            FieldLabel(tr('Sect (optional)')),
            ChoicePills(
              keyPrefix: 'sect',
              options: OptionLists.sects,
              value: _d.sect,
              clearable: true,
              onChanged: (String v) => _set(_d.copyWith(sect: v)),
            ),
            FieldLabel(tr('Caste (optional)')),
            PickerField(
              key: const Key('pick_caste'),
              icon: Icons.people_outline_rounded,
              value: _d.caste,
              hint: tr('Select caste'),
              onTap: () => _choose('Caste', OptionLists.castes, (String v) => _set(_d.copyWith(caste: v))),
            ),
            if (_d.caste.isNotEmpty && _d.caste != OptionLists.noCaste)
              SwitchListTile(
                key: const Key('show_caste'),
                contentPadding: EdgeInsets.zero,
                title: Text(tr('Show caste on my profile'), style: AppTheme.ts(14, FontWeight.w600, color: AppTheme.slate800)),
                value: _d.showCaste,
                onChanged: (bool v) => _set(_d.copyWith(showCaste: v)),
              ),
          ],
        ),
        FormCard(
          icon: Icons.menu_book_rounded,
          title: tr('Salah and Quran'),
          subtitle: tr('Answer honestly. Members see your salah and lifestyle on your profile.'),
          children: <Widget>[
            FieldLabel(tr('How regularly do you pray?'), required: true),
            for (final PrayerFrequency f in PrayerFrequency.values)
              ChoiceTile(
                key: Key('prayer_${f.name}'),
                icon: prayerIcon(f),
                title: tr(f.label),
                body: tr(f.detail ?? ''),
                selected: _d.prayerFrequency == f,
                onTap: () => _set(_d.copyWith(prayerFrequency: f)),
              ),
            FieldLabel(tr('How comfortable are you reciting the Quran?'), required: true),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                for (final QuranComfort c in QuranComfort.values)
                  ChoicePill(
                    key: Key('quran_${c.name}'),
                    label: tr(c.label),
                    selected: _d.quranComfort == c,
                    onTap: () => _set(_d.copyWith(quranComfort: c)),
                  ),
              ],
            ),
            FieldLabel(tr('Halal lifestyle (optional)')),
            Text(tr('Choose all that describe you.'), style: AppTheme.bodySmall),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                for (final String option in OptionLists.halalLifestyle)
                  ChoicePill(
                    key: Key('lifestyle_$option'),
                    label: tr(option),
                    selected: _d.halalLifestyle.contains(option),
                    onTap: () => _toggleLifestyle(option),
                  ),
              ],
            ),
          ],
        ),
        FormCard(
          icon: Icons.family_restroom_rounded,
          title: tr('Your family'),
          subtitle: tr('Optional. Shared only with people you match with.'),
          children: <Widget>[
            FieldLabel(tr('Family type')),
            ChoicePills(
              keyPrefix: 'family_type',
              options: OptionLists.familyTypes,
              value: _d.familyType,
              clearable: true,
              onChanged: (String v) => _set(_d.copyWith(familyType: v)),
            ),
            FieldLabel(tr('Family values')),
            ChoicePills(
              keyPrefix: 'family_values',
              options: OptionLists.familyValues,
              value: _d.familyValues,
              clearable: true,
              onChanged: (String v) => _set(_d.copyWith(familyValues: v)),
            ),
            FieldLabel(tr('Total number of brothers')),
            ChoicePills(
              keyPrefix: 'brothers',
              options: OptionLists.siblingNumbers,
              value: _d.brothers,
              clearable: true,
              onChanged: (String v) => _set(_d.copyWith(brothers: v)),
            ),
            FieldLabel(tr('Total number of sisters')),
            ChoicePills(
              keyPrefix: 'sisters',
              options: OptionLists.siblingNumbers,
              value: _d.sisters,
              clearable: true,
              onChanged: (String v) => _set(_d.copyWith(sisters: v)),
            ),
            _text('family_background', tr('Family background'), tr('A short summary'), _familyBackground,
                lines: 3, max: 800),
          ],
        ),
      ],
    );
  }

  /// Step 4: where they studied and what they do.
  Widget _educationStep() {
    return StaggerIn(
      children: <Widget>[
        FormCard(
          icon: Icons.school_rounded,
          title: tr('Studies'),
          children: <Widget>[
            FieldLabel(tr('Alma mater'), required: true),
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
            FieldLabel(tr('Education (completed / pursuing)'), required: true),
            PickerField(
              key: const Key('pick_qualification'),
              icon: Icons.workspace_premium_outlined,
              value: _d.qualification,
              hint: tr('Select qualification'),
              onTap: () => _choose('Qualification', OptionLists.qualifications.keys.toList(),
                  (String v) => _set(_d.copyWith(qualification: v))),
            ),
            if (OptionLists.qualifications[_d.qualification] == false) ...<Widget>[
              const SizedBox(height: 8),
              Text(tr('This community is for graduates and degree students.'),
                  style: AppTheme.ts(12.5, FontWeight.w600, color: AppTheme.danger)),
            ],
            FieldLabel(tr('Education status')),
            ChoicePills(
              keyPrefix: 'education_status',
              options: OptionLists.educationStatuses,
              value: _d.educationStatus,
              clearable: true,
              onChanged: (String v) => _set(_d.copyWith(educationStatus: v)),
            ),
            FieldLabel(tr('Graduation year')),
            PickerField(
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
          ],
        ),
        FormCard(
          icon: Icons.work_rounded,
          title: tr('Work'),
          children: <Widget>[
            FieldLabel(tr('Profession'), required: true),
            PickerField(
              key: const Key('pick_profession'),
              icon: Icons.work_outline_rounded,
              value: _d.profession,
              hint: tr('Select profession'),
              onTap: () => _choose(tr('Profession'), OptionLists.professions,
                  (String v) => _set(_d.copyWith(profession: v))),
            ),
            FieldLabel(tr('Employment status')),
            ChoicePills(
              keyPrefix: 'employment',
              options: OptionLists.employmentStatuses,
              value: _d.employmentStatus,
              clearable: true,
              onChanged: (String v) => _set(_d.copyWith(employmentStatus: v)),
            ),
            FieldLabel(tr('Income range')),
            ChoicePills(
              keyPrefix: 'income',
              options: OptionLists.incomeRanges,
              value: _d.incomeRange,
              clearable: true,
              onChanged: (String v) => _set(_d.copyWith(incomeRange: v)),
            ),
            _text('company', tr('Company / business name'), tr('Employer, business, or institution'), _company,
                max: 40, counter: true),
            _text('career', tr('About your work'), tr('A few lines about your career'), _career, lines: 3, max: 800),
          ],
        ),
      ],
    );
  }

  /// Step 5: in their own words, what they enjoy, and photos.
  Widget _aboutPhotosStep() {
    Widget avoid(String text) => Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(
            children: <Widget>[
              const Icon(Icons.close_rounded, size: 15, color: AppTheme.danger),
              const SizedBox(width: 10),
              Flexible(child: Text(text, style: AppTheme.ts(13.5, FontWeight.w600, color: AppTheme.slate600))),
            ],
          ),
        );
    return StaggerIn(
      children: <Widget>[
        FormCard(
          icon: Icons.edit_note_rounded,
          title: tr('In your own words'),
          children: <Widget>[
            _text('about_me', tr('About you'), tr('A few lines in your own words'), _about, lines: 4, max: 1000),
            InterestsFields(draft: _d, onChanged: _set),
          ],
        ),
        FormCard(
          icon: Icons.photo_library_rounded,
          title: tr('Add your photos'),
          subtitle: tr('Add at least one clear photo of yourself. The first is your main photo.'),
          children: <Widget>[
            const SizedBox(height: 8),
            PhotoManager(
              photos: _d.photos,
              rejected: context.watch<AppStore>().rejectedPhotos,
              onRemove: _removePhoto,
              onReorder: _reorderPhotos,
              onAdd: _busy ? null : _pickPhotos,
              slots: _maxPhotos,
            ),
            const SizedBox(height: 4),
            Center(
              child: TextButton.icon(
                key: const Key('take_photo'),
                onPressed: _busy ? null : _takePhoto,
                icon: const Icon(Icons.photo_camera_outlined),
                label: Text(tr('Take a photo')),
              ),
            ),
            LivePhotoCard(required: context.watch<AppStore>().requireLivePhoto),
            SwitchListTile(
              key: const Key('photos_after_match'),
              contentPadding: EdgeInsets.zero,
              title: Text(tr('Mask my profile'), style: AppTheme.ts(15, FontWeight.w700, color: AppTheme.slate900)),
              subtitle: Text(tr('Others see a blurred photo until you match'), style: AppTheme.bodySmall),
              value: _d.photoPrivacy == 'matches',
              onChanged: (bool v) => _set(_d.copyWith(photoPrivacy: v ? 'matches' : 'everyone')),
            ),
            const SizedBox(height: 10),
            Text(tr('PLEASE AVOID'), style: AppTheme.ts(11.5, FontWeight.w800, color: AppTheme.slate400)),
            const SizedBox(height: 8),
            avoid(tr('AI-edited or filtered photos')),
            avoid(tr('Blurry or dark photos')),
            avoid(tr('Group photos')),
            const SizedBox(height: 8),
            Text(tr('Who sees your photos'), style: AppTheme.ts(13.5, FontWeight.w800, color: AppTheme.brand)),
            const SizedBox(height: 2),
            Text(
              // Test builds allow screenshots, so they make no promise about them.
              PrivacyShield.blocksScreenshots
                  ? tr('Only reviewed photos are shown. We block screenshots where the phone allows it, but no app can prevent every copy.')
                  : tr('Only reviewed photos are shown. No app can prevent every copy, so share photos you are comfortable with.'),
              style: AppTheme.bodySmall,
            ),
          ],
        ),
      ],
    );
  }

  // ─── Part 2: your future partner ────────────────────────────────────────

  /// Step 6: who they hope to marry, on a page of its own.
  Widget _partnerStep() {
    return StaggerIn(
      children: <Widget>[
        Container(
          key: const Key('partner_step_note'),
          margin: const EdgeInsets.only(bottom: 16),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            gradient: LinearGradient(colors: <Color>[
              AppTheme.moonlight.withValues(alpha: 0.35),
              AppTheme.brandSoft,
            ]),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Icon(Icons.favorite_rounded, size: 20, color: AppTheme.goldDeep),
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
        FormCard(
          icon: Icons.favorite_border_rounded,
          title: tr('Your future partner'),
          children: <Widget>[
            PartnerPrefsFields(
              value: _d.partnerPrefs,
              onChanged: (PartnerPrefs v) => _set(_d.copyWith(partnerPrefs: v)),
            ),
          ],
        ),
      ],
    );
  }

  // ─── Part 3: finish ─────────────────────────────────────────────────────

  /// Step 7: documents for the verified badge.
  Widget _verificationStep() {
    final AppStore store = context.watch<AppStore>();
    return StaggerIn(
      children: <Widget>[
        FormCard(
          icon: Icons.verified_user_rounded,
          title: tr('Your documents'),
          subtitle: store.requireIdProof
              ? tr('Your ID is needed to go live. Our team reviews it and it is never shown to members.')
              : tr('Upload documents to earn the verified badge.'),
          children: <Widget>[
            for (final VerificationDoc doc in store.verificationDocs)
              ListTile(
                key: Key('step_doc_${doc.id}'),
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  doc.status.needsUpload ? Icons.upload_file_rounded : Icons.task_alt_rounded,
                  color: doc.status.needsUpload ? AppTheme.slate400 : AppTheme.brand,
                ),
                title: Text(doc.title, style: AppTheme.ts(14.5, FontWeight.w700, color: AppTheme.slate900)),
                subtitle: Text(
                  doc.rejectionReason.isEmpty ? doc.status.label : '${doc.status.label}: ${doc.rejectionReason}',
                  style: AppTheme.bodySmall,
                ),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => context.push(AppRoutes.verifyProfile),
              ),
            const SizedBox(height: 6),
            Text(
              tr('A badge means our team reviewed the evidence you sent. It is not a background check or a guarantee.'),
              style: AppTheme.bodySmall,
            ),
          ],
        ),
      ],
    );
  }

  /// Step 8: everything at a glance, in the three parts, then send.
  Widget _reviewStep() {
    final WardProfile d = _withTyped();
    Widget row(IconData icon, String k, String v) => v.isEmpty
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Icon(icon, size: 16, color: AppTheme.brand),
                const SizedBox(width: 8),
                SizedBox(width: 104, child: Text(k, style: AppTheme.bodySmall)),
                Expanded(child: Text(v, style: AppTheme.ts(13.5, FontWeight.w600, color: AppTheme.slate900))),
              ],
            ),
          );
    Widget stepCard(int step, List<Widget> rows) {
      final ProfileStep s = ProfileStep.of(step);
      final bool missing = _problemAt(step, d) != null;
      return Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.fromLTRB(14, 6, 6, 10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: missing ? AppTheme.danger.withValues(alpha: 0.5) : AppTheme.slate100),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Icon(s.icon, size: 18, color: AppTheme.brand),
                const SizedBox(width: 8),
                Expanded(child: Text(tr(s.short), style: AppTheme.ts(14.5, FontWeight.w800, color: AppTheme.slate900))),
                if (missing)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(color: AppTheme.dangerBg, borderRadius: BorderRadius.circular(10)),
                    child: Text(tr('Needs a look'), style: AppTheme.ts(11, FontWeight.w800, color: AppTheme.danger)),
                  ),
                TextButton(key: Key('edit_step_$step'), onPressed: () => _edit(step), child: Text(tr('Edit'))),
              ],
            ),
            ...rows,
          ],
        ),
      );
    }

    Widget partHeader(ProfilePart part) => Padding(
          padding: const EdgeInsets.only(top: 8, bottom: 10),
          child: Row(
            children: <Widget>[
              Container(
                width: 28,
                height: 28,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: AppTheme.brandGradient,
                ),
                child: Icon(part.icon, size: 15, color: Colors.white),
              ),
              const SizedBox(width: 10),
              Expanded(child: Text(tr(part.title), style: AppTheme.serif(20, color: AppTheme.night))),
            ],
          ),
        );

    return StaggerIn(
      children: <Widget>[
        partHeader(ProfilePart.you),
        stepCard(1, <Widget>[
          row(Icons.edit_note_rounded, tr('Managed by'), d.managedBy == 'family' ? tr('A family Member') : tr('Myself')),
          row(Icons.person_outline_rounded, tr('Name'), d.displayName),
          row(Icons.wc_rounded, tr('Profile of'), d.hasGender ? genderLabel(d.gender) : ''),
          row(Icons.height_rounded, tr('Height'), d.height),
          row(Icons.favorite_border_rounded, tr('Status'), tr(d.maritalStatus)),
          row(Icons.event_available_outlined, tr('Readiness'), tr(d.marriageReadiness)),
        ]),
        stepCard(2, <Widget>[
          row(Icons.home_outlined, tr('Permanent address'), d.permanentAddress),
          if (!d.workSameAsHome) row(Icons.location_city_outlined, tr('Current address'), d.currentAddress),
          row(Icons.home_work_outlined, tr('Family location'), d.familyLocation),
        ]),
        stepCard(3, <Widget>[
          row(Icons.menu_book_outlined, tr('School of thought'), tr(d.madhab)),
          row(Icons.mosque_outlined, tr('Sect'), tr(d.sect)),
          row(Icons.groups_outlined, tr('Caste'), d.caste),
          row(Icons.schedule_rounded, tr('Salah'), tr(d.prayerFrequency?.label ?? '')),
          row(Icons.auto_stories_outlined, tr('Quran'), tr(d.quranComfort?.label ?? '')),
          row(Icons.eco_outlined, tr('Halal lifestyle'), d.halalLifestyle.map(tr).join(', ')),
          row(Icons.family_restroom_outlined, tr('Family type'), tr(d.familyType)),
        ]),
        stepCard(4, <Widget>[
          row(Icons.account_balance_outlined, tr('Alma mater'), d.almaMaters.join(', ')),
          row(Icons.school_outlined, tr('Education'), d.qualification),
          row(Icons.work_outline_rounded, tr('Profession'),
              <String>[tr(d.profession), d.company].where((String s) => s.isNotEmpty).join(', ')),
        ]),
        stepCard(5, <Widget>[
          row(Icons.photo_library_outlined, tr('Photos'), '${d.photos.length}'),
          row(
            Icons.visibility_outlined,
            tr('Who sees them'),
            d.photoPrivacy == 'matches' ? tr('Only people you match with') : tr('Members who see your profile'),
          ),
          row(Icons.interests_outlined, tr('Interests'), d.interests.map(tr).join(', ')),
        ]),
        partHeader(ProfilePart.partner),
        stepCard(6, <Widget>[
          row(Icons.favorite_border_rounded, tr('Looking for'), partnerPrefsSummary(d.partnerPrefs)),
        ]),
        partHeader(ProfilePart.finish),
        FormCard(
          icon: Icons.task_alt_rounded,
          title: tr('Before you send'),
          children: <Widget>[
            TextField(
              key: const Key('invite_code_input'),
              controller: _invite,
              maxLength: 6,
              textCapitalization: TextCapitalization.characters,
              decoration: InputDecoration(
                hintText: tr('Invite code (optional)'),
                prefixIcon: const Icon(Icons.card_giftcard_rounded),
                counterText: '',
              ),
            ),
            const SizedBox(height: 6),
            CheckboxListTile(
              key: const Key('confirm_intent'),
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              title: Text(tr('I am here for marriage, and my details are true.'),
                  style: AppTheme.ts(13.5, FontWeight.w600, color: AppTheme.slate800)),
              value: d.intentConfirmed,
              onChanged: (bool? v) => _set(_d.copyWith(intentConfirmed: v ?? false)),
            ),
            CheckboxListTile(
              key: const Key('confirm_consent'),
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              title: Text(
                tr('I agree that my details, photos and documents are used for review and matching, '
                'as described in the Privacy Policy.'),
                style: AppTheme.ts(13.5, FontWeight.w600, color: AppTheme.slate800),
              ),
              value: d.dataConsent,
              onChanged: (bool? v) => _set(_d.copyWith(dataConsent: v ?? false)),
            ),
          ],
        ),
      ],
    );
  }

  String get _nextLabel {
    if (_busy) return tr('Please wait…');
    if (_breakAfter != null) return tr('Continue');
    if (_step == 5 && _d.photos.isEmpty) return tr('Add photos');
    if (_step == 5 && _livePhotoMissing(context.read<AppStore>())) return tr('Take a live photo');
    if (_step == OnboardingShell.totalSteps) return tr('Submit for review');
    if (_fromReview) return tr('Save and back to review');
    return trArgs('Next: {step}', <String, Object>{'step': tr(ProfileStep.of(_step + 1).short)});
  }

  @override
  Widget build(BuildContext context) {
    final ProfilePart? breakAfter = _breakAfter;
    final Widget body = breakAfter != null
        ? PartBreak(done: breakAfter, next: ProfileStep.of(_step).part)
        : switch (_step) {
            1 => _basicsStep(),
            2 => _addressStep(),
            3 => _deenFamilyStep(),
            4 => _educationStep(),
            5 => _aboutPhotosStep(),
            6 => _partnerStep(),
            7 => _verificationStep(),
            _ => _reviewStep(),
          };
    final bool needsPhotos = breakAfter == null && _step == 5 && _d.photos.isEmpty;
    // The photos are there: the same button now takes the live photo.
    final bool needsLive =
        breakAfter == null && _step == 5 && !needsPhotos && _livePhotoMissing(context.watch<AppStore>());
    final bool canGoBack = _step > 1 || breakAfter != null;
    // Back goes to the previous step; on the first step it saves and leaves.
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, _) {
        if (didPop) return;
        canGoBack ? _back() : _exit();
      },
      child: OnboardingShell(
        step: _step,
        breakAfter: breakAfter,
        forward: _forward,
        onBack: canGoBack ? _back : _exit,
        backIcon: canGoBack ? Icons.arrow_back_rounded : Icons.close_rounded,
        backTooltip: canGoBack ? tr('Back') : tr('Save and exit'),
        bottom: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            AnimatedSize(
              duration: motion(context, 220),
              child: _error == null
                  ? const SizedBox(width: double.infinity)
                  : Shake(
                      trigger: _errors,
                      child: Container(
                        width: double.infinity,
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(color: AppTheme.dangerBg, borderRadius: BorderRadius.circular(14)),
                        child: Row(
                          children: <Widget>[
                            const Icon(Icons.info_outline_rounded, size: 18, color: AppTheme.danger),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _error!,
                                key: const Key('onboarding_error'),
                                style: AppTheme.ts(13, FontWeight.w700, color: AppTheme.danger),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
            ),
            Row(
              children: <Widget>[
                if (canGoBack) ...<Widget>[
                  SizedBox(
                    width: 54,
                    height: 54,
                    child: OutlinedButton(
                      key: const Key('onboarding_back'),
                      style: OutlinedButton.styleFrom(
                        shape: const CircleBorder(),
                        padding: EdgeInsets.zero,
                        side: const BorderSide(color: AppTheme.slate200),
                      ),
                      onPressed: _busy ? null : _back,
                      child: Icon(Icons.arrow_back_rounded, semanticLabel: tr('Back')),
                    ),
                  ),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: PrimaryButton(
                    key: const Key('onboarding_next'),
                    label: _nextLabel,
                    icon: needsPhotos
                        ? Icons.add_photo_alternate_outlined
                        : needsLive
                        ? Icons.photo_camera_outlined
                        : _step == OnboardingShell.totalSteps
                            ? Icons.send_rounded
                            : Icons.arrow_forward_rounded,
                    progress: _busy,
                    onPressed: _busy
                        ? null
                        : needsPhotos
                            ? _pickPhotos
                            : needsLive
                                ? () => takeLivePhoto(context, context.read<AppStore>())
                                : _next,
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
