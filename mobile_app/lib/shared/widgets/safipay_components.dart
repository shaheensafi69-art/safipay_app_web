// ==============================================================================
// SAFIPAY REUSABLE LIGHT-THEME UI COMPONENTS
// File: lib/shared/widgets/safipay_components.dart
// ==============================================================================

import 'package:flutter/material.dart';
import '../../app/localization/app_localizations.dart';
import '../../app/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../models/models.dart';
import 'safipay_illustrations.dart';

class SafiCardContainer extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? color;
  final Color? borderColor;
  final VoidCallback? onTap;
  final double radius;

  const SafiCardContainer({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.color,
    this.borderColor,
    this.onTap,
    this.radius = AppSpacing.radiusCard,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.safiColors;
    final container = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? c.surface,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          color: borderColor ??
              c.border.withValues(alpha: c.isDark ? 0.55 : 0.75),
          width: 0.9,
        ),
        boxShadow: c.isDark ? AppShadows.darkClaySurface : AppShadows.claySurface,
      ),
      child: child,
    );

    if (onTap == null) return container;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(radius),
        child: container,
      ),
    );
  }
}

/// Tactile 3D Claymorphism Surface with subtle inner highlight and gentle press animation
class SafiClayContainer extends StatefulWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? color;
  final Color? borderColor;
  final double radius;
  final VoidCallback? onTap;

  const SafiClayContainer({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.color,
    this.borderColor,
    this.radius = 24,
    this.onTap,
  });

  @override
  State<SafiClayContainer> createState() => _SafiClayContainerState();
}

class _SafiClayContainerState extends State<SafiClayContainer> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final c = context.safiColors;
    final baseColor = widget.color ?? c.surface;

    final box = AnimatedScale(
      scale: _pressed ? 0.985 : 1.0,
      duration: const Duration(milliseconds: 120),
      curve: Curves.easeOut,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: widget.padding,
        decoration: BoxDecoration(
          color: baseColor,
          borderRadius: BorderRadius.circular(widget.radius),
          border: Border.all(
            color: widget.borderColor ??
                c.border.withValues(alpha: c.isDark ? 0.5 : 0.7),
            width: 0.9,
          ),
          boxShadow:
              c.isDark ? AppShadows.darkClaySurface : AppShadows.claySurface,
        ),
        child: Material(
          type: MaterialType.transparency,
          child: widget.child,
        ),
      ),
    );

    if (widget.onTap == null) return box;
    return GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) {
        setState(() => _pressed = false);
        widget.onTap!();
      },
      onTapCancel: () => setState(() => _pressed = false),
      child: box,
    );
  }
}

/// Tactile Claymorphic Primary Button with smooth press-down bounce
class SafiClayButton extends StatefulWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final bool isLoading;
  final bool isSecondary;
  final bool isDanger;

  const SafiClayButton({
    super.key,
    required this.label,
    this.icon,
    required this.onPressed,
    this.isLoading = false,
    this.isSecondary = false,
    this.isDanger = false,
  });

  @override
  State<SafiClayButton> createState() => _SafiClayButtonState();
}

class _SafiClayButtonState extends State<SafiClayButton> {
  bool _pressed = false;
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final c = context.safiColors;
    final disabled = widget.onPressed == null || widget.isLoading;
    final primaryFg = c.isDark ? AppColors.darkTextOnAccent : Colors.white;

