// ==============================================================================
// SAFIPAY RIVERPOD STATE PROVIDERS
// File: lib/shared/services/app_providers.dart
// ==============================================================================

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'dart:async';
import 'dart:typed_data';
import '../../app/localization/app_localizations.dart';
import '../../core/api/supabase_service.dart';
import '../../core/network/device_network_service.dart';
import '../models/models.dart';

final supabaseServiceProvider = Provider<SupabaseService>((ref) {
  return SupabaseService();
});

final balanceVisibleProvider = StateProvider<bool>((ref) => true);

final userProfileProvider = FutureProvider<UserProfile?>((ref) async {
  return ref.read(supabaseServiceProvider).getProfile();
});

final walletSummaryProvider = FutureProvider<WalletSummary>((ref) async {
  return ref.read(supabaseServiceProvider).getWalletSummary();
});

final stablecoinWalletProvider =
    FutureProvider<StablecoinWalletOverviewModel>((ref) async {
  return ref.read(supabaseServiceProvider).getStablecoinWalletOverview();
});

final virtualCardsProvider =
    FutureProvider<List<VirtualCardModel>>((ref) async {
  final svc = ref.read(supabaseServiceProvider);
  final sub = svc.onCardsSynced.listen((_) => ref.invalidateSelf());
  ref.onDispose(sub.cancel);
  return svc.getVirtualCards();
});

final pendingThreeDsChallengesProvider =
    FutureProvider<List<ThreeDsChallengeModel>>((ref) async {
  return ref.read(supabaseServiceProvider).getThreeDsChallenges();
});

final transactionsProvider =
    FutureProvider<List<TransactionModel>>((ref) async {
  return ref.read(supabaseServiceProvider).getAllTransactions();
});

// Review markers are separate from the immutable transaction status.
final restrictionTransactionKeysProvider =
    StreamProvider<Set<String>>((ref) async* {
  final service = ref.read(supabaseServiceProvider);
  var active = true;
  Timer? timer;
  Completer<void>? waiting;
  ref.onDispose(() {
    active = false;
    timer?.cancel();
    if (waiting != null && !waiting.isCompleted) waiting.complete();
  });
  while (active) {
    final user = service.currentUser;
    if (user == null) {
      yield <String>{};
    } else {
      try {
        final rows = await service.client
            .from('account_restriction_topics')
            .select('transaction_source,transaction_id')
            .eq('user_id', user.id);
        yield {
          for (final row in rows)
            if (row['transaction_source'] != null &&
                row['transaction_id'] != null)
              "${row['transaction_source']}:${row['transaction_id']}"
        };
      } catch (_) {
        // Preserve the last known review markers while offline.
      }
    }
    if (!active) break;
    waiting = Completer<void>();
    timer = Timer(const Duration(seconds: 20), () => waiting!.complete());
    await waiting.future;
  }
});

final depositsProvider =
    FutureProvider<List<Map<String, dynamic>>>((ref) async {
  return ref.read(supabaseServiceProvider).getDeposits();
});

final cryptoWithdrawalsProvider =
    FutureProvider<List<CryptoWithdrawalModel>>((ref) async {
  return ref.read(supabaseServiceProvider).getCryptoWithdrawals();
});

final platformSettingsProvider =
    FutureProvider<PlatformSettingsModel>((ref) async {
  return ref.read(supabaseServiceProvider).getPlatformSettings();
});

final notificationsProvider =
    FutureProvider<List<NotificationItemModel>>((ref) async {
  final timer =
      Timer.periodic(const Duration(seconds: 20), (_) => ref.invalidateSelf());
  ref.onDispose(timer.cancel);
  return ref.read(supabaseServiceProvider).getNotifications();
});

final supportTicketsProvider =
    FutureProvider<List<SupportTicketModel>>((ref) async {
  return ref.read(supabaseServiceProvider).getSupportTickets();
});

final supportChatThreadsProvider =
    FutureProvider<List<SupportChatThreadModel>>((ref) async {
  return ref.read(supabaseServiceProvider).getSupportChatThreads();
});

final recipientsProvider = FutureProvider<List<RecipientModel>>((ref) async {
  return ref.read(supabaseServiceProvider).getRecipients();
});

final paymentRequestsProvider =
    FutureProvider<List<PaymentRequestModel>>((ref) async {
  return ref.read(supabaseServiceProvider).getPaymentRequests();
});

