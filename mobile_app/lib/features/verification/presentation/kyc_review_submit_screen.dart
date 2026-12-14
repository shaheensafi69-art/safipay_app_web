// ==============================================================================
// SCREENS 22 & 23: REVIEW INFORMATION & VERIFICATION SUBMISSION
// File: lib/features/verification/presentation/kyc_review_submit_screen.dart
// ==============================================================================

import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/api/supabase_service.dart';
import '../../../core/errors/app_exception.dart';
import '../../../shared/services/app_providers.dart';
import '../../../shared/widgets/safipay_components.dart';
import '../../../shared/widgets/safipay_illustrations.dart';

class KycReviewSubmitScreen extends ConsumerStatefulWidget {
  const KycReviewSubmitScreen({super.key});

  @override
  ConsumerState<KycReviewSubmitScreen> createState() =>
      _KycReviewSubmitScreenState();
}

class _KycReviewSubmitScreenState
    extends ConsumerState<KycReviewSubmitScreen> {
  bool _isSubmitting = false;
  String? _error;

  Future<void> _submit() async {
    final draft = ref.read(kycDraftProvider);
    if (draft.frontImagePath == null || draft.selfieImagePath == null) {
      setState(() => _error = 'Document and selfie photos are required.');
      return;
    }

    setState(() {
      _isSubmitting = true;
      _error = null;
    });

    try {
      final api = SupabaseService();
      final uploadUrls = await api.getKycUploadUrls(
        documentType: draft.documentType,
        documentNumber: draft.documentNumber,
      );

      final frontKey = uploadUrls['frontKey'] as String;
      final selfieKey = uploadUrls['selfieKey'] as String;

      await api.uploadFileToPresignedUrl(
        uploadUrls['frontUploadUrl'] as String,
        File(draft.frontImagePath!),
      );
      await api.uploadFileToPresignedUrl(
        uploadUrls['selfieUploadUrl'] as String,
        File(draft.selfieImagePath!),
      );

      String? backKey;
      if (draft.backImagePath != null && uploadUrls['backUploadUrl'] != null) {
        await api.uploadFileToPresignedUrl(
          uploadUrls['backUploadUrl'] as String,
          File(draft.backImagePath!),
        );
        backKey = uploadUrls['backKey'] as String;
      }

      String? addressProofKey;
      if (draft.addressProofImagePath != null &&
          uploadUrls['addressProofUploadUrl'] != null) {
        await api.uploadFileToPresignedUrl(
          uploadUrls['addressProofUploadUrl'] as String,
          File(draft.addressProofImagePath!),
        );
        addressProofKey = uploadUrls['addressProofKey'] as String;
      }

      final profile = ref.read(userProfileProvider).valueOrNull;

      await api.submitKycSubmission(
        documentType: draft.documentType,
        documentNumber: draft.documentNumber,
        issuingCountry: draft.issuingCountry,
        idIssueDate: draft.idIssueDate,
        idExpiryDate: draft.idExpiryDate,
        frontR2Key: frontKey,
        backR2Key: backKey,
        selfieR2Key: selfieKey,
        addressProofR2Key: addressProofKey,
        profileFields: {
          'first_name': draft.firstName,
          'last_name': draft.lastName,
          'full_name': '${draft.firstName} ${draft.lastName}'.trim(),
          'phone_number': profile?.phone,
          'date_of_birth': draft.dob.isNotEmpty ? draft.dob : null,
          'nationality': draft.nationality,
          'country_residence': draft.countryOfResidence,
          'occupation': draft.occupation,
          'income_range': draft.incomeRange,
          'street': draft.streetAddress,
          'city': draft.city,
          'postal_code': draft.postalCode,
        },
      );

      refreshAllFinancialData(ref);
      if (!mounted) return;
      context.go('/kyc/pending');
    } catch (e) {
      setState(() {
        _error = AppException.readable(e);
        _isSubmitting = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final draft = ref.watch(kycDraftProvider);

    if (_isSubmitting) {
      return Scaffold(
        backgroundColor: AppColors.background,
        body: DedicatedLightSceneBackground(
          tintColor: AppColors.softBlueSurface,
          child: const Center(
            child: Padding(
              padding: EdgeInsets.all(32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SafiIllustration(
                    type: SafiIllustrationType.identityShield,
                    size: 148,
                  ),
                  SizedBox(height: 28),
                  CircularProgressIndicator(color: AppColors.primary),
                  SizedBox(height: 24),
                  Text(
                    'Your information is being securely submitted.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  SizedBox(height: 8),
                  Text(
                    'Encrypting and transferring verification files to the private compliance vault...',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => context.go('/kyc/address'),
        ),
        title: const Text('Review Information'),
      ),
      body: DedicatedLightSceneBackground(
        tintColor: AppColors.softBlueSurface,
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Confirm Your Details',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Please review each section carefully before submitting.',
                  style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
                ),
                const SizedBox(height: 18),

                if (_error != null) ...[
                  SafiErrorBanner(message: _error!),
                  const SizedBox(height: 16),
                ],

                _ReviewSection(
                  title: 'Personal Identity & Financial Profile',
                  onEdit: () => context.go('/kyc/personal-information'),
                  rows: {
                    'Full Name': '${draft.firstName} ${draft.lastName}',
                    'Date of Birth': draft.dob,
                    'Nationality': draft.nationality,
                    'Occupation': draft.occupation,
                    'Income Range': draft.incomeRange,
                  },
                ),
                const SizedBox(height: 14),
                _ReviewSection(
                  title: 'Identity Document (Cloudflare R2 Vault)',
                  onEdit: () => context.go('/kyc/document-selection'),
                  rows: {
                    'Type': draft.documentType.replaceAll('_', ' '),
                    'Issuing Country': draft.issuingCountry,
                    'Number': draft.documentNumber,
                    'Issue Date': draft.idIssueDate,
                    'Expiry Date': draft.idExpiryDate,
                    'Front Scan': draft.frontImagePath != null ? 'Ready for R2' : 'Missing',
                    if (draft.documentType != 'AFGHAN_PASSPORT')
                      'Back Scan': draft.backImagePath != null ? 'Ready for R2' : 'Missing',
                    'Selfie': draft.selfieImagePath != null ? 'Ready for R2' : 'Missing',
                  },
                ),
                const SizedBox(height: 14),
                _ReviewSection(
                  title: 'Residential Address',
                  onEdit: () => context.go('/kyc/address'),
                  rows: {
                    'Country': draft.countryOfResidence,
                    'Street': draft.streetAddress,
                    'City': draft.city,
                    if (draft.postalCode.isNotEmpty) 'Postal Code': draft.postalCode,
                    'Address Proof': draft.addressProofImagePath != null ? 'Attached (R2)' : 'Optional',
                  },
                ),
                const SizedBox(height: 28),

                SafiClayButton(
                  label: 'Encrypt & Submit Verification',
                  icon: Icons.verified_user_rounded,
                  onPressed: _submit,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ReviewSection extends StatelessWidget {
  final String title;
  final VoidCallback onEdit;
  final Map<String, String> rows;

  const _ReviewSection({
    required this.title,
    required this.onEdit,
    required this.rows,
  });

  @override
  Widget build(BuildContext context) {
    return SafiCardContainer(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
              TextButton(
                onPressed: onEdit,
                child: const Text(
                  'Edit',
                  style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          const Divider(height: 12),
          ...rows.entries.map(
            (e) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(e.key, style: const TextStyle(fontSize: 13, color: AppColors.textSecondary)),
                  Flexible(
                    child: Text(
                      e.value.isEmpty ? '-' : e.value,
                      textAlign: TextAlign.right,
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
