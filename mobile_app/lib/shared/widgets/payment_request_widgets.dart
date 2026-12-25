import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/localization/app_localizations.dart';
import '../../app/theme/app_theme.dart';
import '../../core/api/supabase_service.dart';
import '../../core/errors/app_exception.dart';
import '../../core/utils/formatters.dart';
import '../models/models.dart';
import '../services/app_providers.dart';
import 'safipay_components.dart';
import 'app_back_navigation_scope.dart';

/// Telegram-style particle dust disintegration wrapper for declining payment requests.
class TelegramDustDisintegration extends StatefulWidget {
  final Widget child;
  final bool disintegrating;
  final VoidCallback onDisintegrated;

  const TelegramDustDisintegration({
    super.key,
    required this.child,
    required this.disintegrating,
    required this.onDisintegrated,
  });

  @override
  State<TelegramDustDisintegration> createState() =>
      _TelegramDustDisintegrationState();
}

class _TelegramDustDisintegrationState extends State<TelegramDustDisintegration>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final List<_DustParticle> _particles;
  bool _completed = false;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 680),
    )..addStatusListener((status) {
        if (status == AnimationStatus.completed && !_completed) {
          _completed = true;
          widget.onDisintegrated();
        }
      });

    final rng = math.Random(42);
    _particles = List.generate(110, (i) {
      return _DustParticle(
        nx: rng.nextDouble(),
        ny: rng.nextDouble(),
        vx: (rng.nextDouble() - 0.35) * 120,
        vy: -25 - rng.nextDouble() * 90,
        size: 2.0 + rng.nextDouble() * 3.4,
        delay: rng.nextDouble() * 0.25,
        colorTone: i % 3,
      );
    });
  }

  @override
  void didUpdateWidget(covariant TelegramDustDisintegration oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.disintegrating && !oldWidget.disintegrating) {
      _ctrl.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.disintegrating) return widget.child;
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (context, child) {
        final t = Curves.easeOutCubic.transform(_ctrl.value);
        final opacity = (1.0 - t * 1.25).clamp(0.0, 1.0);
        final scale = 1.0 - t * 0.06;
        return Stack(
          clipBehavior: Clip.none,
          children: [
            Opacity(
              opacity: opacity,
              child: Transform.scale(
                scale: scale,
                child: child,
              ),
            ),
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: _DustPainter(
                    progress: _ctrl.value,
                    particles: _particles,
                  ),
                ),
              ),
            ),
          ],
        );
      },
      child: widget.child,
    );
  }
}

class _DustParticle {
  final double nx;
  final double ny;
  final double vx;
  final double vy;
  final double size;
  final double delay;
  final int colorTone;

  const _DustParticle({
    required this.nx,
    required this.ny,
    required this.vx,
    required this.vy,
    required this.size,
    required this.delay,
    required this.colorTone,
  });
}

class _DustPainter extends CustomPainter {
  final double progress;
  final List<_DustParticle> particles;

  const _DustPainter({required this.progress, required this.particles});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..style = PaintingStyle.fill;
    for (final p in particles) {
      final localT = ((progress - p.delay) / (1.0 - p.delay)).clamp(0.0, 1.0);
      if (localT <= 0) continue;
      final alpha = (1.0 - localT).clamp(0.0, 1.0);
      final x = p.nx * size.width + p.vx * localT;
      final y = p.ny * size.height + p.vy * localT + 18 * localT * localT;

      final baseColor = p.colorTone == 0
          ? AppColors.primary
          : (p.colorTone == 1 ? AppColors.error : Colors.grey.shade400);
      paint.color = baseColor.withValues(alpha: alpha * 0.85);
      canvas.drawCircle(
        Offset(x, y),
        p.size * (1.0 - localT * 0.55),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _DustPainter oldDelegate) =>
      oldDelegate.progress != progress;
}

/// Reusable Payment Requests section for Home Screen and Family & Friends (Contacts) Screen.
class PaymentRequestsSection extends ConsumerStatefulWidget {
  final bool compactHomeMode;

  const PaymentRequestsSection({
    super.key,
    this.compactHomeMode = false,
  });