final addressAppealsProvider =
    FutureProvider<List<AddressAppealModel>>((ref) async {
  return ref.read(supabaseServiceProvider).getAddressAppeals();
});

final notificationPrefsProvider =
    FutureProvider<NotificationPrefsModel>((ref) async {
  return ref.read(supabaseServiceProvider).getNotificationPrefs();
});

final privacySettingsProvider =
    FutureProvider<PrivacySettingsModel>((ref) async {
  return ref.read(supabaseServiceProvider).getPrivacySettings();
});

final securityAuditLogsProvider =
    FutureProvider<List<SecurityAuditLogModel>>((ref) async {
  return ref.read(supabaseServiceProvider).getSecurityAuditLogs();
});

final latestKycProvider = FutureProvider<Map<String, dynamic>?>((ref) async {
  return ref.read(supabaseServiceProvider).getLatestKycVerification();
});

final deviceNetworkInfoProvider =
    FutureProvider<DeviceNetworkInfo>((ref) async {
  return DeviceNetworkService().detect();
});

/// Shared draft state for multi-step KYC Verification Flow
class KycDraft {
  final String firstName;
  final String lastName;
  final String dob;
  final String nationality;
  final String countryOfResidence;
  final String streetAddress;
  final String city;
  final String postalCode;
  final String additionalAddress;
  final String documentType; // AFGHAN_PASSPORT, RESIDENCE_PERMIT, NATIONAL_ID
  final String documentNumber;
  final String issuingCountry;
  final String idIssueDate;
  final String idExpiryDate;
  final String occupation;
  final String incomeRange;
  final String? frontImagePath;
  final String? backImagePath;
  final String? selfieImagePath;
  final String? addressProofImagePath;
  final Uint8List? frontImageBytes;
  final Uint8List? backImageBytes;
  final Uint8List? selfieImageBytes;
  final Uint8List? addressProofBytes;
  final String? addressProofName;
  final String? addressProofContentType;
  final String? livenessVideoPath;
  final Uint8List? livenessVideoBytes;
  final String? livenessVideoContentType;
  final String? frontR2Key;
  final String? backR2Key;
  final String? selfieR2Key;
  final String? addressProofR2Key;
  final String? livenessVideoR2Key;

  const KycDraft({
    this.firstName = '',
    this.lastName = '',
    this.dob = '',
    this.nationality = 'Afghanistan',
    this.countryOfResidence = 'Afghanistan',
    this.streetAddress = '',
    this.city = '',
    this.postalCode = '',
    this.additionalAddress = '',
    this.documentType = 'AFGHAN_PASSPORT',
    this.documentNumber = '',
    this.issuingCountry = 'Afghanistan',
    this.idIssueDate = '',
    this.idExpiryDate = '',
    this.occupation = '',
    this.incomeRange = '\$500 - \$2,000 / month',
    this.frontImagePath,
    this.backImagePath,
    this.selfieImagePath,
    this.addressProofImagePath,
    this.frontImageBytes,
    this.backImageBytes,
    this.selfieImageBytes,
    this.addressProofBytes,
    this.addressProofName,
    this.addressProofContentType,
    this.livenessVideoPath,
    this.livenessVideoBytes,
    this.livenessVideoContentType,
    this.frontR2Key,
    this.backR2Key,
    this.selfieR2Key,
    this.addressProofR2Key,
    this.livenessVideoR2Key,
  });

