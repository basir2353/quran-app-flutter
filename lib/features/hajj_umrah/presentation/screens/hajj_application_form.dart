import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:quran_app/core/theme/app_colors.dart';
import 'package:quran_app/core/theme/app_radius.dart';
import 'package:quran_app/core/theme/app_spacing.dart';
import 'package:quran_app/core/widgets/responsive_scaffold.dart';
import '../../data/ethiopia_locations.dart';
import '../../data/hajj_application_draft.dart';
import '../../data/hajj_draft_storage.dart';
import '../../data/hajj_service.dart';
import '../providers/hajj_providers.dart';
import '../widgets/hajj_flow_shell.dart';

const _months = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

/// Ethiopian mobile: fixed country code +251, local subscriber number is 9 digits.
const _kEthiopiaDialCode = '+251';
const _kEthiopiaLocalMobileLength = 9;

enum _DraftDialogChoice { resume, startFresh, goBack }

class HajjApplicationForm extends ConsumerStatefulWidget {
  const HajjApplicationForm({
    super.key,
    this.preselectedPackageId,
    this.preselectedPackageName,
    this.preselectedType,
    this.resumeDraft = false,
    this.skipDraftPrompt = false,
  });
  final String? preselectedPackageId;
  final String? preselectedPackageName;
  final String? preselectedType;

  /// When true (e.g. from landing "Continue draft"), load saved draft immediately.
  final bool resumeDraft;

  /// When true, do not ask to resume — used after "Start fresh" from the dialog.
  final bool skipDraftPrompt;

  @override
  ConsumerState<HajjApplicationForm> createState() =>
      _HajjApplicationFormState();
}

