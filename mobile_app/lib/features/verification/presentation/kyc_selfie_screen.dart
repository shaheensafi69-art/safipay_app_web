// ==============================================================================
// SCREEN 20: SELFIE VERIFICATION
// File: lib/features/verification/presentation/kyc_selfie_screen.dart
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

class KycSelfieScreen extends ConsumerStatefulWidget {
  const KycSelfieScreen({super.key});

  @override
  ConsumerState<KycSelfieScreen> createState() => _KycSelfieScreenState();
}

class _KycSelfieScreenState extends ConsumerState<KycSelfieScreen> {
  final _picker = ImagePicker();
  String? _error;

  Future<void> _takeSelfie() async {
    try {
      final picked = await _picker.pickImage(
        source: ImageSource.camera,
        preferredCameraDevice: CameraDevice.front,
        imageQuality: 85,
      );
      if (picked == null) return;

      final draft = ref.read(kycDraftProvider);
      ref.read(kycDraftProvider.notifier).state =
          draft.copyWith(selfieImagePath: picked.path);
      setState(() => _error = null);
    } catch (e) {
      setState(() => _error = 'Camera access error: $e');
    }
  }

  void _continue() {
    final path = ref.read(kycDraftProvider).selfieImagePath;
    if (path == null || path.isEmpty) {
      setState(() => _error = 'Please take a live selfie to continue.');
      return;
    }
    context.go('/kyc/address');
  }

  @override
  Widget build(BuildContext context) {
    final selfiePath = ref.watch(kycDraftProvider).selfieImagePath;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => context.go('/kyc/document-selection'),
        ),
        title: const Text('Selfie Verification'),
      ),
      body: DedicatedLightSceneBackground(
        tintColor: AppColors.softMintSurface,
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const LinearProgressIndicator(
                  value: 0.75,
                  minHeight: 6,
                  backgroundColor: AppColors.border,
                  color: AppColors.primary,
                  borderRadius: BorderRadius.all(Radius.circular(4)),
                ),
                const SizedBox(height: 24),
                const Text(
                  'Live Selfie Verification',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Center your face in good lighting without glasses, masks, or hats.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
                ),
                const SizedBox(height: 24),

                if (_error != null) ...[
                  SafiErrorBanner(message: _error!),
                  const SizedBox(height: 16),
                ],

                Center(
                  child: GestureDetector(
                    onTap: _takeSelfie,
                    child: Container(
                      width: 210,
                      height: 210,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppColors.surface,
                        border: Border.all(
                          color: selfiePath != null ? AppColors.success : AppColors.primary,
                          width: 3,
                        ),
                        boxShadow: AppShadows.softCard,
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: selfiePath != null
                          ? (kIsWeb
                              ? Image.network(selfiePath, fit: BoxFit.cover)
                              : Image.file(File(selfiePath), fit: BoxFit.cover))
                          : const Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.face_retouching_natural_outlined,
                                  size: 56,
                                  color: AppColors.primary,
                                ),
                                SizedBox(height: 10),
                                Text(
                                  'Tap to Open Camera',
                                  style: TextStyle(
                                    color: AppColors.primary,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                    ),
                  ),
                ),
                const SizedBox(height: 24),

                const SafiCardContainer(
                  padding: EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Lighting & Visibility Tips',
                        style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                      ),
                      SizedBox(height: 8),
                      Text(
                        '• Face a bright natural light source\n• Keep your full face visible inside the circle\n• Hold steady for a sharp image for compliance review',
                        style: TextStyle(fontSize: 12, color: AppColors.textSecondary, height: 1.5),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                if (selfiePath != null) ...[
                  OutlinedButton.icon(
                    onPressed: _takeSelfie,
                    icon: const Icon(Icons.refresh_rounded),
                    label: const Text('Retake Selfie'),
                  ),
                  const SizedBox(height: 12),
                ],

                ElevatedButton(
                  onPressed: _continue,
                  child: const Text('Continue to Address'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
