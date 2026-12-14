// ==============================================================================
// SCREEN 15: KYC PERSONAL INFORMATION
// File: lib/features/verification/presentation/kyc_personal_info_screen.dart
// ==============================================================================

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/validators/app_validators.dart';
import '../../../shared/models/country_data.dart';
import '../../../shared/services/app_providers.dart';
import '../../../shared/widgets/country_picker.dart';
import '../../../shared/widgets/safipay_components.dart';
import '../../../shared/widgets/safipay_illustrations.dart';

class KycPersonalInfoScreen extends ConsumerStatefulWidget {
  const KycPersonalInfoScreen({super.key});

  @override
  ConsumerState<KycPersonalInfoScreen> createState() =>
      _KycPersonalInfoScreenState();
}

class _KycPersonalInfoScreenState extends ConsumerState<KycPersonalInfoScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _firstCtrl;
  late final TextEditingController _lastCtrl;
  late final TextEditingController _dobCtrl;
  late final TextEditingController _occupationCtrl;
  late final TextEditingController _addressCtrl;
  late String _nationalityName;
  late String _nationalityIso;
  late String _residenceName;
  late String _residenceIso;
  late String _incomeRange;

  static const _incomeBrackets = [
    'Under \$500 / month',
    '\$500 - \$2,000 / month',
    '\$2,000 - \$5,000 / month',
    '\$5,000 - \$10,000 / month',
    'Over \$10,000 / month',
  ];

  String _findIso(String nameOrCode) {
    final lower = nameOrCode.trim().toLowerCase();
    for (final c in WorldCountries.all) {
      if (c.iso2.toLowerCase() == lower || c.name.toLowerCase() == lower) {
        return c.iso2;
      }
    }
    return 'AF';
  }

  @override
  void initState() {
    super.initState();
    final draft = ref.read(kycDraftProvider);
    final profile = ref.read(userProfileProvider).valueOrNull;

    _firstCtrl = TextEditingController(
      text: draft.firstName.isNotEmpty
          ? draft.firstName
          : (profile?.firstName ?? ''),
    );
    _lastCtrl = TextEditingController(
      text: draft.lastName.isNotEmpty
          ? draft.lastName
          : (profile?.lastName ?? ''),
    );
    _dobCtrl = TextEditingController(
      text: draft.dob.isNotEmpty ? draft.dob : (profile?.dateOfBirth ?? ''),
    );
    _occupationCtrl = TextEditingController(
      text: draft.occupation.isNotEmpty
          ? draft.occupation
          : (profile?.occupation ?? ''),
    );
    _addressCtrl = TextEditingController(
      text: draft.streetAddress.isNotEmpty
          ? draft.streetAddress
          : (profile?.residentialAddress ?? ''),
    );

    final nat = (profile?.nationality?.isNotEmpty == true)
        ? profile!.nationality!
        : draft.nationality;
    _nationalityIso = _findIso(nat);
    _nationalityName = WorldCountries.byIso2(_nationalityIso).name;

    final res = (profile?.countryCode.isNotEmpty == true)
        ? profile!.countryCode
        : draft.countryOfResidence;
    _residenceIso = _findIso(res);
    _residenceName = WorldCountries.byIso2(_residenceIso).name;

    _incomeRange = _incomeBrackets.contains(draft.incomeRange)
        ? draft.incomeRange
        : _incomeBrackets[1];
  }

  Future<void> _pickDob() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime(now.year - 25, 1, 1),
      firstDate: DateTime(1920),
      lastDate: DateTime(now.year - 18, now.month, now.day),
    );
    if (picked != null && mounted) {
      _dobCtrl.text = DateFormat('yyyy-MM-dd').format(picked);
    }
  }

  void _next() {
    if (!_formKey.currentState!.validate()) return;
    final current = ref.read(kycDraftProvider);
    ref.read(kycDraftProvider.notifier).state = current.copyWith(
      firstName: _firstCtrl.text.trim(),
      lastName: _lastCtrl.text.trim(),
      dob: _dobCtrl.text.trim(),
      nationality: _nationalityName,
      countryOfResidence: _residenceName,
      occupation: _occupationCtrl.text.trim(),
      incomeRange: _incomeRange,
      streetAddress: _addressCtrl.text.trim(),
    );
    context.go('/kyc/document-selection');
  }

  @override
  void dispose() {
    _firstCtrl.dispose();
    _lastCtrl.dispose();
    _dobCtrl.dispose();
    _occupationCtrl.dispose();
    _addressCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => context.go('/kyc/introduction'),
        ),
        title: const Text('Personal Information'),
      ),
      body: DedicatedLightSceneBackground(
        tintColor: AppColors.softBlueSurface,
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const LinearProgressIndicator(
                    value: 0.25,
                    minHeight: 6,
                    backgroundColor: AppColors.border,
                    color: AppColors.primary,
                    borderRadius: BorderRadius.all(Radius.circular(4)),
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'Step 1 of 4 • Full Legal Profile',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: AppColors.primary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Identity & Financial Profile',
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Provide your complete legal identity, occupation, and residence details as required by banking compliance.',
                    style: TextStyle(
                      fontSize: 13,
                      color: AppColors.textSecondary,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 20),

                  SafiClayContainer(
                    radius: 26,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        TextFormField(
                          controller: _firstCtrl,
                          textCapitalization: TextCapitalization.words,
                          validator: (v) =>
                              AppValidators.requiredField(v, label: 'Legal first name'),
                          decoration: const InputDecoration(
                            labelText: 'Legal First Name *',
                            prefixIcon: Icon(Icons.person_outline_rounded),
                          ),
                        ),
                        const SizedBox(height: 14),
                        TextFormField(
                          controller: _lastCtrl,
                          textCapitalization: TextCapitalization.words,
                          validator: (v) =>
                              AppValidators.requiredField(v, label: 'Legal last name'),
                          decoration: const InputDecoration(
                            labelText: 'Legal Last Name *',
                            prefixIcon: Icon(Icons.badge_outlined),
                          ),
                        ),
                        const SizedBox(height: 14),
                        TextFormField(
                          controller: _dobCtrl,
                          readOnly: true,
                          onTap: _pickDob,
                          validator: (v) =>
                              AppValidators.requiredField(v, label: 'Date of birth'),
                          decoration: const InputDecoration(
                            labelText: 'Date of Birth (YYYY-MM-DD) *',
                            hintText: '1995-05-14',
                            prefixIcon: Icon(Icons.cake_outlined),
                            suffixIcon: Icon(Icons.calendar_month_rounded),
                          ),
                        ),
                        const SizedBox(height: 14),

                        // Nationality Picker
                        GestureDetector(
                          onTap: () async {
                            final picked = await showCountryPickerSheet(
                              context: context,
                              title: 'Select Nationality',
                              selectedIso2: _nationalityIso,
                            );
                            if (picked != null && mounted) {
                              setState(() {
                                _nationalityIso = picked.iso2;
                                _nationalityName = picked.name;
                              });
                            }
                          },
                          child: InputDecorator(
                            decoration: const InputDecoration(
                              labelText: 'Nationality *',
                            ),
                            child: Row(
                              children: [
                                CircularCountryFlag(
                                  isoCode: _nationalityIso,
                                  size: 24,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    _nationalityName,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                const Icon(Icons.expand_more_rounded),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),

                        // Country of Residence Picker
                        GestureDetector(
                          onTap: () async {
                            final picked = await showCountryPickerSheet(
                              context: context,
                              title: 'Country of Residence',
                              selectedIso2: _residenceIso,
                            );
                            if (picked != null && mounted) {
                              setState(() {
                                _residenceIso = picked.iso2;
                                _residenceName = picked.name;
                              });
                            }
                          },
                          child: InputDecorator(
                            decoration: const InputDecoration(
                              labelText: 'Country of Residence *',
                            ),
                            child: Row(
                              children: [
                                CircularCountryFlag(
                                  isoCode: _residenceIso,
                                  size: 24,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    _residenceName,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                const Icon(Icons.expand_more_rounded),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),

                        TextFormField(
                          controller: _occupationCtrl,
                          textCapitalization: TextCapitalization.words,
                          validator: (v) =>
                              AppValidators.requiredField(v, label: 'Occupation / Profession'),
                          decoration: const InputDecoration(
                            labelText: 'Occupation / Profession *',
                            hintText: 'Software Engineer, Trader, Student',
                            prefixIcon: Icon(Icons.work_outline_rounded),
                          ),
                        ),
                        const SizedBox(height: 14),

                        DropdownButtonFormField<String>(
                          initialValue: _incomeRange,
                          decoration: const InputDecoration(
                            labelText: 'Monthly Income Range *',
                            prefixIcon: Icon(Icons.payments_outlined),
                          ),
                          items: _incomeBrackets
                              .map((b) => DropdownMenuItem(value: b, child: Text(b)))
                              .toList(),
                          onChanged: (v) {
                            if (v != null) setState(() => _incomeRange = v);
                          },
                        ),
                        const SizedBox(height: 14),

                        TextFormField(
                          controller: _addressCtrl,
                          validator: (v) =>
                              AppValidators.requiredField(v, label: 'Residential address'),
                          decoration: const InputDecoration(
                            labelText: 'Primary Street Address *',
                            prefixIcon: Icon(Icons.home_outlined),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  SafiClayButton(
                    label: 'Continue to Document Selection',
                    icon: Icons.arrow_forward_rounded,
                    onPressed: _next,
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
