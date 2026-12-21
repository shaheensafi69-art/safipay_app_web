import 'dart:async';
import 'dart:math';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:go_router/go_router.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';

import '../../../app/theme/app_theme.dart';
import '../../../shared/services/app_providers.dart';
import '../../../shared/widgets/safipay_components.dart';

import '../../../app/localization/app_localizations.dart';
enum _LivenessChallenge { turnLeft, turnRight, blink, nod }

extension on _LivenessChallenge {
  String get instruction => AppLocalizations.tr(switch (this) {
        _LivenessChallenge.turnLeft => 'Slowly turn your head to the left.',
        _LivenessChallenge.turnRight => 'Slowly turn your head to the right.',
        _LivenessChallenge.blink => 'Blink once, then look back at the camera.',
        _LivenessChallenge.nod =>
          'Gently nod your head down and return to center.',
      });
}

class KycSelfieScreen extends ConsumerStatefulWidget {
  const KycSelfieScreen({super.key});

  @override
  ConsumerState<KycSelfieScreen> createState() => _KycSelfieScreenState();
}

class _KycSelfieScreenState extends ConsumerState<KycSelfieScreen>
    with SingleTickerProviderStateMixin {
  static const _challengePool = <_LivenessChallenge>[
    _LivenessChallenge.turnLeft,
    _LivenessChallenge.turnRight,
    _LivenessChallenge.blink,
    _LivenessChallenge.nod,
  ];
  final _tts = FlutterTts();
  final _detector = FaceDetector(
    options: FaceDetectorOptions(
      enableClassification: true,
      enableTracking: true,
      performanceMode: FaceDetectorMode.fast,
      minFaceSize: 0.18,
    ),
  );
  final _random = Random.secure();
  late final AnimationController _guidePulse;
  CameraController? _camera;
  List<_LivenessChallenge> _challengeOrder = const [];
  bool _preparing = false;
  bool _recording = false;
  bool _complete = false;
  bool _processingFrame = false;
  bool _challengeMoved = false;
  bool _eyesClosed = false;
  bool _baselineReady = false;
  int _neutralFrames = 0;
  int _actionFrames = 0;
  int _returnFrames = 0;
  String? _prompt;
  String? _error;
  int _promptIndex = 0;
  String _faceStatus = 'Position one face inside the oval';
  Timer? _challengeTimer;

  @override
  void initState() {
    super.initState();
    _guidePulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
      lowerBound: 0.25,
      upperBound: 0.75,
    )..repeat(reverse: true);
    _tts.setLanguage('en-US');
    _tts.setSpeechRate(0.44);
    _tts.awaitSpeakCompletion(true);
  }

  Future<void> _recordGuidedVideo() async {
    if (_preparing || _recording) return;
    _challengeCompleter = Completer<void>();
    setState(() {
      _preparing = true;
      _complete = false;
      _error = null;
      _faceStatus = 'Position one face inside the oval';
      _challengeOrder = [..._challengePool]..shuffle(_random);
      _challengeOrder = _challengeOrder.take(3).toList();
      _promptIndex = 0;
      _neutralFrames = 0;
      _baselineReady = false;
      _challengeSeconds = 0;
    });
    final previousCamera = _camera;
    _camera = null;
    await previousCamera?.dispose();
    CameraController? camera;
    try {
      if (kIsWeb) {
        throw UnsupportedError(
          'Live face movement checks are available in the SafiPay mobile app.',
        );
      }
      final cameras = await availableCameras();
      final front =
          cameras.where((c) => c.lensDirection == CameraLensDirection.front);
      if (front.isEmpty) throw Exception('Front camera unavailable');
      camera = CameraController(
        front.first,
        ResolutionPreset.medium,
        enableAudio: false,
        imageFormatGroup: defaultTargetPlatform == TargetPlatform.android
            ? ImageFormatGroup.nv21
            : ImageFormatGroup.bgra8888,
      );
      await camera.initialize();
      if (!mounted) {
        await camera.dispose();
        return;
      }
      setState(() {
        _camera = camera;
        _preparing = false;
        _prompt = 'Center your face and look at the camera';
      });
      await camera.startImageStream(_processCameraImage);
      setState(() {
        _recording = true;
        _prompt = 'Look straight at the camera';
        _faceStatus = 'Hold still while we find your face';
      });
      _challengeTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted || !_recording) return;
        _challengeSeconds++;
        if (_challengeSeconds >= 15) {
          _challengeTimer?.cancel();
          unawaited(_failChallenge(camera!));
        }
      });
      await _tts.speak('Look straight at the camera and hold still.');
      // Capture the review clip only after every random movement was observed
      // from live camera frames. A timed delay never advances an action.
      await _waitUntilChallengesComplete();
      if (!mounted || _promptIndex < _challengeOrder.length || _error != null) {
        return;
      }
      await camera.stopImageStream();
      _challengeTimer?.cancel();
      await camera.startVideoRecording();
      setState(() {
        _recording = true;
        _faceStatus = 'Repeat the randomized movements for review';
        _promptIndex = 0;
      });
      for (var index = 0; index < _challengeOrder.length; index++) {
        if (!mounted) return;
        setState(() {
          _promptIndex = index;
          _prompt = _challengeOrder[index].instruction;
        });
        await _tts.speak(_challengeOrder[index].instruction);
        await Future<void>.delayed(const Duration(milliseconds: 900));
      }
      final video = await camera.stopVideoRecording();
      final selfie = await camera.takePicture();
      final videoBytes = await video.readAsBytes();
      final selfieBytes = await selfie.readAsBytes();
      if (videoBytes.length > 20 * 1024 * 1024) {
        throw Exception('Liveness video exceeds maximum size');
      }
      final mime = video.name.toLowerCase().endsWith('.webm')
          ? 'video/webm'
          : 'video/mp4';
      final draft = ref.read(kycDraftProvider);
      ref.read(kycDraftProvider.notifier).state = draft.copyWith(
        selfieImagePath: selfie.path,
        selfieImageBytes: selfieBytes,
        livenessVideoPath: video.path,
        livenessVideoBytes: videoBytes,
        livenessVideoContentType: mime,
        clearSelfieR2Key: true,
        clearLivenessVideoR2Key: true,
      );
      if (mounted) {
        setState(() {
          _recording = false;
          _prompt = null;
          _complete = true;
          _faceStatus = 'Motion checks complete';
        });
      }
    } catch (_) {
      if (camera?.value.isRecordingVideo == true) {
        try {
          await camera!.stopVideoRecording();
        } catch (_) {}
      }
      if (mounted) {
        setState(() {
          _error =
              'Face check stopped. Keep one face in the guide, then try again.';
          _recording = false;
          _preparing = false;
          _prompt = null;
        });
      }
    } finally {
      _challengeTimer?.cancel();
      if (mounted) setState(() => _preparing = false);
    }
  }

  int _challengeSeconds = 0;
  Completer<void> _challengeCompleter = Completer<void>();

  Future<void> _waitUntilChallengesComplete() async {
    if (_challengeCompleter.isCompleted) return;
    await _challengeCompleter.future;
  }

  Future<void> _failChallenge(CameraController camera) async {
    if (!mounted || _challengeCompleter.isCompleted) return;
    try {
      if (camera.value.isStreamingImages) await camera.stopImageStream();
    } catch (_) {}
    if (mounted) {
      setState(() {
        _recording = false;
        _preparing = false;
        _error = AppLocalizations.tr(
            'Movement not detected. Please try the selfie check again.');
      });
    }
    _challengeCompleter.complete();
  }

  Future<void> _speakCurrentChallenge() async {
    if (_promptIndex >= _challengeOrder.length || !mounted) return;
    final challenge = _challengeOrder[_promptIndex];
    setState(() {
      _prompt = challenge.instruction;
      _faceStatus =
          AppLocalizations.tr('Complete the movement, then return to center');
      _challengeMoved = false;
      _eyesClosed = false;
      _actionFrames = 0;
      _returnFrames = 0;
      _neutralFrames = 0;
      _challengeSeconds = 0;
      _recording = true;
    });
    await _tts.speak(challenge.instruction);
  }

  Future<void> _processCameraImage(CameraImage image) async {
    if (_processingFrame || !mounted || _challengeCompleter.isCompleted) return;
    _processingFrame = true;
    try {
      final camera = _camera;
      if (camera == null || image.planes.isEmpty) return;
      final rotation = InputImageRotationValue.fromRawValue(
        camera.description.sensorOrientation,
      );
      final format = defaultTargetPlatform == TargetPlatform.android
          ? InputImageFormat.nv21
          : InputImageFormat.bgra8888;
      final plane = image.planes.first;
      final input = InputImage.fromBytes(
        bytes: plane.bytes,
        metadata: InputImageMetadata(
          size: Size(image.width.toDouble(), image.height.toDouble()),
          rotation: rotation ?? InputImageRotation.rotation0deg,
          format: format,
          bytesPerRow: plane.bytesPerRow,
        ),
      );
      final faces = await _detector.processImage(input);
      if (!mounted) return;
      if (faces.length != 1) {
        _neutralFrames = 0;
        if (_faceStatus != 'Keep exactly one face in the oval') {
          setState(() => _faceStatus = 'Keep exactly one face in the oval');
        }
        return;
      }
      final face = faces.single;
      final box = face.boundingBox;
      final centerX = box.center.dx / image.width;
      final centerY = box.center.dy / image.height;
      final widthRatio = box.width / image.width;
      final centered = centerX > 0.25 &&
          centerX < 0.75 &&
          centerY > 0.20 &&
          centerY < 0.80 &&
          widthRatio > 0.12 &&
          widthRatio < 0.62;
      if (!centered) {
        _neutralFrames = 0;
        if (_faceStatus != 'Move closer and center your face') {
          setState(() => _faceStatus = 'Move closer and center your face');
        }
        return;
      }
      if (_promptIndex >= _challengeOrder.length) return;
      _neutralFrames++;
      final challenge = _challengeOrder[_promptIndex];
      final yaw = face.headEulerAngleY ?? 0;
      final pitch = face.headEulerAngleX ?? 0;
      final bothOpen = (face.leftEyeOpenProbability ?? 1) > 0.68 &&
          (face.rightEyeOpenProbability ?? 1) > 0.68;
      final bothClosed = (face.leftEyeOpenProbability ?? 1) < 0.30 &&
          (face.rightEyeOpenProbability ?? 1) < 0.30;

      if (!_baselineReady) {
        if (yaw.abs() < 10 && pitch.abs() < 12 && bothOpen) {
          _neutralFrames++;
        } else {
          _neutralFrames = 0;
        }
        if (_neutralFrames >= 5) {
          _baselineReady = true;
          unawaited(_speakCurrentChallenge());
        }
        return;
      }

      switch (challenge) {
        case _LivenessChallenge.turnLeft:
          _updatePoseChallenge(yaw > 18, yaw.abs() < 10);
        case _LivenessChallenge.turnRight:
          _updatePoseChallenge(yaw < -18, yaw.abs() < 10);
        case _LivenessChallenge.nod:
          _updatePoseChallenge(pitch.abs() > 18, pitch.abs() < 10);
        case _LivenessChallenge.blink:
          if (bothClosed) _eyesClosed = true;
          if (_eyesClosed && bothOpen) _completeCurrentChallenge();
      }
    } catch (_) {
      if (mounted && _faceStatus != 'Camera sensor unavailable · retry') {
        setState(() => _faceStatus = 'Camera sensor unavailable · retry');
      }
    } finally {
      _processingFrame = false;
    }
  }

  void _updatePoseChallenge(bool targetPose, bool returnedToCenter) {
    if (!_challengeMoved) {
      _actionFrames = targetPose ? _actionFrames + 1 : 0;
      if (_actionFrames >= 3) {
        _challengeMoved = true;
        _returnFrames = 0;
      }
      return;
    }
    _returnFrames = returnedToCenter ? _returnFrames + 1 : 0;
    if (_returnFrames >= 3) _completeCurrentChallenge();
  }

  void _completeCurrentChallenge() {
    if (!mounted || _challengeCompleter.isCompleted) return;
    _promptIndex++;
    if (_promptIndex >= _challengeOrder.length) {
      _challengeTimer?.cancel();
      _challengeCompleter.complete();
      return;
    }
    unawaited(_speakCurrentChallenge());
  }

  @override
  void dispose() {
    _guidePulse.dispose();
    _challengeTimer?.cancel();
    unawaited(_tts.stop());
    unawaited(_detector.close());
    unawaited(_camera?.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cameraReady = _camera?.value.isInitialized == true;
    if (cameraReady) {
      return Scaffold(
        backgroundColor: const Color(0xFF061B20),
        body: _buildLiveCamera(context),
      );
    }
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: IconButton(
          onPressed: () => context.go('/kyc/document-selection'),
          icon: const Icon(Icons.arrow_back_rounded),
        ),
        title: Text(AppLocalizations.tr('Selfie verification')),
      ),
      body: _buildReadyScreen(context),
    );
  }

  Widget _buildReadyScreen(BuildContext context) {
    return SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                LinearProgressIndicator(
                  value: 0.75,
                  minHeight: 5,
                  backgroundColor: AppColors.border,
                  color: AppColors.primary,
                  borderRadius: BorderRadius.all(Radius.circular(8)),
                ),
                const SizedBox(height: 32),
                Expanded(
                  child: Center(
                    child: Container(
                      width: 250,
                      height: 310,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [Color(0xFFE7F3EF), Color(0xFFD8E9E5)],
                        ),
                        borderRadius: BorderRadius.circular(120),
                        border: Border.all(color: Colors.white, width: 7),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.primary.withValues(alpha: 0.14),
                            blurRadius: 40,
                            spreadRadius: 4,
                          ),
                        ],
                      ),
                      child: Icon(
                        _complete ? Icons.check_rounded : Icons.face_6_rounded,
                        size: 96,
                        color:
                            _complete ? AppColors.success : AppColors.primary,
                      ),
                    ),
                  ),
                ),
                Text(
                  _complete
                      ? 'Selfie video captured'
                      : 'Get ready for your selfie',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontSize: 24, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 10),
                Text(
                  _complete
                      ? 'Your video is saved for SafiPay review. You can retake it if anything obscured your face.'
                      : 'We’ll open your front camera and record a short guided video. Keep your face centered and follow the spoken directions.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14,
                    color: AppColors.textSecondary,
                    height: 1.5,
                  ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 16),
                  SafiErrorBanner(message: _error!),
                ],
                const SizedBox(height: 22),
                SafiClayButton(
                  label: _preparing
                      ? 'Opening front camera…'
                      : (_complete ? 'Retake video' : 'I’m Ready'),
                  icon: _preparing
                      ? Icons.hourglass_top_rounded
                      : (_complete
                          ? Icons.replay_rounded
                          : Icons.arrow_forward_rounded),
                  isLoading: _preparing,
                  onPressed:
                      _preparing || _recording ? null : _recordGuidedVideo,
                ),
                if (_complete) ...[
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: () => context.go('/kyc/address'),
                    icon: const Icon(Icons.arrow_forward_rounded),
                    label: Text(AppLocalizations.tr('Continue')),
                  ),
                ],
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.lock_outline_rounded,
                        size: 16, color: AppColors.primary),
                    SizedBox(width: 7),
                    Text(
                      AppLocalizations.tr('Video only · No microphone recording'),
                      style: TextStyle(
                          fontSize: 12, color: AppColors.textSecondary),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLiveCamera(BuildContext context) {
    final camera = _camera!;
    return Stack(
      fit: StackFit.expand,
      children: [
        Positioned.fill(child: CameraPreview(camera)),
        AnimatedBuilder(
          animation: _guidePulse,
          builder: (context, child) => CustomPaint(
            painter: _FaceGuidePainter(
                pulse: _guidePulse.value, complete: _complete),
          ),
        ),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 0),
              child: Row(
                children: [
                  _CameraControlButton(
                    icon: Icons.close_rounded,
                    label: AppLocalizations.tr('Close camera'),
                    onPressed: () async {
                      if (camera.value.isRecordingVideo) {
                        try {
                          await camera.stopVideoRecording();
                        } catch (_) {}
                      }
                      if (!mounted) return;
                      setState(() {
                        _camera = null;
                        _recording = false;
                        _prompt = null;
                      });
                      await camera.dispose();
                      if (context.mounted) {
                        context.go('/kyc/document-selection');
                      }
                    },
                  ),
                  const Spacer(),
                  Column(
                    children: [
                      Text(
                        AppLocalizations.tr('SELFIE CHECK'),
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.6),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _recording
                            ? '${AppLocalizations.tr('Motion check')} · ${_promptIndex + 1} ${AppLocalizations.tr('of')} ${_challengeOrder.length}'
                            : AppLocalizations.tr('Camera ready'),
                        style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.82),
                            fontSize: 12),
                      ),
                    ],
                  ),
                  const Spacer(),
                  _CameraControlButton(
                    icon: Icons.help_outline_rounded,
                    label: AppLocalizations.tr('Camera help'),
                    onPressed: () => showModalBottomSheet<void>(
                      context: context,
                      backgroundColor: Colors.transparent,
                      builder: (context) => Container(
                        padding: const EdgeInsets.fromLTRB(24, 18, 24, 32),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(28)),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(AppLocalizations.tr('For a clear selfie'),
                                style: TextStyle(
                                    fontSize: 19, fontWeight: FontWeight.w800)),
                            SizedBox(height: 12),
                            Text(
                                AppLocalizations.tr('Face a steady light source. Keep your full face inside the oval, remove sunglasses, and hold your phone at eye level.')),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: Container(
            padding: const EdgeInsets.fromLTRB(26, 76, 26, 28),
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.transparent,
                  Color(0xD9061B20),
                  Color(0xF2061B20)
                ],
              ),
            ),
            child: SafeArea(
              top: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_recording) ...[
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List.generate(_challengeOrder.length, (index) {
                        final active = index == _promptIndex;
                        final done = index < _promptIndex;
                        return AnimatedContainer(
                          duration: const Duration(milliseconds: 220),
                          width: active ? 26 : 7,
                          height: 7,
                          margin: const EdgeInsets.symmetric(horizontal: 3),
                          decoration: BoxDecoration(
                            color: active || done
                                ? const Color(0xFF7BD9E8)
                                : Colors.white38,
                            borderRadius: BorderRadius.circular(8),
                          ),
                        );
                      }),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      _prompt ?? 'Keep your face inside the oval',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      AppLocalizations.tr('Keep your eyes on the camera'),
                      style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.78),
                          fontSize: 13),
                    ),
                  ] else ...[
                    Text(
                      AppLocalizations.tr('Center your face inside the oval'),
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _complete
                          ? 'Movement checks passed · review video saved'
                          : _faceStatus,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.78),
                          fontSize: 13),
                    ),
                    if (_complete) ...[
                      const SizedBox(height: 18),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: _recordGuidedVideo,
                              style: OutlinedButton.styleFrom(
                                  foregroundColor: Colors.white,
                                  side:
                                      const BorderSide(color: Colors.white70)),
                              child: Text(AppLocalizations.tr('Retake')),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: FilledButton(
                              onPressed: () => context.go('/kyc/address'),
                              child: Text(AppLocalizations.tr('Continue')),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ],
              ),
            ),
          ),
        ),
        if (_preparing)
          const ColoredBox(
            color: Color(0x99061B20),
            child: Center(
                child: CircularProgressIndicator(color: Color(0xFF7BD9E8))),
          ),
        if (_error != null)
          Positioned(
            left: 20,
            right: 20,
            bottom: 190,
            child: Material(
              color: const Color(0xFF7A252A),
              borderRadius: BorderRadius.circular(16),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    const Icon(Icons.error_outline_rounded,
                        color: Colors.white),
                    const SizedBox(width: 10),
                    Expanded(
                        child: Text(_error!,
                            style: const TextStyle(color: Colors.white))),
                    IconButton(
                      tooltip: AppLocalizations.tr('Retry camera'),
                      onPressed: _recordGuidedVideo,
                      icon:
                          const Icon(Icons.replay_rounded, color: Colors.white),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _CameraControlButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onPressed;

  const _CameraControlButton({
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: Material(
        color: Colors.black.withValues(alpha: 0.34),
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onPressed,
          child: SizedBox(
            width: 46,
            height: 46,
            child: Icon(icon, color: Colors.white, size: 22),
          ),
        ),
      ),
    );
  }
}

class _FaceGuidePainter extends CustomPainter {
  final double pulse;
  final bool complete;

  const _FaceGuidePainter({required this.pulse, required this.complete});

  @override
  void paint(Canvas canvas, Size size) {
    final oval = Rect.fromCenter(
      center: Offset(size.width / 2, size.height * 0.45),
      width: size.width * 0.70,
      height: size.height * 0.40,
    );
    final scrim = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size)
      ..addOval(oval);
    canvas.drawPath(
      scrim,
      Paint()..color = const Color(0xFF062C27).withValues(alpha: 0.38),
    );
    final color = complete ? const Color(0xFF43D6A4) : Colors.white;
    canvas.drawOval(
      oval.inflate(2),
      Paint()
        ..color = color.withValues(alpha: 0.24 + pulse * 0.2)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 8
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
    );
    canvas.drawOval(
      oval,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2,
    );

    // Soft horizontal alignment marks make it easier to center the eyes.
    final eyeLineY = oval.top + oval.height * 0.39;
    final guidePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.58)
      ..strokeWidth = 1.2;
    final leftX = oval.left + oval.width * 0.12;
    final rightX = oval.right - oval.width * 0.12;
    canvas.drawLine(
        Offset(leftX, eyeLineY), Offset(rightX, eyeLineY), guidePaint);
    for (final x in [leftX, rightX]) {
      canvas.drawCircle(
          Offset(x, eyeLineY), 2.1, Paint()..color = Colors.white);
    }
  }

  @override
  bool shouldRepaint(covariant _FaceGuidePainter oldDelegate) =>
      oldDelegate.pulse != pulse || oldDelegate.complete != complete;
}
