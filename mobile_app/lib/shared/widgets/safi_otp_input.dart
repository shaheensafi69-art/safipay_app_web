import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/localization/app_localizations.dart';
import '../../app/theme/app_theme.dart';

/// Visual verification state for [SafiOtpCodeInput].
enum SafiOtpStatus {
  neutral,
  valid,
  invalid,
}

/// Enterprise 6-digit (or N-digit) OTP input with:
/// - Full paste support into any cell (strips spaces/dashes/non-digits)
/// - 1-tap Paste from clipboard chip
/// - Backspace navigation across empty cells
/// - Green (`valid`) and Red (`invalid` + shake) cell feedback
class SafiOtpCodeInput extends StatefulWidget {
  final List<TextEditingController> controllers;
  final List<FocusNode> focusNodes;
  final int length;
  final SafiOtpStatus status;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onCompleted;
  final bool enabled;
  final bool showPasteButton;

  const SafiOtpCodeInput({
    super.key,
    required this.controllers,
    required this.focusNodes,
    this.length = 6,
    this.status = SafiOtpStatus.neutral,
    this.onChanged,
    this.onCompleted,
    this.enabled = true,
    this.showPasteButton = true,
  });

  @override
  State<SafiOtpCodeInput> createState() => _SafiOtpCodeInputState();
}

