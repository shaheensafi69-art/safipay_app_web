// ==============================================================================
// SCREEN 09: CREATE SECURITY PIN SCREEN
// File: lib/features/authentication/presentation/create_pin_screen.dart
// ==============================================================================

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/notifications/push_notification_service.dart';
import '../../../core/security/app_security.dart';
import '../../../shared/widgets/safipay_components.dart';

import '../../../app/localization/app_localizations.dart';
import '../../../shared/widgets/app_back_navigation_scope.dart';

class CreatePinScreen extends StatefulWidget {
  const CreatePinScreen({super.key});

  @override
  State<CreatePinScreen> createState() => _CreatePinScreenState();
}

class _CreatePinScreenState extends State<CreatePinScreen> {
  String _firstPin = '';
  String _confirmPin = '';
  bool _confirming = false;
  String? _error;

  void _onDigit(String digit) {
    setState(() => _error = null);
    if (!_confirming) {
      if (_firstPin.length < 6) {
        setState(() => _firstPin += digit);
        if (_firstPin.length == 6) {
          setState(() => _confirming = true);
        }
      }
    } else {
      if (_confirmPin.length < 6) {
        setState(() => _confirmPin += digit);
        if (_confirmPin.length == 6) {
          _savePin();
        }
      }
    }
  }

  void _onDelete() {
    setState(() {
      if (_confirming) {
        if (_confirmPin.isNotEmpty) {
          _confirmPin = _confirmPin.substring(0, _confirmPin.length - 1);
        }
      } else {
        if (_firstPin.isNotEmpty) {
          _firstPin = _firstPin.substring(0, _firstPin.length - 1);
        }
      }
    });
  }

  Future<void> _savePin() async {
    if (_firstPin != _confirmPin) {
      setState(() {
        _error = 'PINs did not match. Please try again.';
        _firstPin = '';
        _confirmPin = '';
        _confirming = false;
      });
      return;
    }

    await AppSecurity.savePin(_firstPin);
    AppSecurity.markSessionUnlocked();
    unawaited(
        PushNotificationService.instance.ensureRegistered(forceRefresh: true));
    final bioRecorded = await AppSecurity.hasBiometricChoiceRecorded();
    if (!mounted) return;
    if (kIsWeb || bioRecorded) {
      context.go(AppSecurity.consumePendingDeepLink() ?? '/home');
    } else {
      context.go('/security/biometric');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(leading: const SafiBackButton(), 
        title: Text(AppLocalizations.tr(_confirming ? 'Confirm PIN' : 'Create PIN')),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                children: [
                  const SizedBox(height: 16),
                  Container(
                    width: 60,
                    height: 60,
                    decoration: BoxDecoration(
                      color: AppColors.secondarySurface,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Icon(
                      Icons.pin_outlined,
                      size: 30,
                      color: AppColors.primary,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    _confirming
                        ? 'Confirm Your 6-Digit PIN'
                        : 'Create a 6-Digit Security PIN',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    AppLocalizations.tr('Required for unlocking SafiPay, revealing card numbers, and authorizing transfers.'),
                    textAlign: TextAlign.center,
                    style:
                        TextStyle(fontSize: 13, color: AppColors.textSecondary),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 18),
                    SafiErrorBanner(message: _error!),
                  ],
                ],
              ),
              SafiPinPad(
                pin: _confirming ? _confirmPin : _firstPin,
                onDigit: _onDigit,
                onDelete: _onDelete,
              ),
              const SizedBox(height: 12),
            ],
          ),
        ),
      ),
    );
  }
}