    return Semantics(
        button: true,
        enabled: !disabled,
        label: widget.isLoading ? widget.label : null,
        child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: disabled ? null : widget.onPressed,
              onFocusChange: (value) => setState(() => _focused = value),
              onHighlightChanged: (value) => setState(() => _pressed = value),
              child: AnimatedScale(
                scale: _pressed ? 0.97 : 1.0,
                duration: const Duration(milliseconds: 110),
                curve: Curves.easeOut,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  constraints: const BoxConstraints(minHeight: 56),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  decoration: BoxDecoration(
                    gradient: disabled
                        ? null
                        : (widget.isSecondary
                            ? LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: c.isDark
                                    ? const [
                                        Color(0xFF18222D),
                                        Color(0xFF101720),
                                      ]
                                    : const [
                                        Color(0xFFFFFFFF),
                                        Color(0xFFEAF3F0),
                                      ],
                              )
                            : (widget.isDanger
                                ? const LinearGradient(
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                    colors: [
                                      Color(0xFFDC5656),
                                      Color(0xFFB33939)
                                    ],
                                  )
                                : LinearGradient(
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                    colors: c.isDark
                                        ? const [
                                            Color(0xFF34E0BE),
                                            Color(0xFF1CC8A4),
                                          ]
                                        : const [
                                            Color(0xFF2EA08A),
                                            Color(0xFF1F7565),
                                          ],
                                  ))),
                    color: disabled ? c.border : null,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: _focused && !disabled
                          ? c.primaryContrast
                          : widget.isSecondary
                              ? (c.isDark
                                  ? c.border
                                  : Colors.white.withValues(alpha: 0.95))
                              : (c.isDark
                                  ? AppColors.darkAccentBright.withValues(alpha: 0.45)
                                  : Colors.white.withValues(alpha: 0.28)),
                      width: 1.4,
                    ),
                    boxShadow: disabled
                        ? null
                        : (widget.isSecondary
                            ? (c.isDark
                                ? AppShadows.darkClaySurface
                                : AppShadows.claySurface)
                            : (c.isDark
                                ? AppShadows.darkPrimaryButton
                                : AppShadows.clayPrimaryButton)),
                  ),
                  child: Center(
                    heightFactor: 1,
                    child: widget.isLoading
                        ? SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.4,
                              color: widget.isSecondary
                                  ? c.primary
                                  : (widget.isDanger ? Colors.white : primaryFg),
                            ),
                          )
                        : Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (widget.icon != null) ...[
                                Icon(
                                  widget.icon,
                                  size: 20,
                                  color: disabled
                                      ? c.textMuted
                                      : (widget.isSecondary
                                          ? c.primaryContrast
                                          : (widget.isDanger
                                              ? Colors.white
                                              : primaryFg)),
                                ),
                                const SizedBox(width: 9),
                              ],
                              Flexible(
                                child: Text(
                                  context.tr(widget.label),
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: -0.1,
                                    color: disabled
                                        ? c.textMuted
                                        : (widget.isSecondary
                                            ? c.primaryContrast
                                            : (widget.isDanger
                                                ? Colors.white
                                                : primaryFg)),
                                  ),
                                ),
                              ),
                            ],
                          ),
                  ),
                ),
              ),
            )));
  }
}

/// Gentle continuous floating animation for Claymorphic hero badges & logos
class SafiFloatingMotion extends StatefulWidget {
  final Widget child;
  final double distance;
  final Duration duration;

  const SafiFloatingMotion({
    super.key,
    required this.child,
    this.distance = 7.0,
    this.duration = const Duration(milliseconds: 2600),
  });

  @override
  State<SafiFloatingMotion> createState() => _SafiFloatingMotionState();
}

class _SafiFloatingMotionState extends State<SafiFloatingMotion>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _offset;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: widget.duration)
      ..repeat(reverse: true);
    _offset =
        Tween<double>(begin: -widget.distance, end: widget.distance).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOutSine),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _offset,
      builder: (_, child) => Transform.translate(
        offset: Offset(0, _offset.value),
        child: child,
      ),
      child: widget.child,
    );
  }
}

class SafiStatusBadge extends StatelessWidget {
  final String label;
  final Color textColor;
  final Color bgColor;

  const SafiStatusBadge({
    super.key,
    required this.label,
    required this.textColor,
    required this.bgColor,
  });

