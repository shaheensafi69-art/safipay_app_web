// ==============================================================================
// SCREEN 06: CLAYMORPHIC 5-STEP REGISTRATION (UNIQUE NAME-BASED @SAFI_TAG)
// File: lib/features/authentication/presentation/register_screen.dart
// ==============================================================================

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/api/supabase_service.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/validators/app_validators.dart';
import '../../../shared/models/country_data.dart';
import '../../../shared/services/app_providers.dart';
import '../../../shared/widgets/country_picker.dart';
import '../../../shared/widgets/desktop_auth_shell.dart';
import '../../../shared/widgets/safipay_components.dart';
import '../../../shared/widgets/safipay_illustrations.dart';

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  int _step = 0; // 5 steps: 0..4
  final _stepFormKeys = List.generate(5, (_) => GlobalKey<FormState>());

  // Step 1: Identity Basics & Unique Name-Based `@safi_tag`
  final _firstNameCtrl = TextEditingController();
  final _lastNameCtrl = TextEditingController();
  final _dobCtrl = TextEditingController();
  final _safiTagCtrl = TextEditingController();
  bool _manualTagEdited = false;
  bool? _tagAvailable;
  bool _checkingTag = false;
  Timer? _tagDebounce;

  // Step 2: Nationality, Residence & Contact (Circular Official SVG Flags)
  String _nationalityIso2 = 'AF';
  String _residenceIso2 = 'AF';
  String _phoneCountryIso2 = 'AF';
  bool _userChangedResidence = false;
  bool _userChangedPhoneCountry = false;
  String? _detectedLocationBadge;
  final _emailCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _detectInitialCountryFromIp();
  }

  Future<void> _detectInitialCountryFromIp() async {
    try {
      final info = await ref.read(deviceNetworkInfoProvider.future);
      if (!mounted) return;
      if (!info.isDetectedFromNetwork) return;

      final matched = WorldCountries.byIso2(info.countryCode);
      setState(() {
        _detectedLocationBadge = info.locationSummary;
        if (!_userChangedResidence) {
          _residenceIso2 = matched.iso2;
        }
        if (!_userChangedPhoneCountry) {
          _phoneCountryIso2 = matched.iso2;
        }
      });
    } catch (_) {}
  }

  // Step 3: Residential & Billing Addresses (JSONB)
  final _resStreetCtrl = TextEditingController();
  final _resCityCtrl = TextEditingController();
  final _resStateCtrl = TextEditingController();
  final _resPostalCtrl = TextEditingController();
  bool _billingSameAsResidential = true;
  final _billStreetCtrl = TextEditingController();
  final _billCityCtrl = TextEditingController();
  final _billStateCtrl = TextEditingController();
  final _billPostalCtrl = TextEditingController();

  // Step 4: Occupation, Income & Identity Document Metadata
  final _occupationCtrl = TextEditingController();
  String _incomeRange = '\$10,000 - \$25,000';
  String _idType = 'PASSPORT';
  final _docNumberCtrl = TextEditingController();
  final _personalNumberCtrl = TextEditingController();
  final _issueDateCtrl = TextEditingController();
  final _expiryDateCtrl = TextEditingController();
  final _referralCtrl = TextEditingController();

  // Step 5: Password & Terms
  final _passwordCtrl = TextEditingController();
  final _confirmPasswordCtrl = TextEditingController();
  bool _obscurePass = true;
  bool _obscureConfirm = true;
  bool _acceptedTerms = false;

  bool _isLoading = false;
  String? _error;

  static const _stepTitles = [
    'Identity Basics',
    'Country & Contact',
    'Addresses',
    'Financial & ID Profile',
    'Account Security',
  ];

  void _onNameChanged() {
    if (_manualTagEdited) return;
    final first = _firstNameCtrl.text.trim();
    final last = _lastNameCtrl.text.trim();
    if (first.isEmpty && last.isEmpty) {
      _safiTagCtrl.clear();
      setState(() => _tagAvailable = null);
      return;
    }

    _tagDebounce?.cancel();
    _tagDebounce = Timer(const Duration(milliseconds: 350), () async {
      if (!mounted) return;
      setState(() => _checkingTag = true);
      final uniqueTag = await SupabaseService().generateUniqueSafiTag(first, last);
      if (!mounted || _manualTagEdited) return;
      _safiTagCtrl.text = uniqueTag;
      setState(() {
        _checkingTag = false;
        _tagAvailable = true;
      });
    });
  }

  void _onTagChanged(String val) {
    _manualTagEdited = true;
    final clean = val.trim().toLowerCase().replaceFirst('@', '');
    if (clean.length < 3) {
      setState(() {
        _tagAvailable = null;
        _checkingTag = false;
      });
      return;
    }
    _tagDebounce?.cancel();
    _tagDebounce = Timer(const Duration(milliseconds: 350), () async {
      if (!mounted) return;
      setState(() => _checkingTag = true);
      final available = await SupabaseService().isSafiTagAvailable(clean);
      if (!mounted) return;
      setState(() {
        _checkingTag = false;
        _tagAvailable = available;
      });
    });
  }

  Future<void> _pickDate(
    TextEditingController ctrl, {
    required DateTime initial,
    required DateTime first,
    required DateTime last,
  }) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: first,
      lastDate: last,
      builder: (ctx, child) {
        return Theme(
          data: Theme.of(ctx).copyWith(
            colorScheme: const ColorScheme.light(
              primary: AppColors.primary,
              onPrimary: Colors.white,
              surface: AppColors.surface,
              onSurface: AppColors.textPrimary,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      final mm = picked.month.toString().padLeft(2, '0');
      final dd = picked.day.toString().padLeft(2, '0');
      ctrl.text = '${picked.year}-$mm-$dd';
    }
  }

  Future<void> _nextStep() async {
    setState(() => _error = null);
    final valid = _stepFormKeys[_step].currentState?.validate() ?? true;
    if (!valid) return;

    if (_step == 0) {
      final cleanTag = _safiTagCtrl.text.trim().toLowerCase().replaceFirst('@', '');
      setState(() => _checkingTag = true);
      final available = await SupabaseService().isSafiTagAvailable(cleanTag);
      if (!mounted) return;
      setState(() {
        _checkingTag = false;
        _tagAvailable = available;
      });
      if (!available) {
        setState(() => _error = 'This @SafiTag is already taken. Every user must have a unique tag.');
        return;
      }
    }

    if (_step < 4) {
      setState(() => _step++);
    } else {
      await _submitRegistration();
    }
  }

  void _prevStep() {
    setState(() => _error = null);
    if (_step > 0) {
      setState(() => _step--);
    } else {
      context.go('/welcome');
    }
  }

  Future<void> _submitRegistration() async {
    if (!_acceptedTerms) {
      setState(() => _error = 'Please accept the Terms & Conditions and Privacy Policy.');
      return;
    }

    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final firstName = _firstNameCtrl.text.trim();
      final lastName = _lastNameCtrl.text.trim();
      final email = _emailCtrl.text.trim();
      final dialCode = WorldCountries.byIso2(_phoneCountryIso2).dialCode;
      final fullPhone = '$dialCode${_phoneCtrl.text.trim()}';
      var cleanTag = _safiTagCtrl.text.trim().toLowerCase().replaceFirst('@', '');

      // Final uniqueness guarantee before signUp
      final stillFree = await SupabaseService().isSafiTagAvailable(cleanTag);
      if (!stillFree) {
        cleanTag = await SupabaseService().generateUniqueSafiTag(firstName, lastName);
      }

      final residentialJson = {
        'street': _resStreetCtrl.text.trim(),
        'city': _resCityCtrl.text.trim(),
        'state': _resStateCtrl.text.trim(),
        'postal_code': _resPostalCtrl.text.trim(),
        'country': _residenceIso2,
      };

      final billingJson = _billingSameAsResidential
          ? residentialJson
          : {
              'street': _billStreetCtrl.text.trim(),
              'city': _billCityCtrl.text.trim(),
              'state': _billStateCtrl.text.trim(),
              'postal_code': _billPostalCtrl.text.trim(),
              'country': _residenceIso2,
            };

      final profilePayload = <String, dynamic>{
        'first_name': firstName,
        'last_name': lastName,
        'date_of_birth': _dobCtrl.text.trim().isNotEmpty ? _dobCtrl.text.trim() : null,
        'safi_tag': cleanTag,
        'email': email,
        'phone_number': fullPhone,
        'nationality': _nationalityIso2,
        'country_residence': _residenceIso2,
        'residential_address': residentialJson,
        'billing_address': billingJson,
        'occupation': _occupationCtrl.text.trim(),
        'income_range': _incomeRange,
        'id_type': _idType,
        'passport_or_id_number': _docNumberCtrl.text.trim(),
        'personal_number': _personalNumberCtrl.text.trim(),
        'id_issue_date': _issueDateCtrl.text.trim().isNotEmpty ? _issueDateCtrl.text.trim() : null,
        'id_expiry_date': _expiryDateCtrl.text.trim().isNotEmpty ? _expiryDateCtrl.text.trim() : null,
        'referral_code': _referralCtrl.text.trim().isNotEmpty ? _referralCtrl.text.trim() : null,
        'preferred_language': 'en',
        'kyc_status': 'NOT_SUBMITTED',
      };

      final client = SupabaseService().client;
      final res = await client.auth.signUp(
        email: email,
        password: _passwordCtrl.text,
        emailRedirectTo: 'safipay://login-callback',
        data: {
          ...profilePayload,
          'full_name': '$firstName $lastName'.trim(),
        },
      );

      if (res.session != null) {
        await SupabaseService().upsertFullProfile(profilePayload);
      }

      if (!mounted) return;
      context.go('/auth/verify-email?email=${Uri.encodeComponent(email)}');
    } catch (e) {
      setState(() => _error = AppException.readable(e));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  double _passwordStrength(String pass) {
    if (pass.isEmpty) return 0;
    var score = 0.0;
    if (pass.length >= 8) score += 0.30;
    if (RegExp(r'[A-Z]').hasMatch(pass)) score += 0.25;
    if (RegExp(r'[0-9]').hasMatch(pass)) score += 0.25;
    if (RegExp(r'[^A-Za-z0-9]').hasMatch(pass)) score += 0.20;
    return score.clamp(0.0, 1.0);
  }

  @override
  void dispose() {
    _tagDebounce?.cancel();
    _firstNameCtrl.dispose();
    _lastNameCtrl.dispose();
    _dobCtrl.dispose();
    _safiTagCtrl.dispose();
    _emailCtrl.dispose();
    _phoneCtrl.dispose();
    _resStreetCtrl.dispose();
    _resCityCtrl.dispose();
    _resStateCtrl.dispose();
    _resPostalCtrl.dispose();
    _billStreetCtrl.dispose();
    _billCityCtrl.dispose();
    _billStateCtrl.dispose();
    _billPostalCtrl.dispose();
    _occupationCtrl.dispose();
    _docNumberCtrl.dispose();
    _personalNumberCtrl.dispose();
    _issueDateCtrl.dispose();
    _expiryDateCtrl.dispose();
    _referralCtrl.dispose();
    _passwordCtrl.dispose();
    _confirmPasswordCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final progress = (_step + 1) / 5;
    final phoneCountry = WorldCountries.byIso2(_phoneCountryIso2);
    final isDesktop = isDesktopViewport(context);

    final wizardContent = Column(
      children: [
        // Animated Claymorphic Step Progress Header
        Padding(
          padding: EdgeInsets.fromLTRB(isDesktop ? 8 : 22, 6, isDesktop ? 8 : 22, 12),
          child: SafiClayContainer(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            radius: 18,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Step ${_step + 1} of 5 • ${_stepTitles[_step]}',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: AppColors.primary,
                      ),
                    ),
                    Text(
                      '${(progress * 100).toInt()}%',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 7,
                    backgroundColor: AppColors.border,
                    color: AppColors.primary,
                  ),
                ),
              ],
            ),
          ),
        ),

        Expanded(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(isDesktop ? 8 : 22, 4, isDesktop ? 8 : 22, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_error != null) ...[
                  SafiErrorBanner(message: _error!),
                  const SizedBox(height: 14),
                ],

                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 280),
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeIn,
                  child: KeyedSubtree(
                    key: ValueKey(_step),
                    child: _buildCurrentStepCard(phoneCountry),
                  ),
                ),

                const SizedBox(height: 22),

                Row(
                  children: [
                    if (isDesktop && _step > 0) ...[
                      Expanded(
                        flex: 4,
                        child: SafiClayButton(
                          label: 'Back',
                          icon: Icons.arrow_back_rounded,
                          isSecondary: true,
                          onPressed: _prevStep,
                        ),
                      ),
                      const SizedBox(width: 12),
                    ],
                    Expanded(
                      flex: 7,
                      child: SafiClayButton(
                        label: _step < 4 ? 'Continue' : 'Create SafiPay Account',
                        icon: _step < 4
                            ? Icons.arrow_forward_rounded
                            : Icons.verified_user_outlined,
                        isLoading: _isLoading,
                        onPressed: _nextStep,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                TextButton(
                  onPressed: () => context.go('/auth/login'),
                  child: const Text(
                    'Already have an account? Log In',
                    style: TextStyle(
                      color: AppColors.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );

    if (isDesktop) {
      return DesktopAuthSplitShell(
        badge: '5-STEP ONBOARDING WIZARD',
        headline: 'Create Your Global\nSafiPay Account.',
        subtitle:
            'Complete your legal profile once to reserve your unique @SafiTag, unlock your TRON & Polygon vaults, and prepare KYC verification.',
        leftShowcase: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: List.generate(_stepTitles.length, (idx) {
              final done = idx < _step;
              final active = idx == _step;
              return Padding(
                padding: EdgeInsets.only(bottom: idx == _stepTitles.length - 1 ? 0 : 12),
                child: Row(
                  children: [
                    Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: done
                            ? const Color(0xFF249B69)
                            : (active
                                ? const Color(0xFF7BE3CA)
                                : Colors.white.withValues(alpha: 0.12)),
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: Center(
                        child: done
                            ? const Icon(Icons.check_rounded, size: 16, color: Colors.white)
                            : Text(
                                '${idx + 1}',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w900,
                                  color: active
                                      ? AppColors.primaryDark
                                      : Colors.white.withValues(alpha: 0.8),
                                ),
                              ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        _stepTitles[idx],
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: active ? FontWeight.w800 : FontWeight.w600,
                          color: active || done
                              ? Colors.white
                              : Colors.white.withValues(alpha: 0.65),
                        ),
                      ),
                    ),
                    if (active)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: const Color(0xFF7BE3CA).withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Text(
                          'Active',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF7BE3CA),
                          ),
                        ),
                      ),
                  ],
                ),
              );
            }),
          ),
        ),
        highlights: const [
          DesktopTrustItem(
            icon: Icons.alternate_email_rounded,
            title: 'Automatic Unique @SafiTag',
            subtitle: 'Live availability verification with zero duplicate tags.',
          ),
          DesktopTrustItem(
            icon: Icons.public_rounded,
            title: 'Auto-Detected Country & Official SVG Flags',
            subtitle: 'Pre-filled from network geolocation and editable at any time.',
          ),
        ],
        maxFormWidth: 580,
        onBack: _prevStep,
        backLabel: _step == 0 ? 'Back to Welcome' : 'Previous Step',
        topRightAction: TextButton(
          onPressed: () => context.go('/auth/login'),
          child: const Text(
            'Already registered? Log In',
            style: TextStyle(
              color: AppColors.primary,
              fontWeight: FontWeight.w800,
              fontSize: 13,
            ),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: wizardContent,
        ),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: _prevStep,
        ),
        title: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SafiPayBrandMark(size: 24, showContainer: false),
            SizedBox(width: 8),
            Text('Create Account'),
          ],
        ),
      ),
      body: DedicatedLightSceneBackground(
        tintColor: AppColors.secondarySurface,
        child: SafeArea(child: wizardContent),
      ),
    );
  }

  Widget _buildCurrentStepCard(CountryInfo phoneCountry) {
    switch (_step) {
      case 0:
        return Form(
          key: _stepFormKeys[0],
          child: SafiClayContainer(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Legal Identity Details',
                  style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Your unique @SafiTag is generated automatically from your legal name.',
                  style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                ),
                const SizedBox(height: 18),
                TextFormField(
                  controller: _firstNameCtrl,
                  textCapitalization: TextCapitalization.words,
                  onChanged: (_) => _onNameChanged(),
                  validator: (v) => AppValidators.requiredField(v, label: 'First name'),
                  decoration: const InputDecoration(
                    labelText: 'First Name *',
                    prefixIcon: Icon(Icons.person_outline_rounded, size: 20),
                  ),
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _lastNameCtrl,
                  textCapitalization: TextCapitalization.words,
                  onChanged: (_) => _onNameChanged(),
                  validator: (v) => AppValidators.requiredField(v, label: 'Last name'),
                  decoration: const InputDecoration(
                    labelText: 'Last Name *',
                    prefixIcon: Icon(Icons.person_outline_rounded, size: 20),
                  ),
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _dobCtrl,
                  readOnly: true,
                  validator: (v) => AppValidators.requiredField(v, label: 'Date of birth'),
                  onTap: () => _pickDate(
                    _dobCtrl,
                    initial: DateTime(1996, 1, 1),
                    first: DateTime(1930, 1, 1),
                    last: DateTime.now().subtract(const Duration(days: 365 * 18)),
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Date of Birth *',
                    hintText: 'YYYY-MM-DD',
                    prefixIcon: Icon(Icons.cake_outlined, size: 20),
                    suffixIcon: Icon(Icons.calendar_today_outlined, size: 18),
                  ),
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _safiTagCtrl,
                  onChanged: _onTagChanged,
                  validator: (v) {
                    final clean = (v ?? '').trim().replaceFirst('@', '');
                    if (clean.length < 3) {
                      return 'SafiTag must be at least 3 characters';
                    }
                    if (!RegExp(r'^[a-zA-Z0-9._]+$').hasMatch(clean)) {
                      return 'Use letters, numbers, dots, or underscores only';
                    }
                    return null;
                  },
                  decoration: InputDecoration(
                    labelText: 'Unique @SafiTag *',
                    hintText: 'ahmad.safi',
                    prefixText: '@',
                    helperText: _tagAvailable == true
                        ? 'Available — exclusively yours'
                        : (_tagAvailable == false
                            ? 'Already taken — choose another'
                            : 'Auto-generated from your name'),
                    helperStyle: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: _tagAvailable == true
                          ? AppColors.success
                          : (_tagAvailable == false ? AppColors.error : AppColors.textMuted),
                    ),
                    prefixIcon: const Icon(Icons.alternate_email_rounded, size: 20),
                    suffixIcon: _checkingTag
                        ? const Padding(
                            padding: EdgeInsets.all(14),
                            child: SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                          )
                        : (_tagAvailable == null
                            ? null
                            : Icon(
                                _tagAvailable! ? Icons.check_circle_rounded : Icons.cancel_rounded,
                                color: _tagAvailable! ? AppColors.success : AppColors.error,
                              )),
                  ),
                ),
              ],
            ),
          ),
        );

      case 1:
        return Form(
          key: _stepFormKeys[1],
          child: SafiClayContainer(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Country & Contact Details',
                  style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Select your nationality, country of residence, email, and phone number.',
                  style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                ),
                const SizedBox(height: 18),
                CountrySelectorField(
                  label: 'Nationality *',
                  selectedIso2: _nationalityIso2,
                  onSelected: (c) => setState(() => _nationalityIso2 = c.iso2),
                ),
                const SizedBox(height: 14),
                CountrySelectorField(
                  label: 'Country of Residence *',
                  selectedIso2: _residenceIso2,
                  onSelected: (c) => setState(() {
                    _userChangedResidence = true;
                    _residenceIso2 = c.iso2;
                    if (!_userChangedPhoneCountry) {
                      _phoneCountryIso2 = c.iso2;
                    }
                  }),
                ),
                if (_detectedLocationBadge != null) ...[
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Icon(
                        Icons.public_rounded,
                        size: 14,
                        color: AppColors.primary,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Auto-selected from your IP location ($_detectedLocationBadge) — tap above to change.',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 14),
                TextFormField(
                  controller: _emailCtrl,
                  keyboardType: TextInputType.emailAddress,
                  validator: AppValidators.email,
                  decoration: const InputDecoration(
                    labelText: 'Email Address *',
                    prefixIcon: Icon(Icons.mail_outline_rounded, size: 20),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    InkWell(
                      onTap: () async {
                        final picked = await showCountryPickerSheet(
                          context: context,
                          title: 'Select Phone Dial Code',
                          selectedIso2: _phoneCountryIso2,
                          showDialCode: true,
                        );
                        if (picked != null) {
                          setState(() {
                            _userChangedPhoneCountry = true;
                            _phoneCountryIso2 = picked.iso2;
                          });
                        }
                      },
                      borderRadius: BorderRadius.circular(AppSpacing.radiusInput),
                      child: Container(
                        height: 54,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(AppSpacing.radiusInput),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Row(
                          children: [
                            CircularCountryFlag(isoCode: phoneCountry.iso2, size: 24),
                            const SizedBox(width: 8),
                            Text(
                              phoneCountry.dialCode,
                              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                            ),
                            const Icon(Icons.keyboard_arrow_down_rounded, size: 18),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextFormField(
                        controller: _phoneCtrl,
                        keyboardType: TextInputType.phone,
                        validator: AppValidators.phone,
                        decoration: const InputDecoration(
                          labelText: 'Phone Number *',
                          hintText: '700 123 456',
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );

      case 2:
        return Form(
          key: _stepFormKeys[2],
          child: SafiClayContainer(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Residential Address',
                      style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
                    ),
                    Row(
                      children: [
                        CircularCountryFlag(isoCode: _residenceIso2, size: 22),
                        const SizedBox(width: 6),
                        Text(
                          _residenceIso2,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _resStreetCtrl,
                  validator: (v) => AppValidators.requiredField(v, label: 'Street address'),
                  decoration: const InputDecoration(
                    labelText: 'Street Address *',
                    prefixIcon: Icon(Icons.home_outlined, size: 20),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _resCityCtrl,
                        validator: (v) => AppValidators.requiredField(v, label: 'City'),
                        decoration: const InputDecoration(labelText: 'City *'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                        controller: _resStateCtrl,
                        decoration: const InputDecoration(labelText: 'State / Province'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _resPostalCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Postal / ZIP Code',
                    prefixIcon: Icon(Icons.markunread_mailbox_outlined, size: 20),
                  ),
                ),
                const Divider(height: 28),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  activeThumbColor: AppColors.primary,
                  title: const Text(
                    'Billing address same as residential',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                  ),
                  value: _billingSameAsResidential,
                  onChanged: (v) => setState(() => _billingSameAsResidential = v),
                ),
                if (!_billingSameAsResidential) ...[
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _billStreetCtrl,
                    validator: (v) => _billingSameAsResidential
                        ? null
                        : AppValidators.requiredField(v, label: 'Billing street'),
                    decoration: const InputDecoration(labelText: 'Billing Street Address *'),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _billCityCtrl,
                          validator: (v) => _billingSameAsResidential
                              ? null
                              : AppValidators.requiredField(v, label: 'Billing city'),
                          decoration: const InputDecoration(labelText: 'Billing City *'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextFormField(
                          controller: _billPostalCtrl,
                          decoration: const InputDecoration(labelText: 'Billing Postal'),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        );

      case 3:
        return Form(
          key: _stepFormKeys[3],
          child: SafiClayContainer(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Financial & Document Profile',
                  style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Required for international card compliance & account profiling.',
                  style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                ),
                const SizedBox(height: 18),
                TextFormField(
                  controller: _occupationCtrl,
                  validator: (v) => AppValidators.requiredField(v, label: 'Occupation'),
                  decoration: const InputDecoration(
                    labelText: 'Occupation / Profession *',
                    hintText: 'e.g. Software Engineer, Business Owner',
                    prefixIcon: Icon(Icons.work_outline_rounded, size: 20),
                  ),
                ),
                const SizedBox(height: 14),
                DropdownButtonFormField<String>(
                  initialValue: _incomeRange,
                  decoration: const InputDecoration(
                    labelText: 'Estimated Annual Income Range *',
                    prefixIcon: Icon(Icons.payments_outlined, size: 20),
                  ),
                  items: const [
                    DropdownMenuItem(value: 'Under \$10,000', child: Text('Under \$10,000')),
                    DropdownMenuItem(value: '\$10,000 - \$25,000', child: Text('\$10,000 – \$25,000')),
                    DropdownMenuItem(value: '\$25,000 - \$50,000', child: Text('\$25,000 – \$50,000')),
                    DropdownMenuItem(value: '\$50,000 - \$100,000', child: Text('\$50,000 – \$100,000')),
                    DropdownMenuItem(value: '\$100,000+', child: Text('\$100,000+')),
                  ],
                  onChanged: (v) => setState(() => _incomeRange = v ?? _incomeRange),
                ),
                const SizedBox(height: 14),
                DropdownButtonFormField<String>(
                  initialValue: _idType,
                  decoration: const InputDecoration(
                    labelText: 'Primary Identity Document Type *',
                    prefixIcon: Icon(Icons.badge_outlined, size: 20),
                  ),
                  items: const [
                    DropdownMenuItem(value: 'PASSPORT', child: Text('International Passport')),
                    DropdownMenuItem(value: 'RESIDENCE_PERMIT', child: Text('Residence Permit')),
                    DropdownMenuItem(value: 'NATIONAL_ID', child: Text('National ID / Tazkira')),
                  ],
                  onChanged: (v) => setState(() => _idType = v ?? 'PASSPORT'),
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _docNumberCtrl,
                  validator: (v) => AppValidators.requiredField(v, label: 'Document number'),
                  decoration: const InputDecoration(
                    labelText: 'Passport / ID Number *',
                    prefixIcon: Icon(Icons.numbers_rounded, size: 20),
                  ),
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _personalNumberCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Personal / Tazkira Number (Optional)',
                    prefixIcon: Icon(Icons.fingerprint_rounded, size: 20),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _issueDateCtrl,
                        readOnly: true,
                        onTap: () => _pickDate(
                          _issueDateCtrl,
                          initial: DateTime(2022, 1, 1),
                          first: DateTime(1990, 1, 1),
                          last: DateTime.now(),
                        ),
                        decoration: const InputDecoration(labelText: 'Issue Date'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                        controller: _expiryDateCtrl,
                        readOnly: true,
                        onTap: () => _pickDate(
                          _expiryDateCtrl,
                          initial: DateTime(2030, 1, 1),
                          first: DateTime.now(),
                          last: DateTime(2050, 1, 1),
                        ),
                        decoration: const InputDecoration(labelText: 'Expiry Date'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _referralCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Referral Code (Optional)',
                    prefixIcon: Icon(Icons.card_giftcard_rounded, size: 20),
                  ),
                ),
              ],
            ),
          ),
        );

      default:
        return Form(
          key: _stepFormKeys[4],
          child: SafiClayContainer(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Secure Your Account',
                  style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Create a strong password with at least 8 characters, uppercase, numbers, and symbols.',
                  style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                ),
                const SizedBox(height: 18),
                TextFormField(
                  controller: _passwordCtrl,
                  obscureText: _obscurePass,
                  onChanged: (_) => setState(() {}),
                  validator: AppValidators.password,
                  decoration: InputDecoration(
                    labelText: 'Password *',
                    prefixIcon: const Icon(Icons.lock_outline_rounded, size: 20),
                    suffixIcon: IconButton(
                      icon: Icon(
                        _obscurePass ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                        size: 20,
                      ),
                      onPressed: () => setState(() => _obscurePass = !_obscurePass),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Builder(
                  builder: (context) {
                    final strength = _passwordStrength(_passwordCtrl.text);
                    final color = strength < 0.45
                        ? AppColors.error
                        : (strength < 0.8 ? AppColors.warning : AppColors.success);
                    final label = strength < 0.45
                        ? 'Weak'
                        : (strength < 0.8 ? 'Good' : 'Strong');
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: strength,
                            minHeight: 5,
                            backgroundColor: AppColors.border,
                            color: color,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Password strength: $label',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: color,
                          ),
                        ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _confirmPasswordCtrl,
                  obscureText: _obscureConfirm,
                  validator: (v) {
                    if (v != _passwordCtrl.text) {
                      return 'Passwords do not match';
                    }
                    return null;
                  },
                  decoration: InputDecoration(
                    labelText: 'Confirm Password *',
                    prefixIcon: const Icon(Icons.lock_outline_rounded, size: 20),
                    suffixIcon: IconButton(
                      icon: Icon(
                        _obscureConfirm ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                        size: 20,
                      ),
                      onPressed: () => setState(() => _obscureConfirm = !_obscureConfirm),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: AppColors.background,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: CheckboxListTile(
                    value: _acceptedTerms,
                    activeColor: AppColors.primary,
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    onChanged: (v) => setState(() => _acceptedTerms = v ?? false),
                    title: const Text(
                      'I confirm all details are accurate and accept SafiPay Terms & Conditions, Cardholder Policy, and Privacy Policy.',
                      style: TextStyle(fontSize: 12, color: AppColors.textSecondary, height: 1.4),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
    }
  }
}