  KycDraft copyWith({
    String? firstName,
    String? lastName,
    String? dob,
    String? nationality,
    String? countryOfResidence,
    String? streetAddress,
    String? city,
    String? postalCode,
    String? additionalAddress,
    String? documentType,
    String? documentNumber,
    String? issuingCountry,
    String? idIssueDate,
    String? idExpiryDate,
    String? occupation,
    String? incomeRange,
    String? frontImagePath,
    String? backImagePath,
    String? selfieImagePath,
    String? addressProofImagePath,
    Uint8List? frontImageBytes,
    Uint8List? backImageBytes,
    Uint8List? selfieImageBytes,
    Uint8List? addressProofBytes,
    String? addressProofName,
    String? addressProofContentType,
    String? livenessVideoPath,
    Uint8List? livenessVideoBytes,
    String? livenessVideoContentType,
    String? frontR2Key,
    String? backR2Key,
    String? selfieR2Key,
    String? addressProofR2Key,
    String? livenessVideoR2Key,
    bool clearFrontR2Key = false,
    bool clearBackR2Key = false,
    bool clearSelfieR2Key = false,
    bool clearAddressProofR2Key = false,
    bool clearLivenessVideoR2Key = false,
  }) {
    return KycDraft(
      firstName: firstName ?? this.firstName,
      lastName: lastName ?? this.lastName,
      dob: dob ?? this.dob,
      nationality: nationality ?? this.nationality,
      countryOfResidence: countryOfResidence ?? this.countryOfResidence,
      streetAddress: streetAddress ?? this.streetAddress,
      city: city ?? this.city,
      postalCode: postalCode ?? this.postalCode,
      additionalAddress: additionalAddress ?? this.additionalAddress,
      documentType: documentType ?? this.documentType,
      documentNumber: documentNumber ?? this.documentNumber,
      issuingCountry: issuingCountry ?? this.issuingCountry,
      idIssueDate: idIssueDate ?? this.idIssueDate,
      idExpiryDate: idExpiryDate ?? this.idExpiryDate,
      occupation: occupation ?? this.occupation,
      incomeRange: incomeRange ?? this.incomeRange,
      frontImagePath: frontImagePath ?? this.frontImagePath,
      backImagePath: backImagePath ?? this.backImagePath,
      selfieImagePath: selfieImagePath ?? this.selfieImagePath,
      addressProofImagePath:
          addressProofImagePath ?? this.addressProofImagePath,
      frontImageBytes: frontImageBytes ?? this.frontImageBytes,
      backImageBytes: backImageBytes ?? this.backImageBytes,
      selfieImageBytes: selfieImageBytes ?? this.selfieImageBytes,
      addressProofBytes: addressProofBytes ?? this.addressProofBytes,
      addressProofName: addressProofName ?? this.addressProofName,
      addressProofContentType:
          addressProofContentType ?? this.addressProofContentType,
      livenessVideoPath: livenessVideoPath ?? this.livenessVideoPath,
      livenessVideoBytes: livenessVideoBytes ?? this.livenessVideoBytes,
      livenessVideoContentType:
          livenessVideoContentType ?? this.livenessVideoContentType,
      frontR2Key: clearFrontR2Key ? null : frontR2Key ?? this.frontR2Key,
      backR2Key: clearBackR2Key ? null : backR2Key ?? this.backR2Key,
      selfieR2Key: clearSelfieR2Key ? null : selfieR2Key ?? this.selfieR2Key,
      addressProofR2Key: clearAddressProofR2Key
          ? null
          : addressProofR2Key ?? this.addressProofR2Key,
      livenessVideoR2Key: clearLivenessVideoR2Key
          ? null
          : livenessVideoR2Key ?? this.livenessVideoR2Key,
    );
  }
}

final kycDraftProvider = StateProvider<KycDraft>((ref) => const KycDraft());

/// Shared draft state for Card Order Flow
class CardOrderDraft {
  final double initialTopUpUsd;
  final bool accepted60DayPolicy;
  final String cardHolderName;
  final int phoneCountryCode;
  final String phone;
  final String email;
  final String idempotencyKey;

  const CardOrderDraft({
    this.initialTopUpUsd = 25.0,
    this.accepted60DayPolicy = false,
    this.cardHolderName = '',
    this.phoneCountryCode = 1,
    this.phone = '',
    this.email = '',
    this.idempotencyKey = '',
  });

  CardOrderDraft copyWith({
    double? initialTopUpUsd,
    bool? accepted60DayPolicy,
    String? cardHolderName,
    int? phoneCountryCode,
    String? phone,
    String? email,
    String? idempotencyKey,
  }) {
    return CardOrderDraft(
      initialTopUpUsd: initialTopUpUsd ?? this.initialTopUpUsd,
      accepted60DayPolicy: accepted60DayPolicy ?? this.accepted60DayPolicy,
      cardHolderName: cardHolderName ?? this.cardHolderName,
      phoneCountryCode: phoneCountryCode ?? this.phoneCountryCode,
      phone: phone ?? this.phone,
      email: email ?? this.email,
      idempotencyKey: idempotencyKey ?? this.idempotencyKey,
    );
  }
}

