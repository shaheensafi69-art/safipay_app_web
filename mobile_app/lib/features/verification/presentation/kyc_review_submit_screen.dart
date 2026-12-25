// ==============================================================================
// SCREENS 22 & 23: REVIEW INFORMATION & VERIFICATION SUBMISSION
// File: lib/features/verification/presentation/kyc_review_submit_screen.dart
// ==============================================================================

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/api/supabase_service.dart';
import '../../../core/errors/app_exception.dart';
import '../../../shared/services/app_providers.dart';
import '../../../shared/widgets/safipay_components.dart';
import '../../../shared/widgets/safipay_illustrations.dart';

import '../../../app/localization/app_localizations.dart';
class KycReviewSubmitScreen extends ConsumerStatefulWidget {
  const KycReviewSubmitScreen({super.key});

  @override
  ConsumerState<KycReviewSubmitScreen> createState() =>
      _KycReviewSubmitScreenState();
}

class _KycReviewSubmitScreenState extends ConsumerState<KycReviewSubmitScreen> {
  bool _isSubmitting = false;
  String? _error;

  Future<void> _submit() async {
    final initialDraft = ref.read(kycDraftProvider);
    var stage = 'Preparing secure upload';
    if ((initialDraft.frontR2Key == null &&
            initialDraft.frontImageBytes == null) ||
        (initialDraft.selfieR2Key == null &&
            initialDraft.selfieImageBytes == null)) {
      setState(() => _error = 'Document and selfie photos are required.');
      return;
    }

    setState(() {
      _isSubmitting = true;
      _error = null;
    });

    try {
      final api = SupabaseService();
      final existingSubmission = await api.getLatestKycVerification();
      final existingStatus =
          existingSubmission?['status']?.toString().toUpperCase();
      if (const {'PENDING', 'IN_REVIEW', 'UNDER_REVIEW', 'SUBMITTED'}
              .contains(existingStatus) ||
          const {'APPROVED', 'VERIFIED'}.contains(existingStatus)) {
        refreshAllFinancialData(ref);
        if (mounted) {
          context.go(
              existingStatus == 'APPROVED' || existingStatus == 'VERIFIED'
                  ? '/kyc/approved'
                  : '/kyc/pending');
        }
        return;
      }
      final needsBack =
          initialDraft.backImagePath != null || initialDraft.backR2Key != null;
      final needsAddressProof = initialDraft.addressProofImagePath != null ||
          initialDraft.addressProofR2Key != null;
      final needsUploadUrls = initialDraft.frontR2Key == null ||
          initialDraft.selfieR2Key == null ||
          initialDraft.livenessVideoR2Key == null ||
          (needsBack && initialDraft.backR2Key == null) ||
          (needsAddressProof && initialDraft.addressProofR2Key == null);
      final uploadUrls = needsUploadUrls
          ? await api.getKycUploadUrls(
              addressProofContentType: initialDraft.addressProofContentType,
              addressProofExtension:
                  initialDraft.addressProofName?.split('.').last,
              livenessVideoContentType: initialDraft.livenessVideoContentType,
              livenessVideoExtension:
                  initialDraft.livenessVideoPath?.split('.').last,
            )
          : <String, dynamic>{};

      String? frontKey = ref.read(kycDraftProvider).frontR2Key;
      if (frontKey == null) {
        final bytes = ref.read(kycDraftProvider).frontImageBytes;
        if (bytes == null) {
          throw const AppException(
              'Please reselect the front of your document.');
        }
        stage = 'Uploading identity photos';
        frontKey = uploadUrls['frontKey'] as String;
        await api.uploadBytesToPresignedUrl(
          uploadUrls['frontUploadUrl'] as String,
          bytes,
          contentType: 'image/jpeg',
        );
        ref.read(kycDraftProvider.notifier).state =
            ref.read(kycDraftProvider).copyWith(frontR2Key: frontKey);
      }

      String? selfieKey = ref.read(kycDraftProvider).selfieR2Key;
      if (selfieKey == null) {
        final bytes = ref.read(kycDraftProvider).selfieImageBytes;
        if (bytes == null) {
          throw const AppException('Please retake your selfie.');
        }
        stage = 'Uploading identity photos';
        selfieKey = uploadUrls['selfieKey'] as String;
        await api.uploadBytesToPresignedUrl(
          uploadUrls['selfieUploadUrl'] as String,
          bytes,
          contentType: 'image/jpeg',
        );
        ref.read(kycDraftProvider.notifier).state =
            ref.read(kycDraftProvider).copyWith(selfieR2Key: selfieKey);
      }

      String? livenessVideoKey = ref.read(kycDraftProvider).livenessVideoR2Key;
      if (livenessVideoKey == null) {
        final currentDraft = ref.read(kycDraftProvider);
        final bytes = currentDraft.livenessVideoBytes;
        final contentType = currentDraft.livenessVideoContentType;
        if (bytes == null || contentType == null) {
          throw const AppException(
              'Please complete the guided liveness recording before submitting.');
        }
        stage = 'Uploading liveness video';
        livenessVideoKey = uploadUrls['livenessVideoKey'] as String;
        await api.uploadBytesToPresignedUrl(
          uploadUrls['livenessVideoUploadUrl'] as String,
          bytes,
          contentType: contentType,
        );
        ref.read(kycDraftProvider.notifier).state = ref
            .read(kycDraftProvider)
            .copyWith(livenessVideoR2Key: livenessVideoKey);
      }

      String? backKey = ref.read(kycDraftProvider).backR2Key;
      final currentDraft = ref.read(kycDraftProvider);
      if (backKey == null && currentDraft.backImagePath != null) {
        final bytes = currentDraft.backImageBytes;
        if (bytes == null) {
          throw const AppException(
              'Please reselect the back of your document.');
        }
        stage = 'Uploading the back of the identity document';
        backKey = uploadUrls['backKey'] as String;
        await api.uploadBytesToPresignedUrl(
          uploadUrls['backUploadUrl'] as String,
          bytes,
          contentType: 'image/jpeg',
        );
        ref.read(kycDraftProvider.notifier).state =
            ref.read(kycDraftProvider).copyWith(backR2Key: backKey);
      }

      String? addressProofKey = ref.read(kycDraftProvider).addressProofR2Key;
      final addressDraft = ref.read(kycDraftProvider);
      if (addressProofKey == null &&
          addressDraft.addressProofImagePath != null) {
        final bytes = addressDraft.addressProofBytes;
        if (bytes == null) {
          throw const AppException('Please reselect your proof of address.');
        }
        stage = 'Uploading proof of address';
        addressProofKey = uploadUrls['addressProofKey'] as String;
        await api.uploadBytesToPresignedUrl(
          uploadUrls['addressProofUploadUrl'] as String,
          bytes,
          contentType: addressDraft.addressProofContentType ?? 'image/jpeg',
        );
        ref.read(kycDraftProvider.notifier).state = ref
            .read(kycDraftProvider)
            .copyWith(addressProofR2Key: addressProofKey);
      }

      final draft = ref.read(kycDraftProvider);
      final profile = ref.read(userProfileProvider).valueOrNull;

      stage = 'Saving verification details';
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
        livenessVideoR2Key: livenessVideoKey,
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

      ref.read(kycDraftProvider.notifier).state = const KycDraft();
      refreshAllFinancialData(ref);
      if (!mounted) return;
      context.go('/kyc/pending');
    } catch (e) {
      final message = e.toString().toUpperCase();
      debugPrint('KYC submission failed at $stage (${e.runtimeType})');
      final isSchemaNotReady = message.contains('LIVENESS_VIDEO_URL') ||
          message.contains('PGRST204');
      setState(() {
        _error = message.contains('SAFIPAY_DUPLICATE_IDENTITY')
            ? 'These identity details are already linked to another account. Contact SafiPay support for a manual identity review.'
            : isSchemaNotReady
                ? 'We could not save your verification details just now. Please try again shortly.'
                : e is AppException
                    ? AppException.readable(e)
                    : stage == 'Saving verification details'
                        ? 'We could not save your verification details just now. Please try again shortly.'
                        : 'We could not complete the file upload. Please try again.';
        _isSubmitting = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final draft = ref.watch(kycDraftProvider);
    final latestStatus = ref
        .watch(latestKycProvider)
        .valueOrNull?['status']
        ?.toString()
        .toUpperCase();

    if (!_isSubmitting &&
        const {
          'PENDING',
          'IN_REVIEW',
          'UNDER_REVIEW',
          'SUBMITTED',
          'APPROVED',
          'VERIFIED'
        }.contains(latestStatus)) {
      final target = latestStatus == 'APPROVED' || latestStatus == 'VERIFIED'
          ? '/kyc/approved'
          : '/kyc/pending';
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) context.go(target);
      });
      return Scaffold(
        backgroundColor: AppColors.background,
        body:
            Center(child: CircularProgressIndicator(color: AppColors.primary)),
      );
    }

    if (_isSubmitting) {
      return Scaffold(
        backgroundColor: AppColors.background,
        body: DedicatedLightSceneBackground(
          tintColor: AppColors.softBlueSurface,
          child: Center(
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
                    AppLocalizations.tr('Your information is being securely submitted.'),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  SizedBox(height: 8),
                  Text(
                    AppLocalizations.tr('Encrypting and transferring verification files to the private compliance vault...'),
                    textAlign: TextAlign.center,
                    style:
                        TextStyle(fontSize: 13, color: AppColors.textSecondary),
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
        title: Text(AppLocalizations.tr('Review Information')),
      ),
      body: DedicatedLightSceneBackground(
        tintColor: AppColors.softBlueSurface,
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  AppLocalizations.tr('Confirm Your Details'),
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 6),
                Text(
                  AppLocalizations.tr('Please review each section carefully before submitting.'),
                  style:
                      TextStyle(fontSize: 13, color: AppColors.textSecondary),
                ),
                const SizedBox(height: 18),
                if (_error != null) ...[
                  SafiErrorBanner(message: _error!),
                  const SizedBox(height: 16),
                ],
                _ReviewSection(
                  title: AppLocalizations.tr('Personal Identity & Financial Profile'),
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
                  title: AppLocalizations.tr('Identity Document'),
                  onEdit: () => context.go('/kyc/document-selection'),
                  rows: {
                    'Type': draft.documentType.replaceAll('_', ' '),
                    'Issuing Country': draft.issuingCountry,
                    'Number': draft.documentNumber,
                    'Issue Date': draft.idIssueDate,
                    'Expiry Date': draft.idExpiryDate.isEmpty
                        ? 'No expiry date'
                        : draft.idExpiryDate,
                    'Front Scan':
                        draft.frontImagePath != null ? 'Ready' : 'Missing',
                    if (draft.documentType != 'AFGHAN_PASSPORT')
                      'Back Scan':
                          draft.backImagePath != null ? 'Ready' : 'Missing',
                    'Selfie':
                        draft.selfieImagePath != null ? 'Ready' : 'Missing',
                    'Guided Liveness Video':
                        draft.livenessVideoBytes != null ? 'Ready' : 'Missing',
                  },
                ),
                const SizedBox(height: 14),
                _ReviewSection(
                  title: AppLocalizations.tr('Residential Address'),
                  onEdit: () => context.go('/kyc/address'),
                  rows: {
                    'Country': draft.countryOfResidence,
                    'Street': draft.streetAddress,
                    'City': draft.city,
                    if (draft.postalCode.isNotEmpty)
                      'Postal Code': draft.postalCode,
                    'Address Proof': draft.addressProofImagePath != null
                        ? 'Attached'
                        : 'Optional',
                  },
                ),
                const SizedBox(height: 28),
                SafiClayButton(
                  label: AppLocalizations.tr('Encrypt & Submit Verification'),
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
              Text(title,
                  style: const TextStyle(
                      fontWeight: FontWeight.w800, fontSize: 15)),
              TextButton(
                onPressed: onEdit,
                child: Text(
                  AppLocalizations.tr('Edit'),
                  style: TextStyle(
                      color: AppColors.primary, fontWeight: FontWeight.w700),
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
                  Text(AppLocalizations.tr(e.key),
                      style: TextStyle(
                          fontSize: 13, color: AppColors.textSecondary)),
                  Flexible(
                    child: Text(
                      e.value.isEmpty ? '-' : e.value,
                      textAlign: TextAlign.end,
                      style: const TextStyle(
                          fontSize: 13, fontWeight: FontWeight.w700),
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
