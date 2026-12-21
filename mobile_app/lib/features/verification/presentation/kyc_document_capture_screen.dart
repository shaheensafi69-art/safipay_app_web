// ==============================================================================
// SCREENS 17, 18 & 19: DOCUMENT FRONT, BACK & PASSPORT CAPTURE
// File: lib/features/verification/presentation/kyc_document_capture_screen.dart
// ==============================================================================

import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import '../../../app/theme/app_theme.dart';
import '../../../shared/services/app_providers.dart';
import '../../../shared/widgets/safipay_components.dart';
import '../../../shared/widgets/safipay_illustrations.dart';

import '../../../app/localization/app_localizations.dart';
class KycDocumentCaptureScreen extends ConsumerStatefulWidget {
  final String mode; // 'front', 'back', 'passport'

  const KycDocumentCaptureScreen({super.key, required this.mode});

  @override
  ConsumerState<KycDocumentCaptureScreen> createState() =>
      _KycDocumentCaptureScreenState();
}

class _KycDocumentCaptureScreenState
    extends ConsumerState<KycDocumentCaptureScreen> {
  final _picker = ImagePicker();
  String? _error;

  bool get _isBack => widget.mode == 'back';
  bool get _isPassport => widget.mode == 'passport';

  Future<void> _capture(ImageSource source) async {
    try {
      final picked = await _picker.pickImage(source: source, imageQuality: 85);
      if (picked == null) return;

      final draft = ref.read(kycDraftProvider);
      if (_isBack) {
        ref.read(kycDraftProvider.notifier).state = draft.copyWith(
            backImagePath: picked.path,
            backImageBytes: await picked.readAsBytes(),
            clearBackR2Key: true);
      } else {
        ref.read(kycDraftProvider.notifier).state = draft.copyWith(
            frontImagePath: picked.path,
            frontImageBytes: await picked.readAsBytes(),
            clearFrontR2Key: true);
      }
      setState(() => _error = null);
    } catch (e) {
      setState(() => _error = 'Camera or file permission error: $e');
    }
  }

  void _continue() {
    final draft = ref.read(kycDraftProvider);
    final path = _isBack ? draft.backImagePath : draft.frontImagePath;
    if (path == null || path.isEmpty) {
      setState(() => _error = 'Please capture or upload a clear photo first.');
      return;
    }

    if (!_isBack && !_isPassport) {
      context.go('/kyc/document-back');
    } else {
      context.go('/kyc/selfie');
    }
  }

  @override
  Widget build(BuildContext context) {
    final draft = ref.watch(kycDraftProvider);
    final imagePath = _isBack ? draft.backImagePath : draft.frontImagePath;

    final title = _isPassport
        ? 'Scan Passport Page'
        : (_isBack ? 'Document Back Side' : 'Document Front Side');
    final subtitle = _isPassport
        ? 'Align your passport bio-data photo page cleanly inside the frame with zero glare.'
        : (_isBack
            ? 'Capture the reverse side of your document so all barcodes and text are legible.'
            : 'Capture the front side of your document inside the guided frame.');

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () {
            if (_isBack) {
              context.go('/kyc/document-front?mode=front');
            } else {
              context.go('/kyc/document-selection');
            }
          },
        ),
        title: Text(title),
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
                  value: 0.60,
                  minHeight: 6,
                  backgroundColor: AppColors.border,
                  color: AppColors.primary,
                  borderRadius: BorderRadius.all(Radius.circular(4)),
                ),
                const SizedBox(height: 20),
                Center(
                  child: SafiIllustration(
                    type: SafiIllustrationType.passportScan,
                    size: 112,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontSize: 22, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 8),
                Text(
                  subtitle,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      fontSize: 13, color: AppColors.textSecondary),
                ),
                const SizedBox(height: 20),

                if (_error != null) ...[
                  SafiErrorBanner(message: _error!),
                  const SizedBox(height: 16),
                ],

                // Document Outline & Preview Box
                Container(
                  height: 210,
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
                    border: Border.all(
                      color: imagePath != null
                          ? AppColors.success
                          : AppColors.primary,
                      width: 1.8,
                    ),
                    boxShadow: AppShadows.softCard,
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: imagePath != null
                      ? (kIsWeb
                          ? Image.network(imagePath,
                              fit: BoxFit.cover, width: double.infinity)
                          : Image.file(File(imagePath),
                              fit: BoxFit.cover, width: double.infinity))
                      : Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.crop_free_rounded,
                              size: 48,
                              color: AppColors.primary,
                            ),
                            const SizedBox(height: 10),
                            Text(
                              _isPassport
                                  ? 'Passport Bio-Data Frame'
                                  : (_isBack
                                      ? 'Document Back Frame'
                                      : 'Document Front Frame'),
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                ),
                const SizedBox(height: 18),

                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _capture(ImageSource.camera),
                        icon: const Icon(Icons.camera_alt_outlined, size: 19),
                        label: Text(AppLocalizations.tr(
                            imagePath == null ? 'Use Camera' : 'Retake')),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _capture(ImageSource.gallery),
                        icon:
                            const Icon(Icons.photo_library_outlined, size: 19),
                        label: Text(AppLocalizations.tr('Upload Photo')),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),

                ElevatedButton(
                  onPressed: _continue,
                  child: Text(AppLocalizations.tr('Continue')),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
