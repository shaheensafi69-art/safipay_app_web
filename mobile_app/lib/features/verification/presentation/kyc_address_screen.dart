// ==============================================================================
// SCREEN 21: ADDRESS VERIFICATION
// File: lib/features/verification/presentation/kyc_address_screen.dart
// ==============================================================================

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/validators/app_validators.dart';
import '../../../shared/models/country_data.dart';
import '../../../shared/services/app_providers.dart';
import '../../../shared/widgets/country_picker.dart';
import '../../../shared/widgets/safipay_components.dart';
import '../../../shared/widgets/safipay_illustrations.dart';

class KycAddressScreen extends ConsumerStatefulWidget {
  const KycAddressScreen({super.key});

  @override
  ConsumerState<KycAddressScreen> createState() => _KycAddressScreenState();
}

class _KycAddressScreenState extends ConsumerState<KycAddressScreen> {
  final _formKey = GlobalKey<FormState>();
  final _picker = ImagePicker();
  late final TextEditingController _streetCtrl;
  late final TextEditingController _cityCtrl;
  late final TextEditingController _postalCtrl;
  late final TextEditingController _extraCtrl;
  late String _countryName;
  late String _countryIso;
  String? _proofPath;

  @override
  void initState() {
    super.initState();
    final draft = ref.read(kycDraftProvider);
    final match = WorldCountries.all.firstWhere(
      (c) => c.name.toLowerCase() == draft.countryOfResidence.toLowerCase(),
      orElse: () => WorldCountries.byIso2('AF'),
    );
    _countryIso = match.iso2;
    _countryName = match.name;
    _streetCtrl = TextEditingController(text: draft.streetAddress);
    _cityCtrl = TextEditingController(text: draft.city);
    _postalCtrl = TextEditingController(text: draft.postalCode);
    _extraCtrl = TextEditingController(text: draft.additionalAddress);
    _proofPath = draft.addressProofImagePath;
  }

  Future<void> _pickProofOfAddress() async {
    final img = await _picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
      maxWidth: 1600,
    );
    if (img != null && mounted) {
      setState(() => _proofPath = img.path);
    }
  }

  void _continue() {
    if (!_formKey.currentState!.validate()) return;
    final draft = ref.read(kycDraftProvider);
    ref.read(kycDraftProvider.notifier).state = draft.copyWith(
      countryOfResidence: _countryName,
      streetAddress: _streetCtrl.text.trim(),
      city: _cityCtrl.text.trim(),
      postalCode: _postalCtrl.text.trim(),
      additionalAddress: _extraCtrl.text.trim(),
      addressProofImagePath: _proofPath,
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
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => context.go('/kyc/selfie'),
        ),
        title: const Text('Address Verification'),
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
                  const Text(
                    'Residential Address',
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
                              title: 'Country of Residence',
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
                            decoration: const InputDecoration(
                              labelText: 'Country *',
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
                          validator: (v) =>
                              AppValidators.requiredField(v, label: 'Street address'),
                          decoration: const InputDecoration(
                              labelText: 'Street Address *'),
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: TextFormField(
                                controller: _cityCtrl,
                                validator: (v) =>
                                    AppValidators.requiredField(v, label: 'City'),
                                decoration:
                                    const InputDecoration(labelText: 'City *'),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: TextFormField(
                                controller: _postalCtrl,
                                decoration: const InputDecoration(
                                    labelText: 'Postal Code'),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        TextFormField(
                          controller: _extraCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Apartment / Building Details (Optional)',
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
                                            ? 'Proof of Address Attached'
                                            : 'Attach Proof of Address (Recommended)',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 13,
                                        ),
                                      ),
                                      const Text(
                                        'Utility bill, lease, or bank statement uploaded to Cloudflare R2',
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
                    label: 'Review Submission',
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
