// ==============================================================================
// SAFIPAY RIVERPOD STATE PROVIDERS
// File: lib/shared/services/app_providers.dart
// ==============================================================================

import 'package:flutter_riverpod/flutter_riverpod.dart';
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

final virtualCardsProvider = FutureProvider<List<VirtualCardModel>>((ref) async {
  return ref.read(supabaseServiceProvider).getVirtualCards();
});

final pendingThreeDsChallengesProvider =
    FutureProvider<List<ThreeDsChallengeModel>>((ref) async {
  return ref.read(supabaseServiceProvider).getThreeDsChallenges();
});

final transactionsProvider = FutureProvider<List<TransactionModel>>((ref) async {
  return ref.read(supabaseServiceProvider).getAllTransactions();
});

final depositsProvider = FutureProvider<List<Map<String, dynamic>>>((ref) async {
  return ref.read(supabaseServiceProvider).getDeposits();
});

final cryptoWithdrawalsProvider = FutureProvider<List<CryptoWithdrawalModel>>((ref) async {
  return ref.read(supabaseServiceProvider).getCryptoWithdrawals();
});

final platformSettingsProvider = FutureProvider<PlatformSettingsModel>((ref) async {
  return ref.read(supabaseServiceProvider).getPlatformSettings();
});

final notificationsProvider = FutureProvider<List<NotificationItemModel>>((ref) async {
  return ref.read(supabaseServiceProvider).getNotifications();
});

final supportTicketsProvider = FutureProvider<List<SupportTicketModel>>((ref) async {
  return ref.read(supabaseServiceProvider).getSupportTickets();
});

final supportChatThreadsProvider = FutureProvider<List<SupportChatThreadModel>>((ref) async {
  return ref.read(supabaseServiceProvider).getSupportChatThreads();
});

final recipientsProvider = FutureProvider<List<RecipientModel>>((ref) async {
  return ref.read(supabaseServiceProvider).getRecipients();
});

final paymentRequestsProvider = FutureProvider<List<PaymentRequestModel>>((ref) async {
  return ref.read(supabaseServiceProvider).getPaymentRequests();
});

final addressAppealsProvider = FutureProvider<List<AddressAppealModel>>((ref) async {
  return ref.read(supabaseServiceProvider).getAddressAppeals();
});

final notificationPrefsProvider = FutureProvider<NotificationPrefsModel>((ref) async {
  return ref.read(supabaseServiceProvider).getNotificationPrefs();
});

final privacySettingsProvider = FutureProvider<PrivacySettingsModel>((ref) async {
  return ref.read(supabaseServiceProvider).getPrivacySettings();
});

final securityAuditLogsProvider = FutureProvider<List<SecurityAuditLogModel>>((ref) async {
  return ref.read(supabaseServiceProvider).getSecurityAuditLogs();
});

final latestKycProvider = FutureProvider<Map<String, dynamic>?>((ref) async {
  return ref.read(supabaseServiceProvider).getLatestKycVerification();
});

final deviceNetworkInfoProvider = FutureProvider<DeviceNetworkInfo>((ref) async {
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
  final String documentType; // AFGHAN_PASSPORT, RESIDENCY_PERMIT, NATIONAL_ID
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

final cardOrderDraftProvider = StateProvider<CardOrderDraft>((ref) => const CardOrderDraft());

/// Shared draft state for Internal Transfers & Visa Direct
class TransferDraft {
  final String recipientIdentifier;
  final String recipientName;
  final String recipientTag;
  final double amountUsd;
  final String note;
  final String destinationCardNumber;

  const TransferDraft({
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
      recipientIdentifier: recipientIdentifier ?? this.recipientIdentifier,
      recipientName: recipientName ?? this.recipientName,
      recipientTag: recipientTag ?? this.recipientTag,
      amountUsd: amountUsd ?? this.amountUsd,
      note: note ?? this.note,
      destinationCardNumber: destinationCardNumber ?? this.destinationCardNumber,
    );
  }
}

final transferDraftProvider = StateProvider<TransferDraft>((ref) => const TransferDraft());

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