class _HajjApplicationFormState extends ConsumerState<HajjApplicationForm>
    with WidgetsBindingObserver {
  final _pageController = PageController();
  int _currentStep = 0;
  static const int _totalSteps = 7;

  // ── Step form keys ────────────────────────────────────────────────────────
  final _keys = List.generate(7, (_) => GlobalKey<FormState>());

  // ── Step 1 — Personal Info ────────────────────────────────────────────────
  String _type = 'Hajj';
  final _fullNameCtrl = TextEditingController();
  final _arabicNameCtrl = TextEditingController();
  String _gender = 'Male';
  DateTime? _dob;
  final _phoneCtrl = TextEditingController();
  late String _homeRegion;
  late String _homeCity;
  final _homeCityOtherCtrl = TextEditingController();
  final _emergNameCtrl = TextEditingController();
  final _emergPhoneCtrl = TextEditingController();

  // ── Step 2 — Identity & Passport ─────────────────────────────────────────
  final _nationalIdCtrl = TextEditingController();
  final _residenceIdCtrl = TextEditingController();
  final _passportNumCtrl = TextEditingController();
  DateTime? _passportExpiry;

  // ── Step 3 — Travel Preferences ──────────────────────────────────────────
  String _travelType = 'Group';
  late String _departureRegion;
  late String _departureCity;
  final _departureCityOtherCtrl = TextEditingController();
  String _travelMonth = 'January';
  int _travelerCount = 1;
  final List<_CompanionTravelerFields> _companions = [];
  bool _previousHajj = false;
  bool _flightIncluded = false;

  // ── Step 4 — Accommodation ────────────────────────────────────────────────
  String _roomPreference = 'Double';
  bool _makkahMadinah = false;

  // ── Step 5 — Special Needs ────────────────────────────────────────────────
  final _healthCtrl = TextEditingController();
  bool _wheelchair = false;
  final _mahramNameCtrl = TextEditingController();
  final _mahramRelCtrl = TextEditingController();
  final _mahramPassCtrl = TextEditingController();

  // ── Step 6 — Documents ────────────────────────────────────────────────────
  File? _passportFile;
  File? _idFrontFile;
  File? _idBackFile;
  File? _photoFile;

  // ── Step 7 — Package & Review ─────────────────────────────────────────────
  String _packageType = 'Economy';
  String? _packageId;
  final _notesCtrl = TextEditingController();
  bool _termsAccepted = false;

  /// When true, [dispose] does not write a draft (successful submit).
  bool _suppressDraftSave = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _type = widget.preselectedType ?? 'Hajj';
    _packageId = widget.preselectedPackageId;
    _travelMonth = _months[DateTime.now().month - 1];
    final cat = EthiopiaLocationCatalog.instance;
    final r0 = cat.regionsOrdered.first;
    _homeRegion = r0;
    _homeCity = cat.defaultCityForRegion(r0);
    _departureRegion = r0;
    _departureCity = cat.defaultCityForRegion(r0);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (widget.resumeDraft) {
        unawaited(_restoreDraftFromStorage());
      } else if (!widget.skipDraftPrompt) {
        unawaited(_promptResumeDraftIfNeeded());
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.detached) {
      unawaited(_persistDraftSilently());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (!_suppressDraftSave) {
      unawaited(_persistDraftSilently());
    }
    _pageController.dispose();
    for (final c in [
      _fullNameCtrl,
      _arabicNameCtrl,
      _phoneCtrl,
      _homeCityOtherCtrl,
      _emergNameCtrl,
      _emergPhoneCtrl,
      _departureCityOtherCtrl,
      _nationalIdCtrl,
      _residenceIdCtrl,
      _passportNumCtrl,
      _healthCtrl,
      _mahramNameCtrl,
      _mahramRelCtrl,
      _mahramPassCtrl,
      _notesCtrl,
    ]) {
      c.dispose();
    }
    for (final co in _companions) {
      co.dispose();
    }
    super.dispose();
  }

  // ─── Local draft (auto-save) ───────────────────────────────────────────────

  bool _shouldPersistDraft() {
    if (_suppressDraftSave) return false;
    if (_currentStep > 0) return true;
    if (_fullNameCtrl.text.trim().isNotEmpty) return true;
    if (_phoneCtrl.text.trim().length == _kEthiopiaLocalMobileLength)
      return true;
    if (_nationalIdCtrl.text.trim().isNotEmpty) return true;
    if (_passportNumCtrl.text.trim().isNotEmpty) return true;
    if (_passportFile != null ||
        _idFrontFile != null ||
        _idBackFile != null ||
        _photoFile != null)
      return true;
    if (_travelerCount > 1) return true;
    if (_notesCtrl.text.trim().isNotEmpty) return true;
    if (_healthCtrl.text.trim().isNotEmpty) return true;
    if (_emergNameCtrl.text.trim().isNotEmpty ||
        _emergPhoneCtrl.text.trim().isNotEmpty)
      return true;
    if (_arabicNameCtrl.text.trim().isNotEmpty) return true;
    if (_termsAccepted) return true;
    if (_residenceIdCtrl.text.trim().isNotEmpty) return true;
    if (_mahramNameCtrl.text.trim().isNotEmpty ||
        _mahramRelCtrl.text.trim().isNotEmpty ||
        _mahramPassCtrl.text.trim().isNotEmpty) {
      return true;
    }
    for (final c in _companions) {
      if (c.fullNameCtrl.text.trim().isNotEmpty ||
          c.passportCtrl.text.trim().isNotEmpty ||
          c.nationalIdCtrl.text.trim().isNotEmpty) {
        return true;
      }
    }
    return false;
  }

  HajjApplicationDraft _captureDraft() {
    final companions = <HajjCompanionDraft>[];
    for (final c in _companions) {
      companions.add(
        HajjCompanionDraft(
          fullName: c.fullNameCtrl.text,
          arabicName: c.arabicNameCtrl.text,
          gender: c.gender,
          dobMs: c.dob?.millisecondsSinceEpoch,
          passportNumber: c.passportCtrl.text,
          passportExpiryMs: c.passportExpiry?.millisecondsSinceEpoch,
          nationalId: c.nationalIdCtrl.text,
          phoneLocal: c.phoneCtrl.text.trim(),
        ),
      );
    }
    return HajjApplicationDraft(
      savedAtMs: DateTime.now().millisecondsSinceEpoch,
      currentStep: _currentStep,
      termsAccepted: _termsAccepted,
      preselectedPackageId: widget.preselectedPackageId,
      preselectedPackageName: widget.preselectedPackageName,
      preselectedType: widget.preselectedType,
      type: _type,
      fullName: _fullNameCtrl.text,
      arabicName: _arabicNameCtrl.text,
      gender: _gender,
      dobMs: _dob?.millisecondsSinceEpoch,
      phoneLocal: _phoneCtrl.text.trim(),
      homeRegion: _homeRegion,
      homeCity: _homeCity,
      homeCityOther: _homeCityOtherCtrl.text,
      emergName: _emergNameCtrl.text,
      emergPhoneLocal: _emergPhoneCtrl.text.trim(),
      nationalId: _nationalIdCtrl.text,
      residenceId: _residenceIdCtrl.text,
      passportNumber: _passportNumCtrl.text,
      passportExpiryMs: _passportExpiry?.millisecondsSinceEpoch,
      travelType: _travelType,
      departureRegion: _departureRegion,
      departureCity: _departureCity,
      departureCityOther: _departureCityOtherCtrl.text,
      travelMonth: _travelMonth,
      travelerCount: _travelerCount,
      previousHajj: _previousHajj,
      flightIncluded: _flightIncluded,
      roomPreference: _roomPreference,
      makkahMadinah: _makkahMadinah,
      healthIssues: _healthCtrl.text,
      wheelchair: _wheelchair,
      mahramName: _mahramNameCtrl.text,
      mahramRelation: _mahramRelCtrl.text,
      mahramPassport: _mahramPassCtrl.text,
      packageType: _packageType,
      packageId: _packageId,
      notes: _notesCtrl.text,
      companions: companions,
      passportFilePath: _passportFile?.path,
      idFrontFilePath: _idFrontFile?.path,
      idBackFilePath: _idBackFile?.path,
      photoFilePath: _photoFile?.path,
    );
  }

  Future<void> _persistDraftSilently() async {
    try {
      if (!_shouldPersistDraft()) {
        await HajjDraftStorage.clearDraft();
        return;
      }
      await HajjDraftStorage.saveDraft(_captureDraft());
      ref.invalidate(hajjDraftSavedAtProvider);
    } catch (e, st) {
      assert(() {
        debugPrint('[HajjDraft] save failed: $e\n$st');
        return true;
      }());
    }
  }

  Future<void> _restoreDraftFromStorage() async {
    final d = await HajjDraftStorage.loadDraft();
    if (d == null || !mounted) return;
    _applyDraft(d);
  }

  Future<void> _promptResumeDraftIfNeeded() async {
    final has = await HajjDraftStorage.hasDraft();
    if (!has || !mounted) return;
    final d = await HajjDraftStorage.loadDraft();
    if (d == null || !mounted) return;

    final saved = DateFormat(
      'dd MMM yyyy, HH:mm',
    ).format(DateTime.fromMillisecondsSinceEpoch(d.savedAtMs));

    final choice = await showDialog<_DraftDialogChoice>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: const Text('Saved application'),
        content: Text(
          'You have a draft from $saved. Continue where you left off, start fresh, or go back?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, _DraftDialogChoice.goBack),
            child: const Text('Go back'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, _DraftDialogChoice.startFresh),
            child: const Text('Delete draft'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, _DraftDialogChoice.resume),
            child: const Text('Continue'),
          ),
        ],
      ),
    );

    if (!mounted || choice == null) return;

    switch (choice) {
      case _DraftDialogChoice.resume:
        _applyDraft(d);
      case _DraftDialogChoice.startFresh:
        await HajjDraftStorage.clearDraft();
        ref.invalidate(hajjDraftSavedAtProvider);
        _resetFormToDefaults();
        setState(() {});
      case _DraftDialogChoice.goBack:
        context.pop();
    }
  }

  String _sanitizeRegion(String r, EthiopiaLocationCatalog cat) {
    if (cat.regionsOrdered.contains(r)) return r;
    return cat.regionsOrdered.first;
  }

  String _sanitizeCity(
    String region,
    String city,
    EthiopiaLocationCatalog cat,
  ) {
    final cities = cat.citiesForRegion(region);
    if (cities.contains(city)) return city;
    return cat.defaultCityForRegion(region);
  }

  void _applyDraft(HajjApplicationDraft d) {
    final cat = EthiopiaLocationCatalog.instance;

    setState(() {
      _type = d.type;
      _packageId = d.packageId ?? widget.preselectedPackageId;
      _termsAccepted = d.termsAccepted;

      _fullNameCtrl.text = d.fullName;
      _arabicNameCtrl.text = d.arabicName;
      _gender = d.gender;
      _dob = d.dobMs != null
          ? DateTime.fromMillisecondsSinceEpoch(d.dobMs!)
          : null;
      _phoneCtrl.text = d.phoneLocal;

      _homeRegion = _sanitizeRegion(d.homeRegion, cat);
      _homeCity = _sanitizeCity(_homeRegion, d.homeCity, cat);
      if (_homeCity == kEthiopiaOtherCityLabel) {
        _homeCityOtherCtrl.text = d.homeCityOther;
      } else {
        _homeCityOtherCtrl.clear();
      }

      _emergNameCtrl.text = d.emergName;
      _emergPhoneCtrl.text = d.emergPhoneLocal;

      _nationalIdCtrl.text = d.nationalId;
      _residenceIdCtrl.text = d.residenceId;
      _passportNumCtrl.text = d.passportNumber;
      _passportExpiry = d.passportExpiryMs != null
          ? DateTime.fromMillisecondsSinceEpoch(d.passportExpiryMs!)
          : null;

      _travelType = d.travelType;
      _departureRegion = _sanitizeRegion(d.departureRegion, cat);
      _departureCity = _sanitizeCity(_departureRegion, d.departureCity, cat);
      if (_departureCity == kEthiopiaOtherCityLabel) {
        _departureCityOtherCtrl.text = d.departureCityOther;
      } else {
        _departureCityOtherCtrl.clear();
      }

      _travelMonth = _months.contains(d.travelMonth)
          ? d.travelMonth
          : _months.first;
      _travelerCount = d.travelerCount;
      _previousHajj = d.previousHajj;
      _flightIncluded = d.flightIncluded;

      _roomPreference = d.roomPreference;
      _makkahMadinah = d.makkahMadinah;

      _healthCtrl.text = d.healthIssues;
      _wheelchair = d.wheelchair;
      _mahramNameCtrl.text = d.mahramName;
      _mahramRelCtrl.text = d.mahramRelation;
      _mahramPassCtrl.text = d.mahramPassport;

      _packageType = d.packageType;
      _notesCtrl.text = d.notes;

      _currentStep = d.currentStep.clamp(0, _totalSteps - 1);

      for (final c in _companions) {
        c.dispose();
      }
      _companions.clear();
      _syncCompanionsToCount();
      for (var i = 0; i < _companions.length && i < d.companions.length; i++) {
        final t = d.companions[i];
        final c = _companions[i];
        c.fullNameCtrl.text = t.fullName;
        c.arabicNameCtrl.text = t.arabicName;
        c.gender = t.gender;
        c.dob = t.dobMs != null
            ? DateTime.fromMillisecondsSinceEpoch(t.dobMs!)
            : null;
        c.passportCtrl.text = t.passportNumber;
        c.passportExpiry = t.passportExpiryMs != null
            ? DateTime.fromMillisecondsSinceEpoch(t.passportExpiryMs!)
            : null;
        c.nationalIdCtrl.text = t.nationalId;
        c.phoneCtrl.text = t.phoneLocal;
      }

      _passportFile =
          d.passportFilePath != null && File(d.passportFilePath!).existsSync()
          ? File(d.passportFilePath!)
          : null;
      _idFrontFile =
          d.idFrontFilePath != null && File(d.idFrontFilePath!).existsSync()
          ? File(d.idFrontFilePath!)
          : null;
      _idBackFile =
          d.idBackFilePath != null && File(d.idBackFilePath!).existsSync()
          ? File(d.idBackFilePath!)
          : null;
      _photoFile =
          d.photoFilePath != null && File(d.photoFilePath!).existsSync()
          ? File(d.photoFilePath!)
          : null;
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _pageController.jumpToPage(_currentStep);
    });
  }

  void _resetFormToDefaults() {
    for (final c in _companions) {
      c.dispose();
    }
    _companions.clear();

    _type = widget.preselectedType ?? 'Hajj';
    _packageId = widget.preselectedPackageId;
    _travelMonth = _months[DateTime.now().month - 1];
    final cat = EthiopiaLocationCatalog.instance;
    final r0 = cat.regionsOrdered.first;
    _homeRegion = r0;
    _homeCity = cat.defaultCityForRegion(r0);
    _departureRegion = r0;
    _departureCity = cat.defaultCityForRegion(r0);

    _fullNameCtrl.clear();
    _arabicNameCtrl.clear();
    _gender = 'Male';
    _dob = null;
    _phoneCtrl.clear();
    _homeCityOtherCtrl.clear();
    _emergNameCtrl.clear();
    _emergPhoneCtrl.clear();

    _nationalIdCtrl.clear();
    _residenceIdCtrl.clear();
    _passportNumCtrl.clear();
    _passportExpiry = null;

    _travelType = 'Group';
    _departureCityOtherCtrl.clear();
    _travelerCount = 1;
    _previousHajj = false;
    _flightIncluded = false;

    _roomPreference = 'Double';
    _makkahMadinah = false;

    _healthCtrl.clear();
    _wheelchair = false;
    _mahramNameCtrl.clear();
    _mahramRelCtrl.clear();
    _mahramPassCtrl.clear();

    _passportFile = null;
    _idFrontFile = null;
    _idBackFile = null;
    _photoFile = null;

    _packageType = 'Economy';
    _notesCtrl.clear();
    _termsAccepted = false;
    _currentStep = 0;
    _pageController.jumpToPage(0);
  }

  // ─── Navigation ────────────────────────────────────────────────────────────

  String _stepValidationSnackMessage() {
    if (_currentStep == 1) {
      if (_passportNumCtrl.text.trim().isEmpty) {
        return 'Please enter your passport number.';
      }
      if (_passportExpiry == null) {
        return 'Please select your passport expiry date.';
      }
      if (!_passportExpiryMeetsSixMonthRule()) {
        return 'Passport must expire at least 6 months from today '
            '(${DateFormat('dd MMM yyyy').format(_passportMinimumExpiryDate())} or later).';
      }
    }
    if (_currentStep == 2) {
      final msg = _companionValidationMessage();
      if (msg != null) return msg;
    }
    if (_currentStep == 5) {
      if (_passportFile == null) {
        return 'Please upload your passport copy.';
      }
      if (_idFrontFile == null) {
        return 'Please upload the front of your national ID.';
      }
      if (_idBackFile == null) {
        return 'Please upload the back of your national ID.';
      }
      if (_photoFile == null) {
        return 'Please upload your passport photo.';
      }
    }
    return 'Please fill in all required fields before continuing.';
  }

  bool _documentsComplete() =>
      _passportFile != null &&
      _idFrontFile != null &&
      _idBackFile != null &&
      _photoFile != null;

  /// Ensures [_companions].length == [_travelerCount] - 1.
  void _syncCompanionsToCount() {
    while (_companions.length < _travelerCount - 1) {
      _companions.add(_CompanionTravelerFields());
    }
    while (_companions.length > _travelerCount - 1) {
      _companions.removeLast().dispose();
    }
  }

  bool _companionPassportExpiryOk(DateTime? d) {
    if (d == null) return false;
    final exp = DateTime(d.year, d.month, d.day);
    return !exp.isBefore(_passportMinimumExpiryDate());
  }

  /// Returns null if all companion slots are valid, else an error string for Traveller n.
  String? _companionValidationMessage() {
    for (var i = 0; i < _companions.length; i++) {
      final c = _companions[i];
      final n = i + 2;
      if (c.fullNameCtrl.text.trim().isEmpty) {
        return 'Enter full name for Traveller $n.';
      }
      if (c.dob == null) {
        return 'Select date of birth for Traveller $n.';
      }
      if (c.passportCtrl.text.trim().isEmpty) {
        return 'Enter passport number for Traveller $n.';
      }
      if (!_companionPassportExpiryOk(c.passportExpiry)) {
        return 'Traveller $n: passport must expire on or after '
            '${DateFormat('dd MMM yyyy').format(_passportMinimumExpiryDate())}.';
      }
      if (c.nationalIdCtrl.text.trim().isEmpty) {
        return 'Enter national ID for Traveller $n.';
      }
      if (c.phoneCtrl.text.trim().length != _kEthiopiaLocalMobileLength) {
        return 'Enter a valid 9-digit mobile number for Traveller $n.';
      }
    }
    return null;
  }

  bool _companionsValid() => _companionValidationMessage() == null;

  void _nextStep() {
    if (_currentStep < _totalSteps - 1) {
      if (!_validateCurrentStep()) {
        final msg = _stepValidationSnackMessage();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(msg), backgroundColor: Colors.red),
        );
        return;
      }
      _pageController.nextPage(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
      setState(() => _currentStep++);
    } else {
      _submit();
    }
  }

  void _prevStep() {
    if (_currentStep > 0) {
      _pageController.previousPage(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
      setState(() => _currentStep--);
    }
  }

  bool _validateCurrentStep() {
    final formOk = _keys[_currentStep].currentState?.validate() ?? true;
    if (!formOk) return false;

    // Extra checks for date-picker fields that aren't TextFormField
    if (_currentStep == 0) {
      if (_fullNameCtrl.text.trim().isEmpty) return false;
      if (_phoneCtrl.text.trim().length != _kEthiopiaLocalMobileLength)
        return false;
      if (_resolvedHomeCityLine().isEmpty) return false;
    }
    if (_currentStep == 1) {
      if (_passportNumCtrl.text.trim().isEmpty) return false;
      if (_passportExpiry == null) return false;
      if (!_passportExpiryMeetsSixMonthRule()) return false;
    }
    if (_currentStep == 2) {
      _syncCompanionsToCount();
      if (!_companionsValid()) return false;
    }
    if (_currentStep == 5 && !_documentsComplete()) return false;
    return true;
  }

  // Validate every step before final submit
  bool _validateAllSteps() {
    for (int i = 0; i < _keys.length; i++) {
      final state = _keys[i].currentState;
      if (state != null && !state.validate()) return false;
    }
    // Manual checks for required text fields
    if (_fullNameCtrl.text.trim().isEmpty) return false;
    if (_phoneCtrl.text.trim().length != _kEthiopiaLocalMobileLength)
      return false;
    if (_resolvedHomeCityLine().isEmpty) return false;
    if (_resolvedDepartureCityLine().isEmpty) return false;
    if (_passportNumCtrl.text.trim().isEmpty) return false;
    if (_passportExpiry == null || !_passportExpiryMeetsSixMonthRule())
      return false;
    _syncCompanionsToCount();
    if (!_companionsValid()) return false;
    if (!_documentsComplete()) return false;
    return true;
  }

  /// Earliest allowed passport expiry: calendar date at least 6 months from today.
  DateTime _passportMinimumExpiryDate() {
    final n = DateTime.now();
    final today = DateTime(n.year, n.month, n.day);
    return DateTime(today.year, today.month + 6, today.day);
  }

  bool _passportExpiryMeetsSixMonthRule() {
    if (_passportExpiry == null) return false;
    final exp = DateTime(
      _passportExpiry!.year,
      _passportExpiry!.month,
      _passportExpiry!.day,
    );
    return !exp.isBefore(_passportMinimumExpiryDate());
  }

  // ─── Date picker helpers ───────────────────────────────────────────────────

  Future<void> _pickDob() async {
    final date = await showDatePicker(
      context: context,
      initialDate: DateTime(1990),
      firstDate: DateTime(1930),
      lastDate: DateTime.now().subtract(const Duration(days: 365 * 10)),
      helpText: 'Select Date of Birth',
    );
    if (date != null) setState(() => _dob = date);
  }

  Future<void> _pickPassportExpiry() async {
    final min = _passportMinimumExpiryDate();
    final last = DateTime.now().add(const Duration(days: 365 * 15));
    final initial =
        (_passportExpiry != null &&
            !_passportExpiry!.isBefore(min) &&
            !_passportExpiry!.isAfter(last))
        ? _passportExpiry!
        : min;
    final date = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: min,
      lastDate: last,
      helpText: 'Passport expiry (min. 6 months from today)',
    );
    if (date != null) setState(() => _passportExpiry = date);
  }

  Future<void> _pickCompanionDob(int index) async {
    final date = await showDatePicker(
      context: context,
      initialDate: DateTime(2000),
      firstDate: DateTime(1930),
      lastDate: DateTime.now().subtract(const Duration(days: 365 * 3)),
      helpText: 'Traveller ${index + 2} — date of birth',
    );
    if (date != null) setState(() => _companions[index].dob = date);
  }

  Future<void> _pickCompanionPassportExpiry(int index) async {
    final min = _passportMinimumExpiryDate();
    final last = DateTime.now().add(const Duration(days: 365 * 15));
    final c = _companions[index];
    final initial =
        (c.passportExpiry != null &&
            !c.passportExpiry!.isBefore(min) &&
            !c.passportExpiry!.isAfter(last))
        ? c.passportExpiry!
        : min;
    final date = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: min,
      lastDate: last,
      helpText: 'Traveller ${index + 2} — passport expiry',
    );
    if (date != null) setState(() => _companions[index].passportExpiry = date);
  }

  // ─── File picker helpers ───────────────────────────────────────────────────

  Future<void> _pickFile(_FileType type) async {
    final picker = ImagePicker();
    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt_outlined),
              title: const Text('Take Photo'),
              onTap: () => Navigator.pop(ctx, 'camera'),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Choose from Gallery'),
              onTap: () => Navigator.pop(ctx, 'gallery'),
            ),
          ],
        ),
      ),
    );
    if (action == null) return;
    final source = action == 'camera'
        ? ImageSource.camera
        : ImageSource.gallery;
    final picked = await picker.pickImage(source: source, imageQuality: 85);
    if (picked == null) return;
    setState(() {
      final file = File(picked.path);
      switch (type) {
        case _FileType.passport:
          _passportFile = file;
          break;
        case _FileType.idFront:
          _idFrontFile = file;
          break;
        case _FileType.idBack:
          _idBackFile = file;
          break;
        case _FileType.photo:
          _photoFile = file;
          break;
      }
    });
  }

  // ─── Submit ────────────────────────────────────────────────────────────────

  Future<void> _submit() async {
    if (!_termsAccepted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please accept the terms and conditions.'),
          backgroundColor: AppColors.softGold,
        ),
      );
      return;
    }

    // Final validation gate — catches anything missed by per-step checks
    if (!_validateAllSteps()) {
      final passportExpiryBad =
          _passportNumCtrl.text.trim().isNotEmpty &&
          (_passportExpiry == null || !_passportExpiryMeetsSixMonthRule());
      final String msg;
      if (passportExpiryBad) {
        msg =
            'Passport must expire at least 6 months from today '
            '(${DateFormat('dd MMM yyyy').format(_passportMinimumExpiryDate())} or later).';
      } else if (!_documentsComplete()) {
        msg =
            'Please upload your passport copy, national ID (front and back), and passport photo.';
      } else {
        msg =
            'Some required fields are still empty. Please go back and fill them in.';
      }
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(msg), backgroundColor: Colors.red));
      return;
    }

    final notifier = ref.read(submitHajjNotifierProvider.notifier);
    final payload = HajjApplicationPayload(
      type: _type,
      fullName: _fullNameCtrl.text.trim(),
      arabicName: _arabicNameCtrl.text.trim(),
      gender: _gender,
      dob: _dob,
      phone: _fullEthiopiaPhone(_phoneCtrl.text),
      city: formatEthiopiaCityRegion(_homeRegion, _resolvedHomeCityLine()),
      emergencyContactName: _emergNameCtrl.text.trim(),
      emergencyContactPhone: _emergPhoneCtrl.text.trim().isEmpty
          ? ''
          : _fullEthiopiaPhone(_emergPhoneCtrl.text),
      nationalId: _nationalIdCtrl.text.trim(),
      residenceId: _residenceIdCtrl.text.trim(),
      passportNumber: _passportNumCtrl.text.trim(),
      passportExpiry: _passportExpiry,
      travelType: _travelType,
      departureCity: formatEthiopiaCityRegion(
        _departureRegion,
        _resolvedDepartureCityLine(),
      ),
      travelMonth: _travelMonth,
      travelerCount: _travelerCount,
      previousHajj: _previousHajj,
      flightIncluded: _flightIncluded,
      roomPreference: _roomPreference,
      makkahMadinah: _makkahMadinah,
      healthIssues: _healthCtrl.text.trim(),
      wheelchairAssistance: _wheelchair,
      mahramName: _mahramNameCtrl.text.trim(),
      mahramRelation: _mahramRelCtrl.text.trim(),
      mahramPassport: _mahramPassCtrl.text.trim(),
      packageType: _packageType,
      packageId: _packageId,
      notes: _notesCtrl.text.trim(),
      additionalApplicants: _companions
          .map(
            (c) => HajjAdditionalApplicantPayload(
              fullName: c.fullNameCtrl.text.trim(),
              arabicName: c.arabicNameCtrl.text.trim(),
              gender: c.gender,
              dob: c.dob,
              passportNumber: c.passportCtrl.text.trim(),
              passportExpiry: c.passportExpiry,
              nationalId: c.nationalIdCtrl.text.trim(),
              phone: _fullEthiopiaPhone(c.phoneCtrl.text),
            ),
          )
          .toList(),
    );

    final ok = await notifier.submit(
      payload: payload,
      passportFile: _passportFile,
      idFrontFile: _idFrontFile,
      idBackFile: _idBackFile,
      photoFile: _photoFile,
    );

    if (!mounted) return;
    if (ok) {
      _suppressDraftSave = true;
      await HajjDraftStorage.clearDraft();
      if (!mounted) return;
      ref.invalidate(hajjDraftSavedAtProvider);
      ref.invalidate(myHajjApplicationsProvider);
      context.pushReplacement('/hajj/my-applications');
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Application submitted successfully!'),
          backgroundColor: AppColors.goldPrimary,
        ),
      );
    }
  }

  // ─── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final submitState = ref.watch(submitHajjNotifierProvider);
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    ref.listen<AsyncValue<List<Map<String, dynamic>>>>(hajjRoomTypesProvider, (
      previous,
      next,
    ) {
      next.whenData((rooms) {
        final names = rooms
            .map((r) => r['name'] as String?)
            .whereType<String>()
            .where((n) => n.isNotEmpty)
            .toList();
        if (names.isNotEmpty && !names.contains(_roomPreference)) {
          setState(() => _roomPreference = names.first);
        }
      });
    });

    final stepTitles = [
      'Personal Info',
      'Identity & Passport',
      'Travel Preferences',
      'Accommodation',
      'Special Needs',
      'Documents',
      'Package & Review',
    ];

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        await _persistDraftSilently();
        if (!context.mounted) return;
        context.pop();
      },
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: HajjFlowUi.appBar(context, title: '$_type application'),
        body: DecoratedBox(
          decoration: HajjFlowUi.pageBackground(context),
          child: ResponsiveMaxWidth(
            child: Column(
              children: [
              // ── Step Progress Bar ──────────────────────────────────────────────
              _StepProgressBar(
                current: _currentStep,
                total: _totalSteps,
                title: stepTitles[_currentStep],
              ),

              // ── Error banner ──────────────────────────────────────────────────
              if (submitState.error != null)
                Material(
                  color: cs.errorContainer,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                      vertical: AppSpacing.sm,
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.error_outline_rounded,
                          color: cs.error,
                          size: 20,
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Text(
                            submitState.error!,
                            style: TextStyle(
                              color: cs.onErrorContainer,
                              fontSize: 13,
                              height: 1.35,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

              // ── Steps content ──────────────────────────────────────────────────
              Expanded(
                child: PageView(
                  controller: _pageController,
                  physics: const NeverScrollableScrollPhysics(),
                  children: [
                    _buildStep1(theme),
                    _buildStep2(theme),
                    _buildStep3(theme),
                    _buildStep4(theme),
                    _buildStep5(theme),
                    _buildStep6(theme, cs),
                    _buildStep7(theme, cs),
                  ],
                ),
              ),

              // ── Bottom navigation ──────────────────────────────────────────────
              _StepNavBar(
                currentStep: _currentStep,
                totalSteps: _totalSteps,
                isLoading: submitState.isLoading,
                uploadingDocs: submitState.uploadingDocs,
                onBack: _prevStep,
                onNext: _nextStep,
              ),
            ],
            ),
          ),
        ),
      ),
    );
  }

  // ─── STEP 1: Personal Info ─────────────────────────────────────────────────

  Widget _buildStep1(ThemeData theme) {
    return Form(
      key: _keys[0],
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          // Journey type selector at top
          _SectionHeader(title: 'Journey Type'),
          const SizedBox(height: 8),
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'Hajj', label: Text('Hajj')),
              ButtonSegment(value: 'Umrah', label: Text('Umrah')),
            ],
            selected: {_type},
            onSelectionChanged: (v) => setState(() => _type = v.first),
          ),
          const SizedBox(height: 24),

          _SectionHeader(title: 'Personal Information'),
          const SizedBox(height: 12),

          _FormField(
            label: 'Full Name (English) *',
            child: TextFormField(
              controller: _fullNameCtrl,
              decoration: _inputDec('e.g. Ahmed Mohammed Ali'),
              textCapitalization: TextCapitalization.words,
              validator: _required,
            ),
          ),
          _FormField(
            label: 'Full Name (Arabic) — optional',
            child: TextFormField(
              controller: _arabicNameCtrl,
              decoration: _inputDec('أحمد محمد علي'),
              textAlign: TextAlign.right,
            ),
          ),
          _FormField(
            label: 'Gender *',
            child: DropdownButtonFormField<String>(
              value: _gender,
              decoration: _inputDec(''),
              items: [
                'Male',
                'Female',
              ].map((g) => DropdownMenuItem(value: g, child: Text(g))).toList(),
              onChanged: (v) => setState(() => _gender = v!),
            ),
          ),
          _FormField(
            label: 'Date of Birth *',
            child: InkWell(
              onTap: _pickDob,
              child: InputDecorator(
                decoration: _inputDec(''),
                child: Text(
                  _dob != null
                      ? DateFormat('dd MMM yyyy').format(_dob!)
                      : 'Tap to select',
                  style: TextStyle(
                    color: _dob != null
                        ? Theme.of(context).colorScheme.onSurface
                        : Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ),
          ),
          _FormField(
            label: 'Phone Number *',
            child: TextFormField(
              controller: _phoneCtrl,
              decoration: _inputDec('912 345 678').copyWith(
                prefixText: '$_kEthiopiaDialCode ',
                prefixStyle: TextStyle(
                  color: theme.colorScheme.onSurface,
                  fontWeight: FontWeight.w600,
                ),
              ),
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(_kEthiopiaLocalMobileLength),
              ],
              validator: _validatePhoneNineRequired,
            ),
          ),
          ..._buildEthiopiaLocationFields(
            theme: theme,
            regionLabel: 'Region (kilil) *',
            cityLabel: 'City / town *',
            region: _homeRegion,
            city: _homeCity,
            otherCtrl: _homeCityOtherCtrl,
            onRegionChanged: (v) {
              if (v == null) return;
              setState(() {
                _homeRegion = v;
                _homeCity = EthiopiaLocationCatalog.instance
                    .defaultCityForRegion(v);
                _homeCityOtherCtrl.clear();
              });
            },
            onCityChanged: (v) {
              if (v == null) return;
              setState(() {
                _homeCity = v;
                if (v != kEthiopiaOtherCityLabel) _homeCityOtherCtrl.clear();
              });
            },
          ),
          _SectionHeader(title: 'Emergency Contact'),
          const SizedBox(height: 12),
          _FormField(
            label: 'Contact Name',
            child: TextFormField(
              controller: _emergNameCtrl,
              decoration: _inputDec('Full name'),
              textCapitalization: TextCapitalization.words,
            ),
          ),
          _FormField(
            label: 'Contact Phone',
            child: TextFormField(
              controller: _emergPhoneCtrl,
              decoration: _inputDec('912 345 678').copyWith(
                prefixText: '$_kEthiopiaDialCode ',
                prefixStyle: TextStyle(
                  color: theme.colorScheme.onSurface,
                  fontWeight: FontWeight.w600,
                ),
              ),
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(_kEthiopiaLocalMobileLength),
              ],
              validator: _validatePhoneNineOptional,
            ),
          ),
        ],
      ),
    );
  }

  // ─── STEP 2: Identity & Passport ──────────────────────────────────────────

  Widget _buildStep2(ThemeData theme) {
    return Form(
      key: _keys[1],
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          _SectionHeader(title: 'Identity Documents'),
          const SizedBox(height: 12),
          _FormField(
            label: 'National ID Number',
            child: TextFormField(
              controller: _nationalIdCtrl,
              decoration: _inputDec('Your Ethiopian National ID'),
              textCapitalization: TextCapitalization.characters,
            ),
          ),
          _FormField(
            label: 'Residence ID (if applicable)',
            child: TextFormField(
              controller: _residenceIdCtrl,
              decoration: _inputDec('Residence / Kebele ID'),
            ),
          ),
          const SizedBox(height: 8),
          _SectionHeader(title: 'Passport Details'),
          const SizedBox(height: 12),
          _FormField(
            label: 'Passport Number *',
            child: TextFormField(
              controller: _passportNumCtrl,
              decoration: _inputDec('e.g. EP1234567'),
              textCapitalization: TextCapitalization.characters,
              validator: _required,
            ),
          ),
          _FormField(
            label: 'Passport Expiry Date *',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                InkWell(
                  onTap: _pickPassportExpiry,
                  child: InputDecorator(
                    decoration: _inputDec('').copyWith(
                      errorText:
                          _passportExpiry != null &&
                              !_passportExpiryMeetsSixMonthRule()
                          ? 'Expiry must be on or after ${DateFormat('dd MMM yyyy').format(_passportMinimumExpiryDate())}'
                          : null,
                    ),
                    child: Text(
                      _passportExpiry != null
                          ? DateFormat('dd MMM yyyy').format(_passportExpiry!)
                          : 'Tap to select',
                      style: TextStyle(
                        color: _passportExpiry != null
                            ? theme.colorScheme.onSurface
                            : theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.softGold.withOpacity(0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.info_outline,
                  size: 18,
                  color: AppColors.softGold,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Expiry must be at least 6 months from today (${DateFormat('dd MMM yyyy').format(_passportMinimumExpiryDate())} or later). Saudi Arabia and many airlines require this for visa and boarding.',
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ─── STEP 3: Travel Preferences ───────────────────────────────────────────

  Widget _buildStep3(ThemeData theme) {
    return Form(
      key: _keys[2],
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          _SectionHeader(title: 'Travel Preferences'),
          const SizedBox(height: 12),
          _FormField(
            label: 'Travel Type',
            child: DropdownButtonFormField<String>(
              value: _travelType,
              decoration: _inputDec(''),
              items: [
                'Group',
                'Individual',
                'VIP',
              ].map((t) => DropdownMenuItem(value: t, child: Text(t))).toList(),
              onChanged: (v) => setState(() => _travelType = v!),
            ),
          ),
          ..._buildEthiopiaLocationFields(
            theme: theme,
            regionLabel: 'Departure region *',
            cityLabel: 'Departure city / town *',
            region: _departureRegion,
            city: _departureCity,
            otherCtrl: _departureCityOtherCtrl,
            onRegionChanged: (v) {
              if (v == null) return;
              setState(() {
                _departureRegion = v;
                _departureCity = EthiopiaLocationCatalog.instance
                    .defaultCityForRegion(v);
                _departureCityOtherCtrl.clear();
              });
            },
            onCityChanged: (v) {
              if (v == null) return;
              setState(() {
                _departureCity = v;
                if (v != kEthiopiaOtherCityLabel)
                  _departureCityOtherCtrl.clear();
              });
            },
          ),
          _FormField(
            label: 'Preferred Travel Month',
            child: DropdownButtonFormField<String>(
              value: _travelMonth,
              decoration: _inputDec(''),
              items: _months
                  .map((m) => DropdownMenuItem(value: m, child: Text(m)))
                  .toList(),
              onChanged: (v) => setState(() => _travelMonth = v!),
            ),
          ),
          _FormField(
            label: 'Number of Travellers',
            child: Row(
              children: [
                IconButton.outlined(
                  onPressed: () {
                    setState(() {
                      if (_travelerCount > 1) {
                        _travelerCount--;
                        _syncCompanionsToCount();
                      }
                    });
                  },
                  icon: const Icon(Icons.remove),
                ),
                const SizedBox(width: 20),
                Text('$_travelerCount', style: theme.textTheme.headlineSmall),
                const SizedBox(width: 20),
                IconButton.outlined(
                  onPressed: () {
                    setState(() {
                      if (_travelerCount < 20) {
                        _travelerCount++;
                        _syncCompanionsToCount();
                      }
                    });
                  },
                  icon: const Icon(Icons.add),
                ),
              ],
            ),
          ),
          if (_travelerCount > 1) ...[
            const SizedBox(height: 20),
            _SectionHeader(title: 'Co-travellers (required)'),
            const SizedBox(height: 6),
            Text(
              'Traveller 1 is the main applicant (you). Complete every field for Travellers 2–$_travelerCount.',
              style: TextStyle(
                fontSize: 12,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
            ...List.generate(
              _companions.length,
              (i) => _buildCompanionSection(theme, i),
            ),
          ],
          const SizedBox(height: 8),
          _SwitchTile(
            title: 'Previously performed Hajj / Umrah',
            subtitle: 'Indicate if you have done this before',
            value: _previousHajj,
            onChanged: (v) => setState(() => _previousHajj = v),
          ),
          const SizedBox(height: 8),
          _SwitchTile(
            title: 'Include Flight',
            subtitle: 'Round-trip flight from Ethiopia',
            value: _flightIncluded,
            onChanged: (v) => setState(() => _flightIncluded = v),
          ),
        ],
      ),
    );
  }

  Widget _buildCompanionSection(ThemeData theme, int i) {
    final c = _companions[i];
    final n = i + 2;
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: AppColors.goldFaint),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.person_outline_rounded,
                  size: 20,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(width: 8),
                Text(
                  'Traveller $n',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            _FormField(
              label: 'Full name (English) *',
              child: TextFormField(
                controller: c.fullNameCtrl,
                decoration: _inputDec('Full legal name'),
                textCapitalization: TextCapitalization.words,
                validator: _required,
              ),
            ),
            _FormField(
              label: 'Full name (Arabic) — optional',
              child: TextFormField(
                controller: c.arabicNameCtrl,
                decoration: _inputDec('Arabic name'),
                textAlign: TextAlign.right,
              ),
            ),
            _FormField(
              label: 'Gender *',
              child: DropdownButtonFormField<String>(
                value: c.gender,
                decoration: _inputDec(''),
                items: ['Male', 'Female']
                    .map((g) => DropdownMenuItem(value: g, child: Text(g)))
                    .toList(),
                onChanged: (v) => setState(() => c.gender = v!),
              ),
            ),
            _FormField(
              label: 'Date of birth *',
              child: InkWell(
                onTap: () => _pickCompanionDob(i),
                child: InputDecorator(
                  decoration: _inputDec(''),
                  child: Text(
                    c.dob != null
                        ? DateFormat('dd MMM yyyy').format(c.dob!)
                        : 'Tap to select',
                    style: TextStyle(
                      color: c.dob != null
                          ? theme.colorScheme.onSurface
                          : theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
            ),
            _FormField(
              label: 'National ID *',
              child: TextFormField(
                controller: c.nationalIdCtrl,
                decoration: _inputDec('Ethiopian national ID'),
                textCapitalization: TextCapitalization.characters,
                validator: _required,
              ),
            ),
            _FormField(
              label: 'Mobile *',
              child: TextFormField(
                controller: c.phoneCtrl,
                decoration: _inputDec('912 345 678').copyWith(
                  prefixText: '$_kEthiopiaDialCode ',
                  prefixStyle: TextStyle(
                    color: theme.colorScheme.onSurface,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(_kEthiopiaLocalMobileLength),
                ],
                validator: _validatePhoneNineRequired,
              ),
            ),
            _FormField(
              label: 'Passport number *',
              child: TextFormField(
                controller: c.passportCtrl,
                decoration: _inputDec('e.g. EP1234567'),
                textCapitalization: TextCapitalization.characters,
                validator: _required,
              ),
            ),
            _FormField(
              label: 'Passport expiry *',
              child: InkWell(
                onTap: () => _pickCompanionPassportExpiry(i),
                child: InputDecorator(
                  decoration: _inputDec('').copyWith(
                    errorText:
                        c.passportExpiry != null &&
                            !_companionPassportExpiryOk(c.passportExpiry)
                        ? 'On or after ${DateFormat('dd MMM yyyy').format(_passportMinimumExpiryDate())}'
                        : null,
                  ),
                  child: Text(
                    c.passportExpiry != null
                        ? DateFormat('dd MMM yyyy').format(c.passportExpiry!)
                        : 'Tap to select',
                    style: TextStyle(
                      color: c.passportExpiry != null
                          ? theme.colorScheme.onSurface
                          : theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ─── STEP 4: Accommodation ─────────────────────────────────────────────────

  Widget _buildStep4(ThemeData theme) {
    final asyncRooms = ref.watch(hajjRoomTypesProvider);
    final rooms = asyncRooms.asData?.value ?? kDefaultHajjRoomTypes;

    return Form(
      key: _keys[3],
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          _SectionHeader(title: 'Room Preference'),
          const SizedBox(height: 12),
          if (asyncRooms.isLoading)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: LinearProgressIndicator(
                borderRadius: BorderRadius.circular(4),
                minHeight: 3,
              ),
            ),
          ...rooms.map((row) {
            final name = row['name'] as String? ?? '';
            if (name.isEmpty) return const SizedBox.shrink();
            return RadioListTile<String>(
              title: Text(name),
              subtitle: Text(_roomSubtitleFor(row)),
              value: name,
              groupValue: _roomPreference,
              onChanged: (v) => setState(() => _roomPreference = v!),
              contentPadding: EdgeInsets.zero,
            );
          }),
          const Divider(height: 32),
          _SectionHeader(title: 'Destination'),
          const SizedBox(height: 12),
          _SwitchTile(
            title: 'Makkah + Madinah',
            subtitle: _makkahMadinah
                ? 'Both Makkah and Madinah included'
                : 'Makkah only (toggle to add Madinah)',
            value: _makkahMadinah,
            onChanged: (v) => setState(() => _makkahMadinah = v),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.bgSubtle.withValues(alpha: 0.4),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Selected: $_roomPreference — ${_makkahMadinah ? "Makkah + Madinah" : "Makkah Only"}',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 4),
                Text(_destinationNote(), style: const TextStyle(fontSize: 12)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _roomSubtitleFor(Map<String, dynamic> row) {
    final desc = row['description'];
    if (desc is String && desc.trim().isNotEmpty) return desc.trim();
    final name = row['name'] as String? ?? '';
    return _roomSubtitleLegacy(name);
  }

  String _roomSubtitleLegacy(String room) {
    switch (room) {
      case 'Single':
        return 'Private room for 1 person';
      case 'Double':
        return 'Shared room for 2 people';
      case 'Triple':
        return 'Shared room for 3 people';
      case 'Quad':
        return 'Shared room for 4 people';
      default:
        return 'Shared accommodation';
    }
  }

  String _destinationNote() {
    return _makkahMadinah
        ? 'Your package includes visits to both the holy cities of Makkah and Madinah.'
        : 'Your package covers Makkah only. Enable the toggle to add Madinah.';
  }

  // ─── STEP 5: Special Needs ────────────────────────────────────────────────

  Widget _buildStep5(ThemeData theme) {
    final isFemale = _gender == 'Female';
    return Form(
      key: _keys[4],
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          _SectionHeader(title: 'Health & Special Requirements'),
          const SizedBox(height: 12),
          _FormField(
            label: 'Health Issues / Medical Conditions',
            child: TextFormField(
              controller: _healthCtrl,
              decoration: _inputDec(
                'Describe any medical conditions, allergies, or special needs...',
              ),
              maxLines: 3,
            ),
          ),
          _SwitchTile(
            title: 'Wheelchair / Mobility Assistance',
            subtitle: 'Required at airports and holy sites',
            value: _wheelchair,
            onChanged: (v) => setState(() => _wheelchair = v),
          ),
          if (isFemale) ...[
            const Divider(height: 32),
            _SectionHeader(title: 'Mahram Details'),
            const SizedBox(height: 4),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.goldPrimary.withOpacity(0.08),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Text(
                'Female applicants must travel with a Mahram (male guardian). Please provide their details.',
                style: TextStyle(fontSize: 12),
              ),
            ),
            const SizedBox(height: 12),
            _FormField(
              label: 'Mahram Full Name *',
              child: TextFormField(
                controller: _mahramNameCtrl,
                decoration: _inputDec('Full name of your Mahram'),
                textCapitalization: TextCapitalization.words,
                validator: isFemale ? _required : null,
              ),
            ),
            _FormField(
              label: 'Relationship *',
              child: TextFormField(
                controller: _mahramRelCtrl,
                decoration: _inputDec('e.g. Husband, Father, Brother'),
                textCapitalization: TextCapitalization.words,
                validator: isFemale ? _required : null,
              ),
            ),
            _FormField(
              label: "Mahram's Passport Number",
              child: TextFormField(
                controller: _mahramPassCtrl,
                decoration: _inputDec('Passport number'),
                textCapitalization: TextCapitalization.characters,
              ),
            ),
          ],
          if (!isFemale)
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.goldPrimary.withOpacity(0.08),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Row(
                children: [
                  Icon(
                    Icons.check_circle_outline,
                    color: AppColors.goldPrimary,
                    size: 18,
                  ),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Mahram details are only required for female applicants.',
                      style: TextStyle(fontSize: 12),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  // ─── STEP 6: Documents ────────────────────────────────────────────────────

  Widget _buildStep6(ThemeData theme, ColorScheme cs) {
    return Form(
      key: _keys[5],
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          _SectionHeader(title: 'Upload Documents'),
          const SizedBox(height: 4),
          Text(
            'Upload clear photos or scans. Accepted formats: JPG, PNG.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: cs.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 20),
          _UploadTile(
            label: 'Passport Copy *',
            subtitle: 'Full bio-data page',
            icon: Icons.badge_outlined,
            file: _passportFile,
            onTap: () => _pickFile(_FileType.passport),
            onRemove: () => setState(() => _passportFile = null),
          ),
          const SizedBox(height: 12),
          _UploadTile(
            label: 'National ID / Residence ID — Front *',
            subtitle: 'Clear photo of the front side',
            icon: Icons.credit_card_outlined,
            file: _idFrontFile,
            onTap: () => _pickFile(_FileType.idFront),
            onRemove: () => setState(() => _idFrontFile = null),
          ),
          const SizedBox(height: 12),
          _UploadTile(
            label: 'National ID / Residence ID — Back *',
            subtitle: 'Clear photo of the back side',
            icon: Icons.flip_to_back_outlined,
            file: _idBackFile,
            onTap: () => _pickFile(_FileType.idBack),
            onRemove: () => setState(() => _idBackFile = null),
          ),
          const SizedBox(height: 12),
          _UploadTile(
            label: 'Passport Photo *',
            subtitle: 'Recent white-background photo',
            icon: Icons.portrait_outlined,
            file: _photoFile,
            onTap: () => _pickFile(_FileType.photo),
            onRemove: () => setState(() => _photoFile = null),
          ),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.bgSubtle.withOpacity(0.3),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Text(
              'Tip: Make sure all text is clearly visible. Blurry or cropped documents may delay your application.',
              style: TextStyle(fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }

  // ─── STEP 7: Package & Review ─────────────────────────────────────────────

  Widget _buildStep7(ThemeData theme, ColorScheme cs) {
    return Form(
      key: _keys[6],
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          _SectionHeader(title: 'Package Preference'),
          const SizedBox(height: 12),
          ...['Economy', 'Standard', 'Premium', 'VIP'].map((pkg) {
            return RadioListTile<String>(
              title: Text(pkg),
              subtitle: Text(_packageSubtitle(pkg)),
              value: pkg,
              groupValue: _packageType,
              onChanged: (v) => setState(() => _packageType = v!),
              contentPadding: EdgeInsets.zero,
            );
          }),
          const SizedBox(height: 12),
          _FormField(
            label: 'Additional Notes (optional)',
            child: TextFormField(
              controller: _notesCtrl,
              decoration: _inputDec(
                'Any other requests or special instructions...',
              ),
              maxLines: 2,
            ),
          ),

          const Divider(height: 32),
          _SectionHeader(title: 'Application Summary'),
          const SizedBox(height: 12),

          // Summary card
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: cs.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.goldFaint),
            ),
            child: Column(
              children: [
                _SummaryRow('Type', _type),
                _SummaryRow(
                  'Name',
                  _fullNameCtrl.text.isEmpty ? '—' : _fullNameCtrl.text,
                ),
                _SummaryRow('Gender', _gender),
                _SummaryRow(
                  'Phone',
                  _phoneCtrl.text.length == _kEthiopiaLocalMobileLength
                      ? _fullEthiopiaPhone(_phoneCtrl.text)
                      : (_phoneCtrl.text.isEmpty
                            ? '—'
                            : '$_kEthiopiaDialCode${_phoneCtrl.text}'),
                ),
                _SummaryRow(
                  'City / region',
                  formatEthiopiaCityRegion(
                    _homeRegion,
                    _resolvedHomeCityLine(),
                  ),
                ),
                _SummaryRow(
                  'Departure',
                  formatEthiopiaCityRegion(
                    _departureRegion,
                    _resolvedDepartureCityLine(),
                  ),
                ),
                _SummaryRow(
                  'Passport',
                  _passportNumCtrl.text.isEmpty ? '—' : _passportNumCtrl.text,
                ),
                _SummaryRow('Travel', '$_travelType · $_travelMonth'),
                _SummaryRow('Travellers', '$_travelerCount person(s)'),
                if (_companions.isNotEmpty)
                  ..._companions.asMap().entries.map(
                    (e) => _SummaryRow(
                      'Co-traveller ${e.key + 2}',
                      e.value.fullNameCtrl.text.trim().isEmpty
                          ? '—'
                          : '${e.value.fullNameCtrl.text.trim()} · Passport: ${e.value.passportCtrl.text.trim().isEmpty ? '—' : e.value.passportCtrl.text.trim()}',
                    ),
                  ),
                _SummaryRow('Room', _roomPreference),
                _SummaryRow(
                  'Destination',
                  _makkahMadinah ? 'Makkah + Madinah' : 'Makkah Only',
                ),
                _SummaryRow('Package', _packageType),
                _SummaryRow(
                  'Flight',
                  _flightIncluded ? 'Included' : 'Not included',
                ),
                _SummaryRow(
                  'Documents',
                  '${[_passportFile, _idFrontFile, _idBackFile, _photoFile].where((f) => f != null).length}/4 uploaded',
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),

          // Terms checkbox
          InkWell(
            onTap: () => setState(() => _termsAccepted = !_termsAccepted),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Checkbox(
                  value: _termsAccepted,
                  onChanged: (v) => setState(() => _termsAccepted = v!),
                ),
                const SizedBox(width: 4),
                const Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(top: 12),
                    child: Text(
                      'I confirm that all information provided is accurate and complete. I agree to the terms and conditions of the Hajj & Umrah application process.',
                      style: TextStyle(fontSize: 13),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  String _packageSubtitle(String pkg) {
    switch (pkg) {
      case 'Economy':
        return 'Standard accommodation, basic services';
      case 'Standard':
        return 'Comfortable hotel, guided services';
      case 'Premium':
        return '4-star hotel, premium services';
      case 'VIP':
        return '5-star hotel, VIP services & transport';
      default:
        return '';
    }
  }

  // ─── Helpers ───────────────────────────────────────────────────────────────

  InputDecoration _inputDec(String hint) => InputDecoration(
    hintText: hint.isEmpty ? null : hint,
    border: const OutlineInputBorder(),
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
  );

  String? _required(String? v) =>
      (v == null || v.trim().isEmpty) ? 'This field is required' : null;

  String _fullEthiopiaPhone(String localDigits) {
    final d = localDigits.replaceAll(RegExp(r'\D'), '');
    return '$_kEthiopiaDialCode$d';
  }

  String? _validatePhoneNineRequired(String? v) {
    final d = (v ?? '').trim();
    if (d.isEmpty) return 'This field is required';
    if (d.length != _kEthiopiaLocalMobileLength) {
      return 'Enter exactly $_kEthiopiaLocalMobileLength digits after $_kEthiopiaDialCode';
    }
    return null;
  }

  String? _validatePhoneNineOptional(String? v) {
    final d = (v ?? '').trim();
    if (d.isEmpty) return null;
    if (d.length != _kEthiopiaLocalMobileLength) {
      return 'Enter exactly $_kEthiopiaLocalMobileLength digits or leave empty';
    }
    return null;
  }

  String _resolvedHomeCityLine() {
    if (_homeCity == kEthiopiaOtherCityLabel)
      return _homeCityOtherCtrl.text.trim();
    return _homeCity.trim();
  }

  String _resolvedDepartureCityLine() {
    if (_departureCity == kEthiopiaOtherCityLabel) {
      return _departureCityOtherCtrl.text.trim();
    }
    return _departureCity.trim();
  }

  /// Region + city dropdowns and optional "Other" text field for Ethiopia.
  List<Widget> _buildEthiopiaLocationFields({
    required ThemeData theme,
    required String regionLabel,
    required String cityLabel,
    required String region,
    required String city,
    required TextEditingController otherCtrl,
    required ValueChanged<String?> onRegionChanged,
    required ValueChanged<String?> onCityChanged,
  }) {
    final cat = EthiopiaLocationCatalog.instance;
    final cities = cat.citiesForRegion(region);
    var cityValue = city;
    if (!cities.contains(cityValue)) {
      cityValue = cat.defaultCityForRegion(region);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        onCityChanged(cityValue);
      });
    }

    return [
      _FormField(
        label: regionLabel,
        child: DropdownButtonFormField<String>(
          value: region,
          decoration: _inputDec(''),
          items: cat.regionsOrdered
              .map((r) => DropdownMenuItem(value: r, child: Text(r)))
              .toList(),
          onChanged: onRegionChanged,
          validator: (v) =>
              (v == null || v.isEmpty) ? 'Select your region' : null,
        ),
      ),
      _FormField(
        label: cityLabel,
        child: DropdownButtonFormField<String>(
          key: ValueKey<String>('$region-${cities.length}'),
          value: cityValue,
          decoration: _inputDec(''),
          items: cities
              .map(
                (c) => DropdownMenuItem(
                  value: c,
                  child: Text(c, overflow: TextOverflow.ellipsis, maxLines: 2),
                ),
              )
              .toList(),
          onChanged: onCityChanged,
          validator: (v) =>
              (v == null || v.isEmpty) ? 'Select a city or town' : null,
        ),
      ),
      if (cityValue == kEthiopiaOtherCityLabel)
        _FormField(
          label: 'Specify city / town *',
          child: TextFormField(
            controller: otherCtrl,
            decoration: _inputDec('Name as used locally'),
            textCapitalization: TextCapitalization.words,
            validator: _required,
          ),
        ),
    ];
  }
}

// ─── Sub-widgets ──────────────────────────────────────────────────────────────

class _StepProgressBar extends StatelessWidget {
  const _StepProgressBar({
    required this.current,
    required this.total,
    required this.title,
  });
  final int current;
  final int total;
  final String title;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final progress = (current + 1) / total;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screenH,
        AppSpacing.smd,
        AppSpacing.screenH,
        0,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Step ${current + 1} of $total',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: cs.onSurfaceVariant,
                  letterSpacing: 0.2,
                ),
              ),
              Text(
                title,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.2,
                  color: AppColors.goldDark,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.small),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 6,
              backgroundColor: AppColors.bgSubtle,
              valueColor: const AlwaysStoppedAnimation<Color>(
                AppColors.goldPrimary,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.smd),
          // Step dots
          Row(
            children: List.generate(total, (i) {
              final done = i < current;
              final active = i == current;
              return Expanded(
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 2),
                  height: 4,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(2),
                    color: done
                        ? AppColors.goldPrimary
                        : active
                        ? AppColors.goldPrimary.withValues(alpha: 0.55)
                        : AppColors.bgSubtle,
                  ),
                ),
              );
            }),
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
      ),
    );
  }
}

class _StepNavBar extends StatelessWidget {
  const _StepNavBar({
    required this.currentStep,
    required this.totalSteps,
    required this.isLoading,
    required this.uploadingDocs,
    required this.onBack,
    required this.onNext,
  });
  final int currentStep;
  final int totalSteps;
  final bool isLoading;
  final bool uploadingDocs;
  final VoidCallback onBack;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final isLast = currentStep == totalSteps - 1;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final barBg = isDark ? AppColors.surfaceDark : AppColors.white;

    return Material(
      elevation: 0,
      color: barBg,
      shadowColor: AppColors.goldDark.withValues(alpha: 0.12),
      child: Container(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.screenH,
          AppSpacing.smd,
          AppSpacing.screenH,
          AppSpacing.smd + MediaQuery.of(context).padding.bottom,
        ),
        decoration: BoxDecoration(
          color: barBg,
          boxShadow: [
            BoxShadow(
              color: AppColors.goldDark.withValues(alpha: isDark ? 0.35 : 0.08),
              blurRadius: 18,
              offset: const Offset(0, -4),
            ),
          ],
        ),
        child: Row(
          children: [
            if (currentStep > 0)
              OutlinedButton.icon(
                onPressed: isLoading ? null : onBack,
                icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 16),
                label: const Text('Back'),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(100, 48),
                ),
              ),
            const Spacer(),
            FilledButton(
              onPressed: isLoading ? null : onNext,
              style: FilledButton.styleFrom(minimumSize: const Size(140, 48)),
              child: isLoading
                  ? Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(uploadingDocs ? 'Uploading…' : 'Submitting…'),
                      ],
                    )
                  : Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(isLast ? 'Submit' : 'Continue'),
                        const SizedBox(width: 6),
                        Icon(
                          isLast
                              ? Icons.check_rounded
                              : Icons.arrow_forward_rounded,
                          size: 18,
                        ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title});
  final String title;
  @override
  Widget build(BuildContext context) => Text(
    title,
    style: Theme.of(context).textTheme.titleSmall?.copyWith(
      fontWeight: FontWeight.w700,
      letterSpacing: -0.15,
      color: AppColors.goldDark,
    ),
  );
}

class _FormField extends StatelessWidget {
  const _FormField({required this.label, required this.child});
  final String label;
  final Widget child;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
        ),
        const SizedBox(height: 6),
        child,
      ],
    ),
  );
}

class _SwitchTile extends StatelessWidget {
  const _SwitchTile({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;
  @override
  Widget build(BuildContext context) => SwitchListTile(
    title: Text(
      title,
      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
    ),
    subtitle: Text(subtitle, style: const TextStyle(fontSize: 12)),
    value: value,
    onChanged: onChanged,
    contentPadding: EdgeInsets.zero,
  );
}

class _UploadTile extends StatelessWidget {
  const _UploadTile({
    required this.label,
    required this.subtitle,
    required this.icon,
    required this.file,
    required this.onTap,
    required this.onRemove,
  });
  final String label;
  final String subtitle;
  final IconData icon;
  final File? file;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final uploaded = file != null;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: uploaded ? AppColors.bgSubtle.withOpacity(0.3) : cs.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: uploaded ? cs.primary : AppColors.goldFaint,
            width: uploaded ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: uploaded
                    ? cs.primary.withOpacity(0.15)
                    : cs.surfaceVariant,
                borderRadius: BorderRadius.circular(10),
              ),
              child: uploaded
                  ? ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: Image.file(file!, fit: BoxFit.cover),
                    )
                  : Icon(icon, color: cs.onSurfaceVariant),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    uploaded ? 'Uploaded ✓' : subtitle,
                    style: TextStyle(
                      fontSize: 12,
                      color: uploaded ? cs.primary : cs.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            if (uploaded)
              IconButton(
                icon: Icon(Icons.close, color: cs.error, size: 20),
                onPressed: onRemove,
              )
            else
              Icon(Icons.upload_outlined, color: cs.onSurfaceVariant),
          ],
        ),
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow(this.label, this.value);
  final String label;
  final String value;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 110,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    ),
  );
}

/// Holds controllers and dates for each co-traveller (Traveller 2, 3, …).
class _CompanionTravelerFields {
  _CompanionTravelerFields()
    : fullNameCtrl = TextEditingController(),
      arabicNameCtrl = TextEditingController(),
      nationalIdCtrl = TextEditingController(),
      phoneCtrl = TextEditingController(),
      passportCtrl = TextEditingController();

  final TextEditingController fullNameCtrl;
  final TextEditingController arabicNameCtrl;
  final TextEditingController nationalIdCtrl;
  final TextEditingController phoneCtrl;
  final TextEditingController passportCtrl;
  String gender = 'Male';
  DateTime? dob;
  DateTime? passportExpiry;

  void dispose() {
    fullNameCtrl.dispose();
    arabicNameCtrl.dispose();
    nationalIdCtrl.dispose();
    phoneCtrl.dispose();
    passportCtrl.dispose();
  }
}

enum _FileType { passport, idFront, idBack, photo }