  @override
  ConsumerState<PaymentRequestsSection> createState() =>
      _PaymentRequestsSectionState();
}

class _PaymentRequestsSectionState
    extends ConsumerState<PaymentRequestsSection> {
  final Set<String> _decliningIds = {};
  final Set<String> _hiddenIds = {};

  String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return 'SP';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  Future<void> _declineWithDust(PaymentRequestModel req) async {
    if (_decliningIds.contains(req.id)) return;
    setState(() => _decliningIds.add(req.id));
    try {
      await ref
          .read(supabaseServiceProvider)
          .updatePaymentRequestStatus(req.id, 'DECLINED');
    } catch (e) {
      if (mounted) {
        setState(() => _decliningIds.remove(req.id));
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.error,
            content: Text(AppException.readable(e)),
          ),
        );
      }
    }
  }

  Future<void> _openPayConfirmation(PaymentRequestModel req) async {
    final paid = await Navigator.of(context, rootNavigator: true).push<bool>(
      MaterialPageRoute(
        builder: (_) => PaymentRequestConfirmScreen(request: req),
      ),
    );
    if (paid == true && mounted) {
      refreshAllFinancialData(ref);
      ref.invalidate(paymentRequestsProvider);
    }
  }

  @override
  Widget build(BuildContext context) {
    final reqAsync = ref.watch(paymentRequestsProvider);
    final currentUserId = SupabaseService().currentUser?.id;

    return reqAsync.when(
      loading: () => const SizedBox.shrink(),
      error: (_, __) => const SizedBox.shrink(),
      data: (all) {
        final visible = all.where((r) => !_hiddenIds.contains(r.id)).toList();
        final incomingPending = visible
            .where((r) => r.payerId == currentUserId && r.status == 'PENDING')
            .toList();
        final outgoingRecent = visible
            .where((r) => r.requesterId == currentUserId)
            .take(widget.compactHomeMode ? 2 : 10)
            .toList();

        if (incomingPending.isEmpty &&
            (widget.compactHomeMode || outgoingRecent.isEmpty)) {
          return const SizedBox.shrink();
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (incomingPending.isNotEmpty) ...[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: AppColors.primary,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        AppLocalizations.tr('Payment Requests'),
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '${incomingPending.length}',
                      style: TextStyle(
                        color: AppColors.primaryDark,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              ...incomingPending.map((req) {
                final name = req.requesterName?.isNotEmpty == true
                    ? req.requesterName!
                    : (req.requesterSafiTag?.isNotEmpty == true
                        ? '@${req.requesterSafiTag}'
                        : 'SafiPay Member');
                final tag = req.requesterSafiTag?.isNotEmpty == true
                    ? '@${req.requesterSafiTag}'
                    : (req.requesterEmail ?? '');
                final isDusting = _decliningIds.contains(req.id);

                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: TelegramDustDisintegration(
                    disintegrating: isDusting,
                    onDisintegrated: () {
                      if (mounted) {
                        setState(() {
                          _decliningIds.remove(req.id);
                          _hiddenIds.add(req.id);
                        });
                        ref.invalidate(paymentRequestsProvider);
                      }
                    },
                    child: SafiClayContainer(
                      radius: 24,
                      padding: const EdgeInsets.all(16),
                      borderColor: AppColors.primary.withValues(alpha: 0.25),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 46,
                                height: 46,
                                decoration: BoxDecoration(
                                  color: AppColors.secondarySurface,
                                  shape: BoxShape.circle,
                                ),
                                clipBehavior: Clip.antiAlias,
                                child: req.requesterAvatarUrl != null &&
                                        req.requesterAvatarUrl!.isNotEmpty
                                    ? Image.network(
                                        req.requesterAvatarUrl!,
                                        width: 46,
                                        height: 46,
                                        fit: BoxFit.cover,
                                        errorBuilder: (_, __, ___) => Center(
                                          child: Text(
                                            _initials(name),
                                            style: TextStyle(
                                              color: AppColors.primaryDark,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                        ),
                                      )
                                    : Center(
                                        child: Text(
                                          _initials(name),
                                          style: TextStyle(
                                            color: AppColors.primaryDark,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      name,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 14.5,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    if (tag.isNotEmpty)
                                      Text(
                                        tag,
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: AppColors.primary,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    if (req.note != null &&
                                        req.note!.isNotEmpty) ...[
                                      const SizedBox(height: 2),
                                      Text(
                                        req.note!,
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: AppColors.textSecondary,
                                        ),
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                AppFormatters.usd(req.amount),
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w900,
                                  color: AppColors.primaryDark,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures()
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton.icon(
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: AppColors.error,
                                    side: BorderSide(
                                      color:
                                          AppColors.error.withValues(alpha: 0.4),
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                        vertical: 11),
                                  ),
                                  onPressed: isDusting
                                      ? null
                                      : () => _declineWithDust(req),
                                  icon: const Icon(Icons.close_rounded,
                                      size: 18),
                                  label: Text(
                                    AppLocalizations.tr('Decline'),
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w800),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                flex: 2,
                                child: ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppColors.primary,
                                    foregroundColor: AppColors.onPrimary,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                        vertical: 11),
                                  ),
                                  onPressed: isDusting
                                      ? null
                                      : () => _openPayConfirmation(req),
                                  icon: const Icon(Icons.check_circle_outline_rounded,
                                      size: 18),
                                  label: Text(
                                    '${AppLocalizations.tr('Pay')} ${AppFormatters.usd(req.amount)}',
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w800),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }),
            ],
            if (!widget.compactHomeMode && outgoingRecent.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                AppLocalizations.tr('Sent Payment Requests'),
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 10),
              ...outgoingRecent.map((req) {
                final payerName = req.payerName?.isNotEmpty == true
                    ? req.payerName!
                    : '@${req.payerSafiTag}';
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: SafiClayContainer(
                    radius: 20,
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: AppColors.secondarySurface,
                            shape: BoxShape.circle,
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: req.payerAvatarUrl != null &&
                                  req.payerAvatarUrl!.isNotEmpty
                              ? Image.network(
                                  req.payerAvatarUrl!,
                                  width: 40,
                                  height: 40,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, __, ___) => Center(
                                    child: Text(
                                      _initials(payerName),
                                      style: TextStyle(
                                        color: AppColors.primaryDark,
                                        fontWeight: FontWeight.w800,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ),
                                )
                              : Center(
                                  child: Text(
                                    _initials(payerName),
                                    style: TextStyle(
                                      color: AppColors.primaryDark,
                                      fontWeight: FontWeight.w800,
                                      fontSize: 13,
                                    ),
                                  ),
                                ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                payerName,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13.5,
                                ),
                              ),
                              Text(
                                '${AppFormatters.usd(req.amount)}${req.note?.isNotEmpty == true ? ' • ${req.note}' : ''}',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        SafiStatusBadge.fromStatus(req.status),
                      ],
                    ),
                  ),
                );
              }),
            ],
          ],
        );
      },
    );
  }
}

/// Full-screen Payment Request Confirmation Page when tapping Pay.
class PaymentRequestConfirmScreen extends ConsumerStatefulWidget {
  final PaymentRequestModel request;

  const PaymentRequestConfirmScreen({super.key, required this.request});

  @override
  ConsumerState<PaymentRequestConfirmScreen> createState() =>
      _PaymentRequestConfirmScreenState();
}

class _PaymentRequestConfirmScreenState
    extends ConsumerState<PaymentRequestConfirmScreen> {
  bool _isPaying = false;
  bool _paid = false;
  String? _error;

  String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return 'SP';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  Future<void> _confirmAndPay() async {
    if (_isPaying || _paid) return;
    setState(() {
      _isPaying = true;
      _error = null;
    });

    try {
      final svc = ref.read(supabaseServiceProvider);
      final target = await svc.paymentRequester(widget.request);
      final idempKey =
          'req_${widget.request.id}_${DateTime.now().millisecondsSinceEpoch}';

      await svc.sendP2PTransfer(
        idempotencyKey: idempKey,
        recipientId: widget.request.requesterId,
        requestId: widget.request.id,
        recipientIdentifier: target.tag,
        amountUsd: widget.request.amount,
        note: widget.request.note,
      );

      await svc.updatePaymentRequestStatus(widget.request.id, 'PAID');
      refreshAllFinancialData(ref);

      if (mounted) {
        setState(() {
          _isPaying = false;
          _paid = true;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isPaying = false;
          _error = AppException.readable(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final wallet = ref.watch(walletSummaryProvider).valueOrNull;
    final usdAvail = wallet?.usdAvailable ?? 0.0;
    final req = widget.request;
    final name = req.requesterName?.isNotEmpty == true
        ? req.requesterName!
        : (req.requesterSafiTag?.isNotEmpty == true
            ? '@${req.requesterSafiTag}'
            : 'SafiPay Member');
    final tag = req.requesterSafiTag?.isNotEmpty == true
        ? '@${req.requesterSafiTag}'
        : (req.requesterEmail ?? '');

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: SafiBackButton(),
        title: Text(AppLocalizations.tr('Confirm Payment Request')),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: _paid
              ? Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Icon(Icons.check_circle_rounded,
                        color: AppColors.success, size: 72),
                    const SizedBox(height: 16),
                    Text(
                      AppLocalizations.tr('Payment Sent!'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                          fontSize: 22, fontWeight: FontWeight.w900),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '${AppFormatters.usd(req.amount)} sent to $name',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          fontSize: 14, color: AppColors.textSecondary),
                    ),
                    const SizedBox(height: 28),
                    SafiClayButton(
                      label: AppLocalizations.tr('Done'),
                      onPressed: () => Navigator.of(context).pop(true),
                    ),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_error != null) ...[
                      SafiErrorBanner(message: _error!),
                      const SizedBox(height: 14),
                    ],
                    Container(
                      padding: const EdgeInsets.all(22),
                      decoration: BoxDecoration(
                        gradient: AppColors.primaryGradient,
                        borderRadius: BorderRadius.circular(26),
                        boxShadow: AppShadows.claySurface,
                      ),
                      child: Column(
                        children: [
                          Container(
                            width: 68,
                            height: 68,
                            decoration: BoxDecoration(
                              color: AppColors.onPrimary.withValues(alpha: 0.16),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color:
                                    AppColors.onPrimary.withValues(alpha: 0.35),
                                width: 2,
                              ),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: req.requesterAvatarUrl != null &&
                                    req.requesterAvatarUrl!.isNotEmpty
                                ? ClipOval(
                                    child: Image.network(
                                      req.requesterAvatarUrl!,
                                      width: 68,
                                      height: 68,
                                      fit: BoxFit.cover,
                                      errorBuilder: (_, __, ___) => Center(
                                        child: Text(
                                          _initials(name),
                                          style: TextStyle(
                                            color: AppColors.onPrimary,
                                            fontSize: 24,
                                            fontWeight: FontWeight.w900,
                                          ),
                                        ),
                                      ),
                                    ),
                                  )
                                : Center(
                                    child: Text(
                                      _initials(name),
                                      style: TextStyle(
                                        color: AppColors.onPrimary,
                                        fontSize: 24,
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                                  ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            name,
                            style: TextStyle(
                              color: AppColors.onPrimary,
                              fontSize: 19,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          if (tag.isNotEmpty)
                            Text(
                              tag,
                              style: TextStyle(
                                color:
                                    AppColors.onPrimary.withValues(alpha: 0.85),
                                fontSize: 13,
                              ),
                            ),
                          const SizedBox(height: 16),
                          Text(
                            AppFormatters.usd(req.amount),
                            style: TextStyle(
                              color: AppColors.onPrimary,
                              fontSize: 34,
                              fontWeight: FontWeight.w900,
                              fontFeatures: const [
                                FontFeature.tabularFigures()
                              ],
                            ),
                          ),
                          if (req.note != null && req.note!.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Text(
                              req.note!,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color:
                                    AppColors.onPrimary.withValues(alpha: 0.9),
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    SafiClayContainer(
                      radius: 22,
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            AppLocalizations.tr('Available USD Balance'),
                            style: TextStyle(
                              fontSize: 13,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          Text(
                            AppFormatters.usd(usdAvail),
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: usdAvail >= req.amount
                                  ? AppColors.success
                                  : AppColors.error,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Spacer(),
                    SafiClayButton(
                      label: _isPaying
                          ? AppLocalizations.tr('Processing...')
                          : '${AppLocalizations.tr('Confirm & Pay')} ${AppFormatters.usd(req.amount)}',
                      icon: Icons.send_rounded,
                      onPressed: _isPaying ? null : _confirmAndPay,
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}