  factory SafiStatusBadge.fromStatus(String status) {
    switch (status.toUpperCase()) {
      case 'APPROVED':
      case 'ACTIVE':
      case 'COMPLETED':
      case 'VERIFIED':
      case 'RESOLVED':
        return SafiStatusBadge(
          label: status,
          textColor: AppColors.success,
          bgColor: AppColors.successSoft,
        );
      case 'PENDING':
      case 'CONFIRMING':
      case 'PROCESSING':
      case 'IN_PROGRESS':
      case 'OPEN':
        return SafiStatusBadge(
          label: status,
          textColor: AppColors.warning,
          bgColor: AppColors.warningSoft,
        );
      case 'FROZEN':
      case 'REJECTED':
      case 'DECLINED':
      case 'FAILED':
      case 'CLOSED':
        return SafiStatusBadge(
          label: status,
          textColor: AppColors.error,
          bgColor: AppColors.errorSoft,
        );
      default:
        return SafiStatusBadge(
          label: status,
          textColor: AppColors.info,
          bgColor: AppColors.infoSoft,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        AppLocalizations.localizeStatus(label),
        style: TextStyle(
          color: textColor,
          fontSize: 11,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.2,
        ),
      ),
    );
  }
}

/// Signature Emerald-Green SafiPay Virtual Visa Card Widget
class SafiVisaCardWidget extends StatelessWidget {
  final VirtualCardModel? card;
  final String cardholderName;
  final bool showFullDetails;
  final String? revealedPan;
  final String? revealedCvv;
  final String? revealedExpiry;
  final VoidCallback? onTap;