class _SafiOtpCodeInputState extends State<SafiOtpCodeInput>
    with SingleTickerProviderStateMixin {
  late final AnimationController _shakeCtrl;
  late final Animation<double> _shakeAnim;
  late final List<FocusNode> _keyboardNodes;
  bool _isDistributing = false;

  @override
  void initState() {
    super.initState();
    _keyboardNodes = List.generate(
      widget.length,
      (_) => FocusNode(skipTraversal: true),
    );
    _shakeCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 360),
    );
    _shakeAnim = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 0, end: -8), weight: 1),
      TweenSequenceItem(tween: Tween(begin: -8, end: 8), weight: 2),
      TweenSequenceItem(tween: Tween(begin: 8, end: -6), weight: 2),
      TweenSequenceItem(tween: Tween(begin: -6, end: 6), weight: 2),
      TweenSequenceItem(tween: Tween(begin: 6, end: 0), weight: 1),
    ]).animate(CurvedAnimation(parent: _shakeCtrl, curve: Curves.easeOut));
  }

  @override
  void didUpdateWidget(covariant SafiOtpCodeInput oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.status == SafiOtpStatus.invalid &&
        oldWidget.status != SafiOtpStatus.invalid) {
      _shakeCtrl.forward(from: 0);
      HapticFeedback.heavyImpact();
    } else if (widget.status == SafiOtpStatus.valid &&
        oldWidget.status != SafiOtpStatus.valid) {
      HapticFeedback.mediumImpact();
    }
  }

  @override
  void dispose() {
    _shakeCtrl.dispose();
    for (final n in _keyboardNodes) {
      n.dispose();
    }
    super.dispose();
  }

  String get _currentCode =>
      widget.controllers.take(widget.length).map((c) => c.text.trim()).join();

  void _applyPastedDigits(String raw, {int startIndex = 0}) {
    final digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) return;

    _isDistributing = true;
    try {
      // If user pastes a full or nearly-full code into any cell, fill from cell 0.
      final origin = digits.length >= widget.length ? 0 : startIndex;
      var lastFilled = origin;
      for (var offset = 0;
          offset < digits.length && (origin + offset) < widget.length;
          offset++) {
        final idx = origin + offset;
        final ch = digits[offset];
        widget.controllers[idx].value = TextEditingValue(
          text: ch,
          selection: const TextSelection.collapsed(offset: 1),
        );
        lastFilled = idx;
      }

      if (lastFilled < widget.length - 1) {
        widget.focusNodes[lastFilled + 1].requestFocus();
      } else {
        widget.focusNodes[widget.length - 1].unfocus();
      }
    } finally {
      _isDistributing = false;
    }

    final code = _currentCode;
    widget.onChanged?.call(code);
    if (code.length == widget.length) {
      widget.onCompleted?.call(code);
    }
  }

  Future<void> _pasteFromClipboard() async {
    if (!widget.enabled) return;
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text ?? '';
    final digits = text.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.tr('No verification digits found in clipboard.')),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    HapticFeedback.selectionClick();
    _applyPastedDigits(digits, startIndex: 0);
  }

  void _handleCellChanged(int index, String raw) {
    if (_isDistributing) return;

    final digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length > 1) {
      _applyPastedDigits(digits, startIndex: index);
      return;
    }

    _isDistributing = true;
    try {
      if (digits.isEmpty) {
        if (widget.controllers[index].text.isNotEmpty) {
          widget.controllers[index].clear();
        }
        if (index > 0) {
          widget.focusNodes[index - 1].requestFocus();
        }
      } else {
        widget.controllers[index].value = TextEditingValue(
          text: digits,
          selection: const TextSelection.collapsed(offset: 1),
        );
        if (index < widget.length - 1) {
          widget.focusNodes[index + 1].requestFocus();
        } else {
          widget.focusNodes[index].unfocus();
        }
      }
    } finally {
      _isDistributing = false;
    }

    final code = _currentCode;
    widget.onChanged?.call(code);
    if (code.length == widget.length) {
      widget.onCompleted?.call(code);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isValid = widget.status == SafiOtpStatus.valid;
    final isInvalid = widget.status == SafiOtpStatus.invalid;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AnimatedBuilder(
          animation: _shakeAnim,
          builder: (context, child) => Transform.translate(
            offset: Offset(_shakeAnim.value, 0),
            child: child,
          ),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: List.generate(widget.length, (i) {
                final hasDigit = widget.controllers[i].text.trim().isNotEmpty;
                final borderColor = isValid
                    ? AppColors.success
                    : isInvalid
                        ? AppColors.error
                        : hasDigit
                            ? AppColors.primary
                            : AppColors.border;
                final fillColor = isValid
                    ? AppColors.success.withValues(alpha: 0.10)
                    : isInvalid
                        ? AppColors.error.withValues(alpha: 0.10)
                        : hasDigit
                            ? AppColors.primary.withValues(alpha: 0.06)
                            : AppColors.secondarySurface;
                final textColor = isValid
                    ? AppColors.success
                    : isInvalid
                        ? AppColors.error
                        : AppColors.textPrimary;

                return Flexible(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: SizedBox(
                      height: 54,
                      child: KeyboardListener(
                        focusNode: _keyboardNodes[i],
                        onKeyEvent: (event) {
                          if (event is KeyDownEvent &&
                              event.logicalKey == LogicalKeyboardKey.backspace &&
                              widget.controllers[i].text.isEmpty &&
                              i > 0) {
                            widget.controllers[i - 1].clear();
                            widget.focusNodes[i - 1].requestFocus();
                            widget.onChanged?.call(_currentCode);
                          }
                        },
                        child: TextField(
                          controller: widget.controllers[i],
                          focusNode: widget.focusNodes[i],
                          enabled: widget.enabled,
                          textAlign: TextAlign.center,
                          keyboardType: TextInputType.number,
                          autofillHints: i == 0
                              ? const [AutofillHints.oneTimeCode]
                              : null,
                          inputFormatters: [
                            FilteringTextInputFormatter.allow(
                                RegExp(r'[0-9\s\-]')),
                          ],
                          style: TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w800,
                            color: textColor,
                          ),
                          decoration: InputDecoration(
                            counterText: '',
                            contentPadding: EdgeInsets.zero,
                            filled: true,
                            fillColor: fillColor,
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: BorderSide(
                                color: borderColor,
                                width: (isValid || isInvalid || hasDigit)
                                    ? 1.7
                                    : 1.1,
                              ),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: BorderSide(
                                color: isInvalid
                                    ? AppColors.error
                                    : isValid
                                        ? AppColors.success
                                        : AppColors.primary,
                                width: 2.1,
                              ),
                            ),
                          ),
                          onChanged: (v) => _handleCellChanged(i, v),
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),
        ),
        if (widget.showPasteButton) ...[
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              if (isValid)
                Row(
                  children: [
                    Icon(Icons.check_circle_rounded,
                        size: 15, color: AppColors.success),
                    const SizedBox(width: 5),
                    Text(
                      AppLocalizations.tr('Code verified'),
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.success,
                      ),
                    ),
                  ],
                )
              else if (isInvalid)
                Row(
                  children: [
                    Icon(Icons.error_rounded,
                        size: 15, color: AppColors.error),
                    const SizedBox(width: 5),
                    Text(
                      AppLocalizations.tr('Invalid verification code'),
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.error,
                      ),
                    ),
                  ],
                )
              else
                const SizedBox.shrink(),
              TextButton.icon(
                onPressed: widget.enabled ? _pasteFromClipboard : null,
                style: TextButton.styleFrom(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                icon: Icon(Icons.content_paste_rounded,
                    size: 15, color: AppColors.primary),
                label: Text(
                  AppLocalizations.tr('Paste Code'),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primary,
                  ),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}
