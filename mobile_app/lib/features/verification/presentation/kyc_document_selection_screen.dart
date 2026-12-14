// ==============================================================================
// SCREEN 16: DOCUMENT TYPE SELECTION
// File: lib/features/verification/presentation/kyc_document_selection_screen.dart
// ==============================================================================

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../app/theme/app_theme.dart';
import '../../../shared/models/country_data.dart';
import '../../../shared/services/app_providers.dart';
import '../../../shared/widgets/country_picker.dart';
import '../../../shared/widgets/safipay_components.dart';
import '../../../shared/widgets/safipay_illustrations.dart';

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
  String? _error;

  @override
  void initState() {
    super.initState();
    final draft = ref.read(kycDraftProvider);
    _docType = draft.documentType;
    _docNumberCtrl = TextEditingController(text: draft.documentNumber);
    _issueDateCtrl = TextEditingController(text: draft.idIssueDate);
    _expiryDateCtrl = TextEditingController(text: draft.idExpiryDate);
    final match = WorldCountries.all.firstWhere(
      (c) => c.name.toLowerCase() == draft.issuingCountry.toLowerCase(),
      orElse: () => WorldCountries.byIso2('AF'),
    );
    _issuingCountryIso = match.iso2;
    _issuingCountryName = match.name;
  }

  Future<void> _pickDate(TextEditingController ctrl, {required bool isExpiry}) async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: isExpiry ? DateTime(now.year + 3, 1, 1) : DateTime(now.year - 1, 1, 1),
      firstDate: DateTime(1990),
      lastDate: DateTime(now.year + 20),
    );
    if (picked != null && mounted) {
      ctrl.text = DateFormat('yyyy-MM-dd').format(picked);
    }
  }

  void _continue() {
    final docNum = _docNumberCtrl.text.trim();
    if (docNum.length < 4) {
      setState(() => _error = 'Please enter a valid document number.');
      return;
    }
    if (_issueDateCtrl.text.trim().isEmpty || _expiryDateCtrl.text.trim().isEmpty) {
      setState(() => _error = 'Please select document issue and expiry dates.');
      return;
    }

    final current = ref.read(kycDraftProvider);
    ref.read(kycDraftProvider.notifier).state = current.copyWith(
      documentType: _docType,
      documentNumber: docNum,
      issuingCountry: _issuingCountryName,
      idIssueDate: _issueDateCtrl.text.trim(),
      idExpiryDate: _expiryDateCtrl.text.trim(),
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
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => context.go('/kyc/personal-information'),
        ),
        title: const Text('Select Document'),
      ),
      body: DedicatedLightSceneBackground(
        tintColor: AppColors.softBlueSurface,
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const LinearProgressIndicator(
                  value: 0.45,
                  minHeight: 6,
                  backgroundColor: AppColors.border,
                  color: AppColors.primary,
                  borderRadius: BorderRadius.all(Radius.circular(4)),
                ),
                const SizedBox(height: 20),
                const Text(
                  'Step 2 of 4 • Document Type',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Choose Verification Document',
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
                  title: 'International Passport',
                  subtitle: 'Bio-data information page only (recommended)',
                  onTap: () => setState(() => _docType = 'AFGHAN_PASSPORT'),
                ),
                const SizedBox(height: 12),
                _DocOptionCard(
                  selected: _docType == 'RESIDENCY_PERMIT',
                  icon: Icons.credit_card_outlined,
                  title: 'Residence Permit',
                  subtitle: 'Front & back sides required',
                  onTap: () => setState(() => _docType = 'RESIDENCY_PERMIT'),
                ),
                const SizedBox(height: 12),
                _DocOptionCard(
                  selected: _docType == 'NATIONAL_ID',
                  icon: Icons.badge_outlined,
                  title: 'Government-Issued National ID',
                  subtitle: 'Electronic Tazkira or national card (front & back)',
                  onTap: () => setState(() => _docType = 'NATIONAL_ID'),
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
                            title: 'Document Issuing Country',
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
                          decoration: const InputDecoration(
                            labelText: 'Issuing Country *',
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
                        decoration: const InputDecoration(
                          labelText: 'Document Number *',
                          hintText: 'Enter exact ID or passport number',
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
                              onTap: () =>
                                  _pickDate(_issueDateCtrl, isExpiry: false),
                              decoration: const InputDecoration(
                                labelText: 'Issue Date *',
                                hintText: 'YYYY-MM-DD',
                                prefixIcon: Icon(Icons.event_outlined, size: 18),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextField(
                              controller: _expiryDateCtrl,
                              readOnly: true,
                              onTap: () =>
                                  _pickDate(_expiryDateCtrl, isExpiry: true),
                              decoration: const InputDecoration(
                                labelText: 'Expiry Date *',
                                hintText: 'YYYY-MM-DD',
                                prefixIcon:
                                    Icon(Icons.event_available_outlined, size: 18),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                SafiClayButton(
                  label: 'Continue to Document Scan',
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
  final VoidCallback onTap;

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
              color: selected ? Colors.white : AppColors.primary,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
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
