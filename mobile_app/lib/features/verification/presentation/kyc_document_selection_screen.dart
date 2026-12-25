// ==============================================================================
// SCREEN 16: DOCUMENT TYPE SELECTION
// File: lib/features/verification/presentation/kyc_document_selection_screen.dart
// ==============================================================================

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../app/theme/app_theme.dart';
import '../../../shared/models/country_data.dart';
import '../../../shared/services/app_providers.dart';
import '../../../shared/widgets/country_picker.dart';
import '../../../shared/widgets/safipay_components.dart';
import '../../../shared/widgets/safipay_illustrations.dart';

import '../../../app/localization/app_localizations.dart';
class KycDocumentSelectionScreen extends ConsumerStatefulWidget {
  const KycDocumentSelectionScreen({super.key});

  @override
  ConsumerState<KycDocumentSelectionScreen> createState() =>
      _KycDocumentSelectionScreenState();
}

class _KycDocumentSelectionScreenState
    extends ConsumerState<KycDocumentSelectionScreen> {
  late String _docType;
  late String _issuingCountryIso;
  late String _issuingCountryName;
  late final TextEditingController _docNumberCtrl;
  late final TextEditingController _issueDateCtrl;
  late final TextEditingController _expiryDateCtrl;
  bool _idHasNoExpiry = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final draft = ref.read(kycDraftProvider);
    final profile = ref.read(userProfileProvider).valueOrNull;
    final profileIdType = profile?.idType?.toUpperCase();
    _docType = profileIdType == 'NATIONAL_ID'
        ? profileIdType!
        : (profileIdType == 'RESIDENCE_PERMIT'
            ? profileIdType!
            : draft.documentType);
    _docNumberCtrl = TextEditingController(
      text: draft.documentNumber.isNotEmpty
          ? draft.documentNumber
          : (profile?.passportOrIdNumber ?? ''),
    );
    _issueDateCtrl = TextEditingController(
      text: draft.idIssueDate.isNotEmpty
          ? draft.idIssueDate
          : (profile?.idIssueDate ?? ''),
    );
    _expiryDateCtrl = TextEditingController(
      text: draft.idExpiryDate.isNotEmpty
          ? draft.idExpiryDate
          : (profile?.idExpiryDate ?? ''),
    );
    _idHasNoExpiry =
        _docType == 'NATIONAL_ID' && _expiryDateCtrl.text.trim().isEmpty;
    final issuingCountry = profile?.nationality ?? draft.issuingCountry;
    final match = WorldCountries.all.firstWhere(
      (c) =>
          c.name.toLowerCase() == issuingCountry.toLowerCase() ||
          c.iso2.toLowerCase() == issuingCountry.toLowerCase(),
      orElse: () => WorldCountries.byIso2('AF'),
    );
    _issuingCountryIso = match.iso2;
    _issuingCountryName = match.name;
  }

  void _continue() {
    final docNum = _docNumberCtrl.text.trim();
    if (docNum.length < 4) {
      setState(() => _error = 'Please enter a valid document number.');
      return;
    }
    if (_issueDateCtrl.text.trim().isEmpty ||
        (!(_docType == 'NATIONAL_ID' && _idHasNoExpiry) &&
            _expiryDateCtrl.text.trim().isEmpty)) {
      setState(() => _error = 'Please select document issue and expiry dates.');
      return;
    }

    final current = ref.read(kycDraftProvider);
    ref.read(kycDraftProvider.notifier).state = current.copyWith(
      documentType: _docType,
      documentNumber: docNum,
      issuingCountry: _issuingCountryName,
      idIssueDate: _issueDateCtrl.text.trim(),
      idExpiryDate: (_docType == 'NATIONAL_ID' && _idHasNoExpiry)
          ? ''
          : _expiryDateCtrl.text.trim(),
      clearFrontR2Key: _docType != current.documentType,
      clearBackR2Key: _docType != current.documentType,
      clearSelfieR2Key: _docType != current.documentType,
      clearLivenessVideoR2Key: _docType != current.documentType,
    );

    if (_docType == 'AFGHAN_PASSPORT') {
      context.go('/kyc/document-front?mode=passport');
    } else {
      context.go('/kyc/document-front?mode=front');
    }
  }

  @override
  void dispose() {
    _docNumberCtrl.dispose();
    _issueDateCtrl.dispose();
    _expiryDateCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final signupDocumentType =
        ref.watch(userProfileProvider).valueOrNull?.idType;
    final documentTypeLocked = signupDocumentType?.isNotEmpty == true;
    ref.listen(userProfileProvider, (previous, next) {
      final profile = next.valueOrNull;
      if (profile == null) return;
      final profileIdType = profile.idType?.toUpperCase();
      final lockedType = switch (profileIdType) {
        'NATIONAL_ID' => 'NATIONAL_ID',
        'RESIDENCE_PERMIT' => 'RESIDENCE_PERMIT',
        'PASSPORT' => 'AFGHAN_PASSPORT',
        _ => null,
      };
      if (lockedType != null && _docType != lockedType) {
        setState(() => _docType = lockedType);
      }
      if (_docNumberCtrl.text.isEmpty) {
        _docNumberCtrl.text = profile.passportOrIdNumber ?? '';
      }
      if (_issueDateCtrl.text.isEmpty) {
        _issueDateCtrl.text = profile.idIssueDate ?? '';
      }
      if (_expiryDateCtrl.text.isEmpty) {
        _expiryDateCtrl.text = profile.idExpiryDate ?? '';
      }
    });
    ref.listen(userProfileProvider, (previous, next) {
      final profile = next.valueOrNull;
      if (profile == null) return;
      final profileIdType = profile.idType?.toUpperCase();
      final lockedType = switch (profileIdType) {
        'NATIONAL_ID' => 'NATIONAL_ID',
        'RESIDENCE_PERMIT' => 'RESIDENCE_PERMIT',
        'PASSPORT' => 'AFGHAN_PASSPORT',
        _ => null,
      };
      if (lockedType != null && _docType != lockedType) {
        setState(() => _docType = lockedType);
      }
      if (_docNumberCtrl.text.isEmpty) {
        _docNumberCtrl.text = profile.passportOrIdNumber ?? '';
      }
      if (_issueDateCtrl.text.isEmpty) {
        _issueDateCtrl.text = profile.idIssueDate ?? '';
      }
      if (_expiryDateCtrl.text.isEmpty) {
        _expiryDateCtrl.text = profile.idExpiryDate ?? '';
      }
    });
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => context.go('/kyc/personal-information'),
        ),
        title: Text(AppLocalizations.tr('Select Document')),
      ),
      body: DedicatedLightSceneBackground(
        tintColor: AppColors.softBlueSurface,
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                LinearProgressIndicator(
                  value: 0.45,
                  minHeight: 6,
                  backgroundColor: AppColors.border,
                  color: AppColors.primary,
                  borderRadius: BorderRadius.all(Radius.circular(4)),
                ),
                const SizedBox(height: 20),
                Text(
                  AppLocalizations.tr('Step 2 of 4 • Document Type'),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  AppLocalizations.tr('Choose Verification Document'),
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 16),
                if (_error != null) ...[
                  SafiErrorBanner(message: _error!),
                  const SizedBox(height: 16),
                ],
                _DocOptionCard(
                  selected: _docType == 'AFGHAN_PASSPORT',
                  icon: Icons.menu_book_rounded,
                  title: AppLocalizations.tr('International Passport'),
                  subtitle: AppLocalizations.tr('Bio-data information page only (recommended)'),
                  onTap: documentTypeLocked
                      ? null
                      : () => setState(() => _docType = 'AFGHAN_PASSPORT'),
                ),
                const SizedBox(height: 12),
                _DocOptionCard(
                  selected: _docType == 'RESIDENCE_PERMIT',
                  icon: Icons.credit_card_outlined,
                  title: AppLocalizations.tr('Residence Permit'),
                  subtitle: AppLocalizations.tr('Front & back sides required'),
                  onTap: documentTypeLocked
                      ? null
                      : () => setState(() => _docType = 'RESIDENCE_PERMIT'),
                ),
                const SizedBox(height: 12),
                _DocOptionCard(
                  selected: _docType == 'NATIONAL_ID',
                  icon: Icons.badge_outlined,
                  title: AppLocalizations.tr('Government-Issued National ID'),
                  subtitle:
                      AppLocalizations.tr('Electronic Tazkira or national card (front & back)'),
                  onTap: documentTypeLocked
                      ? null
                      : () => setState(() => _docType = 'NATIONAL_ID'),
                ),
                const SizedBox(height: 20),
                SafiClayContainer(
                  radius: 24,
                  child: Column(
                    children: [
                      GestureDetector(
                        onTap: () async {
                          final picked = await showCountryPickerSheet(
                            context: context,
                            title: AppLocalizations.tr('Document Issuing Country'),
                            selectedIso2: _issuingCountryIso,
                          );
                          if (picked != null && mounted) {
                            setState(() {
                              _issuingCountryIso = picked.iso2;
                              _issuingCountryName = picked.name;
                            });
                          }
                        },
                        child: InputDecorator(
                          decoration: InputDecoration(
                            labelText: AppLocalizations.tr('Issuing Country *'),
                          ),
                          child: Row(
                            children: [
                              CircularCountryFlag(
                                isoCode: _issuingCountryIso,
                                size: 22,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  _issuingCountryName,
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
                      TextField(
                        controller: _docNumberCtrl,
                        readOnly: true,
                        decoration: InputDecoration(
                          labelText: AppLocalizations.tr('Document Number *'),
                          helperText: AppLocalizations.tr('Imported from sign-up details'),
                          prefixIcon: Icon(Icons.numbers_rounded, size: 20),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _issueDateCtrl,
                              readOnly: true,
                              decoration: InputDecoration(
                                labelText: AppLocalizations.tr('Issue Date *'),
                                hintText: 'YYYY-MM-DD',
                                helperText: AppLocalizations.tr('From sign-up'),
                                prefixIcon:
                                    Icon(Icons.event_outlined, size: 18),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextField(
                              controller: _expiryDateCtrl,
                              readOnly: true,
                              enabled:
                                  !(_docType == 'NATIONAL_ID' && _idHasNoExpiry),
                              decoration: InputDecoration(
                                labelText: AppLocalizations.tr('Expiry Date *'),
                                hintText: (_docType == 'NATIONAL_ID' &&
                                        _idHasNoExpiry)
                                    ? 'No expiry date'
                                    : 'YYYY-MM-DD',
                                helperText: AppLocalizations.tr('From sign-up'),
                                prefixIcon: Icon(Icons.event_available_outlined,
                                    size: 18),
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (_docType == 'NATIONAL_ID') ...[
                        const SizedBox(height: 6),
                        CheckboxListTile(
                          value: _idHasNoExpiry,
                          contentPadding: EdgeInsets.zero,
                          controlAffinity: ListTileControlAffinity.leading,
                          activeColor: AppColors.primary,
                          title: Text(
                            'My ID card does not have an expiry date',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          onChanged: (val) => setState(() {
                            _idHasNoExpiry = val ?? false;
                            if (_idHasNoExpiry) {
                              _expiryDateCtrl.clear();
                            }
                          }),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                SafiClayButton(
                  label: AppLocalizations.tr('Continue to Document Scan'),
                  icon: Icons.camera_alt_outlined,
                  onPressed: _continue,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DocOptionCard extends StatelessWidget {
  final bool selected;
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;

  const _DocOptionCard({
    required this.selected,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return SafiCardContainer(
      onTap: onTap,
      color: selected ? AppColors.secondarySurface : AppColors.surface,
      borderColor: selected ? AppColors.primary : AppColors.border,
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: selected ? AppColors.primary : AppColors.background,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              icon,
              color: selected ? AppColors.onPrimary : AppColors.primary,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  style: TextStyle(
                      fontSize: 12, color: AppColors.textSecondary),
                ),
              ],
            ),
          ),
          Icon(
            selected ? Icons.radio_button_checked : Icons.radio_button_off,
            color: selected ? AppColors.primary : AppColors.textMuted,
          ),
        ],
      ),
    );
  }
}