  const SafiVisaCardWidget({
    super.key,
    this.card,
    this.cardholderName = 'SAFIPAY MEMBER',
    this.showFullDetails = false,
    this.revealedPan,
    this.revealedCvv,
    this.revealedExpiry,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.safiColors;
    final isFrozen = card?.isFrozen ?? false;
    final last4 = card?.last4 ?? '2058';
    final expiry = showFullDetails && revealedExpiry != null
        ? revealedExpiry!
        : (card != null
            ? '${card!.expiryMonth}/${card!.expiryYear.substring(2)}'
            : '••/••');
    final cvv = showFullDetails && revealedCvv != null ? revealedCvv! : '•••';
    final panText = showFullDetails && revealedPan != null
        ? revealedPan!
        : AppFormatters.maskPan(last4);

    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 214,
        decoration: BoxDecoration(
          gradient: isFrozen
              ? (c.isDark
                  ? AppColors.darkFrozenCardGradient
                  : AppColors.frozenCardGradient)
              : LinearGradient(
                  colors: c.isDark
                      ? const [
                          Color(0xFF0E2125),
                          Color(0xFF0D1720),
                          Color(0xFF070C12),
                        ]
                      : const [
                          Color(0xFF1F2726),
                          Color(0xFF121817),
                          Color(0xFF0A0F0F),
                        ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
          borderRadius: BorderRadius.circular(AppSpacing.radiusHero),
          border: Border.all(
            color: isFrozen
                ? AppColors.error.withValues(alpha: 0.45)
                : (c.isDark
                    ? AppColors.darkAccentBright.withValues(alpha: 0.32)
                    : const Color(0xFFD8BE7A).withValues(alpha: 0.24)),
            width: 1.2,
          ),
          boxShadow: AppShadows.elevatedCard,
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            // Soft brushed ambient highlight on top-start
            PositionedDirectional(
              start: -60,
              top: -70,
              child: Container(
                width: 210,
                height: 210,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      (isFrozen ? AppColors.error : AppColors.primary)
                          .withValues(alpha: c.isDark ? 0.22 : 0.16),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
            // Oversized low-opacity SafiPay emblem placed on the end edge
            PositionedDirectional(
              end: -86,
              top: -14,
              bottom: -14,
              child: IgnorePointer(
                child: Opacity(
                  opacity: isFrozen ? 0.10 : 0.18,
                  child: ColorFiltered(
                    colorFilter: const ColorFilter.mode(
                      Color(0xFFE7CE8A),
                      BlendMode.srcATop,
                    ),
                    child: Image.asset(
                      'assets/images/bgr_logo.png',
                      width: 240,
                      height: 240,
                      fit: BoxFit.contain,
                      errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 18, 22, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: Row(
                        children: [
                          Container(
                            width: 30,
                            height: 30,
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.10),
                              borderRadius: BorderRadius.circular(9),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.12),
                              ),
                            ),
                            child: Image.asset(
                              'assets/images/bgr_logo.png',
                              fit: BoxFit.contain,
                              errorBuilder: (_, __, ___) => const Icon(
                                Icons.shield_outlined,
                                color: Colors.white,
                                size: 16,
                              ),
                            ),
                          ),
                          const SizedBox(width: 9),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                context.t('appName'),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.3,
                                ),
                              ),
                              Text(
                                context.tr('VIRTUAL PLATINUM'),
                                style: TextStyle(
                                  color: const Color(0xFFE5C97B)
                                      .withValues(alpha: 0.85),
                                  fontSize: 8.5,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 1.4,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ))),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: isFrozen
                              ? AppColors.error.withValues(alpha: 0.28)
                              : Colors.white.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: isFrozen
                                ? AppColors.error.withValues(alpha: 0.45)
                                : Colors.white.withValues(alpha: 0.16),
                          ),
                        ),
                        child: Text(
                          AppLocalizations.localizeStatus(
                              card?.status ?? 'ACTIVE'),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.6,
                          ),
                        ),
                      ),
                    ],
                  ),
                  Row(
                    children: [
                      const _EmvChipWidget(),
                      const SizedBox(width: 10),
                      Icon(
                        Icons.wifi_rounded,
                        color: Colors.white.withValues(alpha: 0.65),
                        size: 20,
                      ),
                    ],
                  ),
                  Text(
                    panText,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 19,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 2.1,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              cardholderName.toUpperCase(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.86),
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                letterSpacing: 0.9,
                              ),
                            ),
                            const SizedBox(height: 5),
                            Row(
                              children: [
                                _MiniCardMeta(label: 'EXP', value: expiry),
                                const SizedBox(width: 24),
                                _MiniCardMeta(label: 'CVV', value: cvv),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const Text(
                        'VISA',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 23,
                          fontWeight: FontWeight.w900,
                          fontStyle: FontStyle.italic,
                          letterSpacing: 1.0,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmvChipWidget extends StatelessWidget {
  const _EmvChipWidget();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 38,
      height: 27,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(6),
        gradient: const LinearGradient(
          colors: [
            Color(0xFFF3DE9C),
            Color(0xFFD0AE5B),
            Color(0xFF9F7E34),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(
          color: const Color(0xFFFFF0C2).withValues(alpha: 0.6),
          width: 0.8,
        ),
      ),
      child: CustomPaint(painter: _EmvChipLinesPainter()),
    );
  }
}

class _EmvChipLinesPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = const Color(0xFF6B531B).withValues(alpha: 0.55)
      ..strokeWidth = 0.9
      ..style = PaintingStyle.stroke;

    canvas.drawLine(Offset(size.width * 0.34, 0),
        Offset(size.width * 0.34, size.height), p);
    canvas.drawLine(Offset(size.width * 0.66, 0),
        Offset(size.width * 0.66, size.height), p);
    canvas.drawLine(Offset(0, size.height * 0.35),
        Offset(size.width * 0.34, size.height * 0.35), p);
    canvas.drawLine(Offset(0, size.height * 0.65),
        Offset(size.width * 0.34, size.height * 0.65), p);
    canvas.drawLine(Offset(size.width * 0.66, size.height * 0.35),
        Offset(size.width, size.height * 0.35), p);
    canvas.drawLine(Offset(size.width * 0.66, size.height * 0.65),
        Offset(size.width, size.height * 0.65), p);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(size.width * 0.34, size.height * 0.25, size.width * 0.32,
            size.height * 0.5),
        const Radius.circular(2),
      ),
      p,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _MiniCardMeta extends StatelessWidget {
  final String label;
  final String value;

  const _MiniCardMeta({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.65),
            fontSize: 9,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.6,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 13,
            fontWeight: FontWeight.w700,
            fontFeatures: [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

class SafiEmptyState extends StatelessWidget {
  final SafiIllustrationType illustration;
  final String title;
  final String subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  const SafiEmptyState({
    super.key,
    required this.illustration,
    required this.title,
    required this.subtitle,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.safiColors;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SafiIllustration(type: illustration, size: 132),
            const SizedBox(height: 20),
            Text(
              context.tr(title),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: c.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              context.tr(subtitle),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                color: c.textSecondary,
                height: 1.45,
              ),
            ),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: onAction,
                child: Text(context.tr(actionLabel!)),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class SafiErrorBanner extends StatelessWidget {
  final String message;

  const SafiErrorBanner({super.key, required this.message});

  @override
  Widget build(BuildContext context) {
    final c = context.safiColors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: c.errorSoft,
        borderRadius: BorderRadius.circular(AppSpacing.radiusControl),
        border: Border.all(color: c.error.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          Icon(Icons.error_outline_rounded, color: c.error, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              AppLocalizations.localizeSystemMessage(message),
              style: TextStyle(
                color: c.error,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class SafiPinPad extends StatelessWidget {
  final String pin;
  final int length;
  final ValueChanged<String> onDigit;
  final VoidCallback onDelete;
  final VoidCallback? onBiometric;
  final String biometricTooltip;
  final bool highlightBiometric;

  const SafiPinPad({
    super.key,
    required this.pin,
    this.length = 6,
    required this.onDigit,
    required this.onDelete,
    this.onBiometric,
    this.biometricTooltip = 'Biometric unlock',
    this.highlightBiometric = false,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.safiColors;
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(length, (i) {
            final filled = i < pin.length;
            return AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              margin: const EdgeInsets.symmetric(horizontal: 8),
              width: 15,
              height: 15,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: filled ? c.primary : c.surface,
                border: Border.all(
                  color: filled ? c.primary : c.border,
                  width: 2,
                ),
              ),
            );
          }),
        ),
        const SizedBox(height: 36),
        for (var r = 0; r < 3; r++)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 7),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                for (var c = 1; c <= 3; c++)
                  _NumKey(
                      digit: '${r * 3 + c}',
                      onTap: () => onDigit('${r * 3 + c}')),
              ],
            ),
          ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 7),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              SizedBox(
                width: 72,
                height: 72,
                child: onBiometric != null
                    ? IconButton(
                        onPressed: onBiometric,
                        tooltip: biometricTooltip,
                        style: highlightBiometric
                            ? IconButton.styleFrom(
                                backgroundColor: AppColors.secondarySurface,
                                side: BorderSide(color: AppColors.border),
                                shape: const CircleBorder(),
                              )
                            : null,
                        icon: Icon(Icons.fingerprint_rounded,
                            size: 30, color: AppColors.primary),
                      )
                    : const SizedBox.shrink(),
              ),
              _NumKey(digit: '0', onTap: () => onDigit('0')),
              SizedBox(
                width: 72,
                height: 72,
                child: IconButton(
                  onPressed: onDelete,
                  icon: Icon(Icons.backspace_outlined,
                      size: 24, color: AppColors.textSecondary),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _NumKey extends StatelessWidget {
  final String digit;
  final VoidCallback onTap;

  const _NumKey({required this.digit, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = context.safiColors;
    return Container(
      width: 72,
      height: 72,
      decoration: BoxDecoration(
        color: c.surface,
        shape: BoxShape.circle,
        border: Border.all(color: c.border),
        boxShadow: c.isDark ? AppShadows.darkClaySurface : AppShadows.softCard,
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(36),
        child: Center(
          child: Text(
            digit,
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w700,
              color: c.textPrimary,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ),
    );
  }
}
