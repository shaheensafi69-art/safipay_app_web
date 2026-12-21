// ==============================================================================
// SCREEN 21: ADDRESS VERIFICATION
// File: lib/features/verification/presentation/kyc_address_screen.dart
// ==============================================================================

import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:file_selector/file_selector.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/validators/app_validators.dart';
import '../../../shared/models/country_data.dart';
import '../../../shared/services/app_providers.dart';
import '../../../shared/widgets/country_picker.dart';
import '../../../shared/widgets/safipay_components.dart';
import '../../../shared/widgets/safipay_illustrations.dart';

import '../../../app/localization/app_localizations.dart';
class KycAddressScreen extends ConsumerStatefulWidget {
  const KycAddressScreen({super.key});

  @override
  ConsumerState<KycAddressScreen> createState() => _KycAddressScreenState();
}

class _KycAddressScreenState extends ConsumerState<KycAddressScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _streetCtrl;
  late final TextEditingController _cityCtrl;
  late final TextEditingController _postalCtrl;
  late final TextEditingController _extraCtrl;
  late String _countryName;
  late String _countryIso;
  String? _proofPath;
  String? _proofName;
  String? _proofContentType;
  Uint8List? _proofBytes;

  @override
  void initState() {
    super.initState();
    final draft = ref.read(kycDraftProvider);
    final profile = ref.read(userProfileProvider).valueOrNull;
    final profileCountry = profile?.countryCode ?? 'AF';
    final countryToUse = draft.countryOfResidence == 'Afghanistan'
        ? profileCountry
        : draft.countryOfResidence;
    final match = WorldCountries.all.firstWhere(
      (c) =>
          c.name.toLowerCase() == countryToUse.toLowerCase() ||
          c.iso2.toLowerCase() == countryToUse.toLowerCase(),
      orElse: () => WorldCountries.byIso2('AF'),
    );
    _countryIso = match.iso2;
    _countryName = match.name;
    _streetCtrl = TextEditingController(
      text: draft.streetAddress.isNotEmpty
          ? draft.streetAddress
          : (profile?.residentialAddressJson?['street']?.toString() ?? ''),
    );
    _cityCtrl = TextEditingController(
        text: draft.city.isNotEmpty ? draft.city : (profile?.city ?? ''));
    _postalCtrl = TextEditingController(
        text: draft.postalCode.isNotEmpty
            ? draft.postalCode
            : (profile?.postalCode ?? ''));
    _extraCtrl = TextEditingController(text: draft.additionalAddress);
    _proofPath = draft.addressProofImagePath;
    _proofName = draft.addressProofName;
    _proofContentType = draft.addressProofContentType;
    _proofBytes = draft.addressProofBytes;
  }

  Future<void> _pickProofOfAddress() async {
    final selected = await openFile(
      acceptedTypeGroups: [
        XTypeGroup(
          label: AppLocalizations.tr('Proof of address'),
          extensions: ['pdf', 'jpg', 'jpeg', 'png', 'webp'],
        ),
      ],
    );
    if (selected != null && mounted) {
      final extension = selected.name.split('.').last.toLowerCase();
      final contentType = switch (extension) {
        'pdf' => 'application/pdf',
        'png' => 'image/png',
        'webp' => 'image/webp',
        _ => 'image/jpeg',
      };
      final bytes = await selected.readAsBytes();
      if (bytes.length > 15 * 1024 * 1024) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(AppLocalizations.tr('File must be 15 MB or smaller.'))),
          );
        }
        return;
      }
      setState(() {
        _proofPath = selected.path;
        _proofName = selected.name;
        _proofContentType = contentType;
        _proofBytes = bytes;
      });
    }
  }

  void _continue() {
    if (!_formKey.currentState!.validate()) return;
    if (_proofPath == null || _proofBytes == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.tr('Upload a proof of address to continue.'))),
      );
      return;
    }
    final draft = ref.read(kycDraftProvider);
    ref.read(kycDraftProvider.notifier).state = draft.copyWith(
      countryOfResidence: _countryName,
      streetAddress: _streetCtrl.text.trim(),
      city: _cityCtrl.text.trim(),
      postalCode: _postalCtrl.text.trim(),
      additionalAddress: _extraCtrl.text.trim(),
      addressProofImagePath: _proofPath,
      addressProofBytes: _proofBytes,
      addressProofName: _proofName,
      addressProofContentType: _proofContentType,
      clearAddressProofR2Key: true,
    );
    context.go('/kyc/review');
  }

  @override
  void dispose() {
    _streetCtrl.dispose();
    _cityCtrl.dispose();
    _postalCtrl.dispose();
    _extraCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(userProfileProvider, (previous, next) {
      final profile = next.valueOrNull;
      if (profile == null) return;
      final address = profile.residentialAddressJson;
      if (_countryIso == 'AF' && profile.countryCode.toUpperCase() != 'AF') {
        setState(() {
          _countryIso = WorldCountries.byIso2(profile.countryCode).iso2;
          _countryName = WorldCountries.byIso2(profile.countryCode).name;
        });
      }
      if (_streetCtrl.text.isEmpty) {
        _streetCtrl.text = address?['street']?.toString() ?? '';
      }
      if (_cityCtrl.text.isEmpty) _cityCtrl.text = profile.city ?? '';
      if (_postalCtrl.text.isEmpty) _postalCtrl.text = profile.postalCode ?? '';
    });
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => context.go('/kyc/selfie'),
        ),
        title: Text(AppLocalizations.tr('Address Verification')),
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
                  LinearProgressIndicator(
                    value: 0.90,
                    minHeight: 6,
                    backgroundColor: AppColors.border,
                    color: AppColors.primary,
                    borderRadius: BorderRadius.all(Radius.circular(4)),
                  ),
                  const SizedBox(height: 20),
                  const Center(
                    child: SafiIllustration(
                      type: SafiIllustrationType.addressLocation,
                      size: 110,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    AppLocalizations.tr('Residential Address'),
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 18),
                  SafiClayContainer(
                    radius: 26,
                    child: Column(
                      children: [
                        GestureDetector(
                          onTap: () async {
                            final picked = await showCountryPickerSheet(
                              context: context,
                              title: AppLocalizations.tr('Country of Residence'),
                              selectedIso2: _countryIso,
                            );
                            if (picked != null && mounted) {
                              setState(() {
                                _countryIso = picked.iso2;
                                _countryName = picked.name;
                              });
                            }
                          },
                          child: InputDecorator(
                            decoration: InputDecoration(
                              labelText: AppLocalizations.tr('Country *'),
                            ),
                            child: Row(
                              children: [
                                CircularCountryFlag(
                                  isoCode: _countryIso,
                                  size: 22,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    _countryName,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w700),
                                  ),
                                ),
                                const Icon(Icons.expand_more_rounded),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        TextFormField(
                          controller: _streetCtrl,
                          validator: (v) => AppValidators.requiredField(v,
                              label: AppLocalizations.tr('Street address')),
                          decoration: InputDecoration(
                              labelText: AppLocalizations.tr('Street Address *')),
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: TextFormField(
                                controller: _cityCtrl,
                                validator: (v) => AppValidators.requiredField(v,
                                    label: AppLocalizations.tr('City')),
                                decoration:
                                    InputDecoration(labelText: AppLocalizations.tr('City *')),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: TextFormField(
                                controller: _postalCtrl,
                                decoration: InputDecoration(
                                    labelText: AppLocalizations.tr('Postal Code')),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        TextFormField(
                          controller: _extraCtrl,
                          decoration: InputDecoration(
                            labelText:
                                AppLocalizations.tr('Apartment / Building Details (Optional)'),
                          ),
                        ),
                        const SizedBox(height: 16),
                        GestureDetector(
                          onTap: _pickProofOfAddress,
                          child: Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: _proofPath != null
                                  ? AppColors.successSoft
                                  : AppColors.secondarySurface,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: _proofPath != null
                                    ? AppColors.success.withValues(alpha: 0.4)
                                    : AppColors.border,
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  _proofPath != null
                                      ? Icons.check_circle_rounded
                                      : Icons.upload_file_rounded,
                                  color: _proofPath != null
                                      ? AppColors.success
                                      : AppColors.primaryDark,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        _proofPath != null
                                            ? (_proofName ??
                                                'Proof of Address Attached')
                                            : 'Upload Proof of Address',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 13,
                                        ),
                                      ),
                                      Text(
                                        AppLocalizations.tr('Utility bill, lease, or bank statement · PDF, JPG, PNG or WebP'),
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  SafiClayButton(
                    label: AppLocalizations.tr('Review Submission'),
                    icon: Icons.fact_check_outlined,
                    onPressed: _continue,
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