final cardOrderDraftProvider =
    StateProvider<CardOrderDraft>((ref) => const CardOrderDraft());

/// Shared draft state for Internal Transfers & Visa Direct
class TransferDraft {
  final String? recipientId;
  final String? paymentRequestId;
  final String recipientIdentifier;
  final String recipientName;
  final String recipientTag;
  final double amountUsd;
  final String note;
  final String destinationCardNumber;

  const TransferDraft({
    this.recipientId,
    this.paymentRequestId,
    this.recipientIdentifier = '',
    this.recipientName = '',
    this.recipientTag = '',
    this.amountUsd = 0.0,
    this.note = '',
    this.destinationCardNumber = '',
  });

  TransferDraft copyWith({
    String? recipientIdentifier,
    String? recipientName,
    String? recipientTag,
    double? amountUsd,
    String? note,
    String? destinationCardNumber,
  }) {
    return TransferDraft(
      recipientId: recipientId,
      paymentRequestId: paymentRequestId,
      recipientIdentifier: recipientIdentifier ?? this.recipientIdentifier,
      recipientName: recipientName ?? this.recipientName,
      recipientTag: recipientTag ?? this.recipientTag,
      amountUsd: amountUsd ?? this.amountUsd,
      note: note ?? this.note,
      destinationCardNumber:
          destinationCardNumber ?? this.destinationCardNumber,
    );
  }
}

final transferDraftProvider =
    StateProvider<TransferDraft>((ref) => const TransferDraft());

const _prefsStorage = FlutterSecureStorage();
const _themeStorageKey = 'safipay_theme_mode';
const _localeStorageKey = 'safipay_locale';

class ThemeModeNotifier extends StateNotifier<ThemeMode> {
  ThemeModeNotifier() : super(ThemeMode.light) {
    _load();
  }

  Future<void> _load() async {
    try {
      final saved = await _prefsStorage.read(key: _themeStorageKey);
      if (saved == 'dark') {
        state = ThemeMode.dark;
      } else if (saved == 'system') {
        state = ThemeMode.system;
      } else if (saved == 'light') {
        state = ThemeMode.light;
      }
    } catch (_) {}
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    state = mode;
    try {
      final value = switch (mode) {
        ThemeMode.dark => 'dark',
        ThemeMode.system => 'system',
        ThemeMode.light => 'light',
      };
      await _prefsStorage.write(key: _themeStorageKey, value: value);
    } catch (_) {}
  }
}

final themeModeProvider =
    StateNotifierProvider<ThemeModeNotifier, ThemeMode>((ref) {
  return ThemeModeNotifier();
});

class LocaleNotifier extends StateNotifier<String> {
  LocaleNotifier() : super('en') {
    _load();
  }

  Future<void> _load() async {
    // Only English is currently active; ignore any non-English saved preference.
    try {
      final saved = await _prefsStorage.read(key: _localeStorageKey);
      if (saved != null && saved != 'en') {
        AppLocalizations.setLocale('en');
        state = 'en';
      }
    } catch (_) {}
  }

  Future<void> setLocale(String code) async {
    // Keep English active until additional safipay.net languages are enabled.
    AppLocalizations.setLocale('en');
    state = 'en';
    try {
      await _prefsStorage.write(key: _localeStorageKey, value: 'en');
    } catch (_) {}
  }
}

final localeProvider = StateNotifierProvider<LocaleNotifier, String>((ref) {
  return LocaleNotifier();
});

/// Helper to invalidate financial state globally
void refreshAllFinancialData(WidgetRef ref) {
  ref.invalidate(userProfileProvider);
  ref.invalidate(walletSummaryProvider);
  ref.invalidate(stablecoinWalletProvider);
  ref.invalidate(virtualCardsProvider);
  ref.invalidate(pendingThreeDsChallengesProvider);
  ref.invalidate(transactionsProvider);
  ref.invalidate(depositsProvider);
  ref.invalidate(cryptoWithdrawalsProvider);
  ref.invalidate(notificationsProvider);
  ref.invalidate(recipientsProvider);
  ref.invalidate(paymentRequestsProvider);
  ref.invalidate(addressAppealsProvider);
  ref.invalidate(notificationPrefsProvider);
  ref.invalidate(privacySettingsProvider);
  ref.invalidate(securityAuditLogsProvider);
  ref.invalidate(latestKycProvider);
}
