// ==============================================================================
// SAFIPAY SHARED DATA MODELS
// File: lib/shared/models/models.dart
// ==============================================================================

double balanceValue(Object? raw) {
  final value = raw is num ? raw.toDouble() : double.tryParse(raw.toString());
  return value != null && value.isFinite ? value : 0.0;
}

double _parseNum(dynamic v) =>
    v is num ? v.toDouble() : double.tryParse(v?.toString() ?? '') ?? 0.0;

class UserProfile {
  final String id;
  final String safipayTag;
  final String fullName;
  final String? firstName;
  final String? lastName;
  final String email;
  final String? phone;
  final String? dateOfBirth;
  final String countryCode;
  final String? nationality;
  final String? residentialAddress;
  final Map<String, dynamic>? residentialAddressJson;
  final Map<String, dynamic>? billingAddressJson;
  final String? city;
  final String? postalCode;
  final String? occupation;
  final String? incomeRange;
  final String? idType;
  final String? passportOrIdNumber;
  final String? personalNumber;
  final String? idIssueDate;
  final String? idExpiryDate;
  final String? referralCode;
  final String
      kycStatus; // NOT_SUBMITTED, UNVERIFIED, PENDING, APPROVED, REJECTED
  final String? kycRejectionReason;
  final bool isAccountFrozen;
  final bool emailVerified;
  final bool phoneVerified;
  final bool twoFactorEnabled;
  final bool bioLoginEnabled;
  final String? imageUrl;

  const UserProfile({
    required this.id,
    required this.safipayTag,
    required this.fullName,
    this.firstName,
    this.lastName,
    required this.email,
    this.phone,
    this.dateOfBirth,
    this.countryCode = 'AF',
    this.nationality,
    this.residentialAddress,
    this.residentialAddressJson,
    this.billingAddressJson,
    this.city,
    this.postalCode,
    this.occupation,
    this.incomeRange,
    this.idType,
    this.passportOrIdNumber,
    this.personalNumber,
    this.idIssueDate,
    this.idExpiryDate,
    this.referralCode,
    this.kycStatus = 'NOT_SUBMITTED',
    this.kycRejectionReason,
    this.isAccountFrozen = false,
    this.emailVerified = false,
    this.phoneVerified = false,
    this.twoFactorEnabled = false,
    this.bioLoginEnabled = false,
    this.imageUrl,
  });

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    final first = json['first_name']?.toString();
    final last = json['last_name']?.toString();
    final composedName =
        [first, last].where((e) => e != null && e.isNotEmpty).join(' ');
    final resAddrRaw = json['residential_address'];
    final billAddrRaw = json['billing_address'];

    String? formattedAddress;
    if (resAddrRaw is Map<String, dynamic>) {
      formattedAddress = [
        resAddrRaw['street'],
        resAddrRaw['city'],
        resAddrRaw['state'],
        resAddrRaw['country'],
      ].where((e) => e != null && e.toString().isNotEmpty).join(', ');
    } else if (resAddrRaw is String) {
      formattedAddress = resAddrRaw;
    }

    final rawTag =
        (json['safi_tag'] ?? json['safipay_tag'])?.toString() ?? 'safi_user';
    final normalizedTag = rawTag.startsWith('@') ? rawTag.substring(1) : rawTag;

    return UserProfile(
      id: json['id']?.toString() ?? '',
      safipayTag: normalizedTag,
      fullName: json['full_name']?.toString() ??
          (composedName.isNotEmpty ? composedName : 'SafiPay Member'),
      firstName: first,
      lastName: last,
      email: json['email']?.toString() ?? '',
      phone: (json['phone_number'] ?? json['phone'])?.toString(),
      dateOfBirth: json['date_of_birth']?.toString(),
      countryCode:
          (json['country_residence'] ?? json['country_code'])?.toString() ??
              'AF',
      nationality: json['nationality']?.toString(),
      residentialAddress: formattedAddress,
      residentialAddressJson:
          resAddrRaw is Map<String, dynamic> ? resAddrRaw : null,
      billingAddressJson:
          billAddrRaw is Map<String, dynamic> ? billAddrRaw : null,
      city: (resAddrRaw is Map<String, dynamic>
              ? resAddrRaw['city']
              : json['city'])
          ?.toString(),
      postalCode: (resAddrRaw is Map<String, dynamic>
              ? resAddrRaw['postal_code']
              : json['postal_code'])
          ?.toString(),
      occupation: json['occupation']?.toString(),
      incomeRange: json['income_range']?.toString(),
      idType: json['id_type']?.toString(),
      passportOrIdNumber: json['passport_or_id_number']?.toString(),
      personalNumber: json['personal_number']?.toString(),
      idIssueDate: json['id_issue_date']?.toString(),
      idExpiryDate: json['id_expiry_date']?.toString(),
      referralCode: json['referral_code']?.toString(),
      kycStatus: json['kyc_status']?.toString() ?? 'NOT_SUBMITTED',
      kycRejectionReason: json['kyc_rejection_reason']?.toString(),
      isAccountFrozen:
          json['is_blacklisted'] == true || json['is_account_frozen'] == true,
      emailVerified: json['email_verified'] == true,
      phoneVerified: json['phone_verified'] == true,
      twoFactorEnabled: json['two_factor_enabled'] == true,
      bioLoginEnabled: json['bio_login_enabled'] == true,
      imageUrl: json['image_url']?.toString(),
    );
  }

  bool get isKycApproved => kycStatus == 'APPROVED';
}

class WalletSummary {
  final double usdAvailable;
  final double usdtAvailable;
  final double usdcAvailable;
  final double pendingBalance;

  const WalletSummary({
    this.usdAvailable = 0.0,
    this.usdtAvailable = 0.0,
    this.usdcAvailable = 0.0,
    this.pendingBalance = 0.0,
  });

  double get totalUsdValue => usdAvailable + usdtAvailable + usdcAvailable;
}

class VirtualCardModel {
  final String id;
  final String ktapCardId;
  final String last4;
  final String expiryMonth;
  final String expiryYear;
  final String label;
  final String status; // ACTIVE, FROZEN, BLOCKED, EXPIRED, DELETED, CLOSED
  final String? partnerRef;
  final String cardHolderName;
  final double cardBalanceUsd;
  final double cumulative60dVolume;
  final String lastActivityAt;
  final String issuedAt;

  const VirtualCardModel({
    required this.id,
    required this.ktapCardId,
    required this.last4,
    required this.expiryMonth,
    required this.expiryYear,
    required this.label,
    required this.status,
    this.partnerRef,
    this.cardHolderName = 'SAFIPAY MEMBER',
    this.cardBalanceUsd = 0.0,
    required this.cumulative60dVolume,
    required this.lastActivityAt,
    required this.issuedAt,
  });

  factory VirtualCardModel.fromJson(Map<String, dynamic> json) {
    final rawLast4 = json['card_last4']?.toString() ??
        json['last_four']?.toString() ??
        '0000';
    final cleanLast4 = rawLast4.length > 4
        ? rawLast4.substring(rawLast4.length - 4)
        : rawLast4;
    final rawMonth = json['expiry_month']?.toString() ?? '12';
    final cleanMonth = rawMonth.padLeft(2, '0');
    final rawYear = json['expiry_year']?.toString() ?? '2029';
    final cleanYear = rawYear.length == 2 ? '20$rawYear' : rawYear;
    final rawStatus =
        (json['provider_status'] ?? json['status'])?.toString().toUpperCase() ??
            'UNKNOWN';
    const known = {
      'ACTIVE',
      'FROZEN',
      'BLOCKED',
      'EXPIRED',
      'DELETED',
      'CLOSED'
    };
    final normalizedStatus = known.contains(rawStatus) ? rawStatus : 'UNKNOWN';

    return VirtualCardModel(
      id: json['id']?.toString() ?? '',
      ktapCardId: json['ktap_card_id']?.toString() ??
          json['wallester_card_id']?.toString() ??
          json['id']?.toString() ??
          '',
      last4: cleanLast4,
      expiryMonth: cleanMonth,
      expiryYear: cleanYear,
      label: json['card_label']?.toString() ??
          (json['card_brand'] != null
              ? 'SafiPay Platinum ${json['card_brand']}'
              : 'SafiPay Platinum Visa'),
      status: normalizedStatus,
      partnerRef: json['partner_ref']?.toString(),
      cardHolderName: json['card_holder_name']?.toString() ??
          json['cardholder_name']?.toString() ??
          'SAFIPAY MEMBER',
      cardBalanceUsd: _parseNum(json['card_balance_usd']),
      cumulative60dVolume: json['cumulative_60d_volume'] != null
          ? _parseNum(json['cumulative_60d_volume'])
          : _parseNum(json['monthly_spent']),
      lastActivityAt: json['last_activity_at']?.toString() ??
          json['updated_at']?.toString() ??
          json['created_at']?.toString() ??
          '',
      issuedAt:
          json['issued_at']?.toString() ?? json['created_at']?.toString() ?? '',
    );
  }

  VirtualCardModel copyWith({
    double? cardBalanceUsd,
    String? status,
    String? lastActivityAt,
  }) {
    return VirtualCardModel(
      id: id,
      ktapCardId: ktapCardId,
      last4: last4,
      expiryMonth: expiryMonth,
      expiryYear: expiryYear,
      label: label,
      status: status ?? this.status,
      partnerRef: partnerRef,
      cardHolderName: cardHolderName,
      cardBalanceUsd: cardBalanceUsd ?? this.cardBalanceUsd,
      cumulative60dVolume: cumulative60dVolume,
      lastActivityAt: lastActivityAt ?? this.lastActivityAt,
      issuedAt: issuedAt,
    );
  }

  bool get isFrozen => status == 'FROZEN';
  bool get isBlocked => status == 'BLOCKED';
  bool get isExpired => status == 'EXPIRED';
  bool get isClosed => status == 'CLOSED' || status == 'DELETED';
  bool get isActive => status == 'ACTIVE';
  bool get isUnknown => status == 'UNKNOWN';

  double get activityProgress => (cumulative60dVolume / 200.0).clamp(0.0, 1.0);
}

class TransactionModel {
  final String id;
  final String source;
  String get reviewKey => '$source:$id';
  final String referenceId;
  final String title;
  final String
      category; // CARD_PURCHASE, DEPOSIT, TRANSFER, VISA_DIRECT, REFUND, FEE
  final double amountUsd;
  final double feeUsd;
  final bool isCredit;
  final String status; // COMPLETED, PENDING, DECLINED, REVERSED, FAILED
  final String? declineReason;
  final String createdAt;
  final String? merchantMcc;

  const TransactionModel({
    required this.id,
    this.source = '',
    required this.referenceId,
    required this.title,
    required this.category,
    required this.amountUsd,
    this.feeUsd = 0.0,
    required this.isCredit,
    required this.status,
    this.declineReason,
    required this.createdAt,
    this.merchantMcc,
  });

  factory TransactionModel.fromPublicTransaction(
    Map<String, dynamic> json,
    String currentUserId,
  ) {
    final txType = json['transaction_type']?.toString() ?? 'P2P_TRANSFER';
    final counterpartyId = json['counterparty_user_id']?.toString();
    final isIncoming = counterpartyId != null &&
        counterpartyId == currentUserId &&
        json['user_id']?.toString() != currentUserId;

    final isCredit = isIncoming ||
        txType == 'DEPOSIT' ||
        txType == 'REMITTANCE_PAYOUT' ||
        txType == 'REVERSAL';

    final srcAmount = (json['source_amount'] as num?)?.toDouble() ?? 0.0;
    final dstAmount =
        (json['destination_amount'] as num?)?.toDouble() ?? srcAmount;
    final fee = (json['fee_amount'] as num?)?.toDouble() ?? 0.0;
    final counterpartyTag = json['counterparty_tag']?.toString();

    String normalizedCat;
    String defaultTitle;
    switch (txType) {
      case 'P2P_TRANSFER':
        normalizedCat = 'TRANSFER';
        defaultTitle = isIncoming
            ? 'Received${counterpartyTag != null ? ' from @$counterpartyTag' : ' P2P Transfer'}'
            : 'Sent${counterpartyTag != null ? ' to @$counterpartyTag' : ' P2P Transfer'}';
        break;
      case 'CARD_PURCHASE':
        normalizedCat = 'CARD_PURCHASE';
        defaultTitle = 'Virtual Card Purchase';
        break;
      case 'CARD_FEE':
      case 'FEE_CHARGE':
        normalizedCat = 'FEE';
        defaultTitle =
            txType == 'CARD_FEE' ? 'Virtual Card Fee' : 'Platform Fee';
        break;
      case 'DEPOSIT':
      case 'REMITTANCE_PAYOUT':
        normalizedCat = 'DEPOSIT';
        defaultTitle =
            txType == 'DEPOSIT' ? 'Wallet Deposit' : 'Remittance Payout';
        break;
      case 'WITHDRAWAL':
      case 'REMITTANCE_SEND':
        normalizedCat = 'TRANSFER';
        defaultTitle =
            txType == 'REMITTANCE_SEND' ? 'Remittance Transfer' : 'Withdrawal';
        break;
      case 'FX_EXCHANGE':
        normalizedCat = 'EXCHANGE';
        defaultTitle = 'Currency Conversion';
        break;
      case 'REVERSAL':
        normalizedCat = 'REFUND';
        defaultTitle = 'Transaction Reversal';
        break;
      default:
        normalizedCat = 'TRANSFER';
        defaultTitle = txType.replaceAll('_', ' ');
    }

    final rawTitle = json['title']?.toString().trim();
    final title =
        (rawTitle != null && rawTitle.isNotEmpty) ? rawTitle : defaultTitle;

    return TransactionModel(
      id: json['id']?.toString() ?? '',
      source: 'transactions',
      referenceId: json['idempotency_key']?.toString() ??
          'TX-${(json['id']?.toString() ?? '').split('-').first.toUpperCase()}',
      title: title,
      category: normalizedCat,
      amountUsd: isCredit ? dstAmount : srcAmount,
      feeUsd: fee,
      isCredit: isCredit,
      status: json['status']?.toString() ?? 'COMPLETED',
      declineReason: json['description']?.toString(),
      createdAt: json['created_at']?.toString() ?? '',
    );
  }

  factory TransactionModel.fromCardTx(Map<String, dynamic> json) {
    final txType = (json['tx_type'] ?? json['type'] ?? json['event'])
            ?.toString()
            .toUpperCase() ??
        'SETTLEMENT';
    final isDeposit = txType == 'DEPOSIT' ||
        txType == 'CARD_DIRECT_DEPOSIT' ||
        txType == 'CRYPTO_DEPOSIT' ||
        txType == 'TOPUP' ||
        txType == 'CARD_TOPUP' ||
        txType == 'CREDIT';
    final isVisaDirect = txType == 'VISA_DIRECT_DEPOSIT';
    final isRefund = txType == 'REFUND' || txType == 'REVERSAL';
    final isCredit = isDeposit || isVisaDirect || isRefund;

    final rawTitle = (json['merchant_name'] ??
            json['merchant'] ??
            json['description'] ??
            json['title'])
        ?.toString()
        .trim();
    final title = (rawTitle != null && rawTitle.isNotEmpty)
        ? rawTitle
        : (isDeposit
            ? 'Direct Crypto Deposit to Card'
            : 'Card Transaction');

    final amt = json['billing_amount_usd'] != null
        ? _parseNum(json['billing_amount_usd'])
        : (json['amount_usd'] != null
            ? _parseNum(json['amount_usd'])
            : _parseNum(json['amount']));
    final fee = json['safipay_fee_usd'] != null
        ? _parseNum(json['safipay_fee_usd'])
        : _parseNum(json['fee_usd'] ?? json['provider_fee_usd']);

    return TransactionModel(
      id: json['id']?.toString() ?? json['ktap_tx_id']?.toString() ?? '',
      source: 'card_transactions',
      referenceId: json['ktap_tx_id']?.toString() ??
          json['transaction_id']?.toString() ??
          'TX-${json['id']}',
      title: title,
      category: isDeposit
          ? 'CARD_DEPOSIT'
          : (isVisaDirect
              ? 'VISA_DIRECT'
              : (isRefund ? 'REFUND' : 'CARD_PURCHASE')),
      amountUsd: amt.abs(),
      feeUsd: fee.abs(),
      isCredit: isCredit,
      status: json['status']?.toString().toUpperCase() ?? 'COMPLETED',
      declineReason: json['decline_reason']?.toString(),
      createdAt: (json['occurred_at_utc'] ??
              json['occurred_at'] ??
              json['created_at'] ??
              json['datetime'])
          ?.toString() ??
          '',
      merchantMcc: json['mcc']?.toString(),
    );
  }

  factory TransactionModel.fromKtapLedgerEntry(Map<String, dynamic> json) {
    final kind = json['kind']?.toString().toLowerCase() ?? '';
    final accountCode = json['account_code']?.toString().toUpperCase() ?? '';
    final entryType = json['entry_type']?.toString().toUpperCase() ?? 'CREDIT';
    final isDirectDeposit =
        kind == 'funding' || accountCode == 'CARD_DIRECT_DEPOSIT';
    final rawAmt = _parseNum(json['amount_usd']).abs();
    final desc = json['description']?.toString().trim();
    final meta = json['metadata'] is Map
        ? Map<String, dynamic>.from(json['metadata'] as Map)
        : const <String, dynamic>{};
    final token = meta['token']?.toString().toUpperCase();
    final network = meta['network']?.toString().toUpperCase();

    String title;
    if (isDirectDeposit) {
      title = (token != null && network != null)
          ? 'Direct Crypto Deposit ($token • $network)'
          : 'Direct Crypto Deposit to Card';
    } else if (kind == 'card_topup') {
      title = 'Card Top-Up';
    } else if (kind == 'unload') {
      title = 'Card Unload to Wallet';
    } else {
      title = (desc != null && desc.isNotEmpty) ? desc : 'Card Ledger Activity';
    }

    return TransactionModel(
      id: json['id']?.toString() ?? '',
      source: 'ktap_ledger_entries',
      referenceId: json['ktap_reference']?.toString() ??
          json['idempotency_key']?.toString() ??
          'KTAP-${json['id']}',
      title: title,
      category: isDirectDeposit || kind == 'card_topup'
          ? 'CARD_DEPOSIT'
          : (kind == 'refund' ? 'REFUND' : 'CARD_PURCHASE'),
      amountUsd: rawAmt,
      feeUsd: 0.0,
      isCredit: isDirectDeposit || entryType == 'CREDIT' || kind == 'refund',
      status: 'COMPLETED',
      createdAt: (json['provider_created_at'] ?? json['created_at'])
              ?.toString() ??
          '',
    );
  }

  factory TransactionModel.fromLedgerEntry(Map<String, dynamic> json) {
    final cat = json['category']?.toString() ?? 'TRANSFER';
    final entryType = json['entry_type']?.toString() ?? 'DEBIT';
    final meta = json['metadata'] as Map<String, dynamic>? ?? {};

    String title;
    String normalizedCat;
    switch (cat) {
      case 'CRYPTO_DEPOSIT':
        title =
            '${meta['token'] ?? 'USDT'} Deposit (${meta['network'] ?? 'TRC20'})';
        normalizedCat = 'DEPOSIT';
        break;
      case 'P2P_SEND':
        title = 'Sent to @${meta['recipient_tag'] ?? 'user'}';
        normalizedCat = 'TRANSFER';
        break;
      case 'P2P_RECEIVE':
        title = 'Received P2P Transfer';
        normalizedCat = 'TRANSFER';
        break;
      case 'CARD_ISSUANCE':
        title = 'Virtual Visa Card Issuance';
        normalizedCat = 'FEE';
        break;
      case 'CARD_LOAD':
        title = 'Card Top-Up';
        normalizedCat = 'CARD_PURCHASE';
        break;
      case 'CARD_UNLOAD':
        title = 'Card Unload to Wallet';
        normalizedCat = 'DEPOSIT';
        break;
      default:
        title = cat.replaceAll('_', ' ');
        normalizedCat = 'TRANSFER';
    }

    return TransactionModel(
      id: json['id']?.toString() ?? '',
      referenceId: json['tx_group_id']?.toString() ?? '',
      title: title,
      category: normalizedCat,
      amountUsd: balanceValue(json['amount']),
      isCredit: entryType == 'CREDIT',
      status: 'COMPLETED',
      createdAt: json['created_at']?.toString() ?? '',
    );
  }
}

class PlatformSettingsModel {
  final double cardIssuanceFeeUsd;
  final double minInitialCardLoadUsd;
  final double cryptoTopupFeePercent;
  final double visaDirectFeePercent;
  final double fxMarkupPercent;
  final int inactivityMaxDays;
  final double inactivityMinVolumeUsd;
  final double cryptoWithdrawalFeePercent;
  final double cryptoWithdrawalFeeTrc20;
  final double cryptoWithdrawalFeeBep20;
  final double cryptoWithdrawalFeeErc20;

  const PlatformSettingsModel({
    this.cardIssuanceFeeUsd = 8.00,
    this.minInitialCardLoadUsd = 10.00,
    this.cryptoTopupFeePercent = 3.25,
    this.visaDirectFeePercent = 3.50,
    this.fxMarkupPercent = 0.75,
    this.inactivityMaxDays = 60,
    this.inactivityMinVolumeUsd = 200.00,
    this.cryptoWithdrawalFeePercent = 0.50,
    this.cryptoWithdrawalFeeTrc20 = 1.00,
    this.cryptoWithdrawalFeeBep20 = 0.50,
    this.cryptoWithdrawalFeeErc20 = 5.00,
  });

  factory PlatformSettingsModel.fromJson(Map<String, dynamic> json) {
    return PlatformSettingsModel(
      cardIssuanceFeeUsd:
          (json['card_issuance_fee_usd'] as num?)?.toDouble() ?? 8.00,
      minInitialCardLoadUsd:
          (json['min_initial_card_load_usd'] as num?)?.toDouble() ?? 10.00,
      cryptoTopupFeePercent:
          (json['crypto_topup_fee_percent'] as num?)?.toDouble() ?? 3.25,
      visaDirectFeePercent:
          (json['visa_direct_deposit_fee_percent'] as num?)?.toDouble() ?? 3.50,
      fxMarkupPercent: (json['fx_markup_percent'] as num?)?.toDouble() ?? 0.75,
      inactivityMaxDays: (json['inactivity_max_days'] as num?)?.toInt() ?? 60,
      inactivityMinVolumeUsd:
          (json['inactivity_min_volume_usd'] as num?)?.toDouble() ?? 200.00,
      cryptoWithdrawalFeePercent:
          (json['crypto_withdrawal_fee_percent'] as num?)?.toDouble() ?? 0.50,
      cryptoWithdrawalFeeTrc20:
          (json['crypto_withdrawal_network_fee_trc20'] as num?)?.toDouble() ??
              1.00,
      cryptoWithdrawalFeeBep20:
          (json['crypto_withdrawal_network_fee_bep20'] as num?)?.toDouble() ??
              0.50,
      cryptoWithdrawalFeeErc20:
          (json['crypto_withdrawal_network_fee_erc20'] as num?)?.toDouble() ??
              5.00,
    );
  }
}

class NotificationItemModel {
  final String id;
  final String category;
  final String title;
  final String description;
  final String? route;
  final bool isRead;
  final String createdAt;

  const NotificationItemModel({
    required this.id,
    required this.category,
    required this.title,
    required this.description,
    this.route,
    this.isRead = false,
    required this.createdAt,
  });

  factory NotificationItemModel.fromJson(Map<String, dynamic> json) {
    return NotificationItemModel(
      id: json['id']?.toString() ?? '',
      category: json['category']?.toString() ?? 'ACCOUNT',
      title: json['title']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
      route: json['route']?.toString(),
      isRead: json['is_read'] == true,
      createdAt: json['created_at']?.toString() ?? '',
    );
  }
}

class SupportTicketModel {
  final String id;
  final String ticketRef;
  final String subject;
  final String category;
  final String description;
  final String status;
  final String createdAt;

  const SupportTicketModel({
    required this.id,
    required this.ticketRef,
    required this.subject,
    required this.category,
    required this.description,
    required this.status,
    required this.createdAt,
  });

  factory SupportTicketModel.fromJson(Map<String, dynamic> json) {
    return SupportTicketModel(
      id: json['id']?.toString() ?? '',
      ticketRef: json['ticket_ref']?.toString() ?? '',
      subject: json['subject']?.toString() ?? '',
      category: json['category']?.toString() ?? 'GENERAL',
      description: json['description']?.toString() ?? '',
      status: json['status']?.toString() ?? 'OPEN',
      createdAt: json['created_at']?.toString() ?? '',
    );
  }
}

class RecipientModel {
  final String id;
  final String name;
  final String type; // FAMILY, FRIEND, BUSINESS, SAFIPAY
  final String? safiTag;
  final String? email;
  final String? phone;
  final String currency;
  final String country;
  final bool isFavorite;
  final String? avatarUrl;

  const RecipientModel({
    required this.id,
    required this.name,
    required this.type,
    this.safiTag,
    this.email,
    this.phone,
    this.currency = 'USD',
    this.country = 'AF',
    this.isFavorite = false,
    this.avatarUrl,
  });

  factory RecipientModel.fromJson(Map<String, dynamic> json) {
    final rawTag = json['safi_tag']?.toString();
    final cleanTag = rawTag == null
        ? null
        : (rawTag.startsWith('@') ? rawTag.substring(1) : rawTag);
    return RecipientModel(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? 'Recipient',
      type: json['type']?.toString() ?? 'FRIEND',
      safiTag: cleanTag,
      email: json['email']?.toString(),
      phone: json['phone']?.toString(),
      currency: json['currency']?.toString() ?? 'USD',
      country: json['country']?.toString() ?? 'AF',
      isFavorite: json['is_favorite'] == true,
      avatarUrl: json['avatar_url']?.toString() ?? json['image_url']?.toString(),
    );
  }
}

class PaymentRequestModel {
  final String id;
  final String requesterId;
  final String? requesterName;
  final String? requesterSafiTag;
  final String? requesterEmail;
  final String? requesterAvatarUrl;
  final String? payerId;
  final String? payerName;
  final String payerSafiTag;
  final String? payerEmail;
  final String? payerAvatarUrl;
  final double amount;
  final String currency;
  final String? note;
  final String status; // PENDING, PAID, DECLINED, CANCELLED
  final String createdAt;

  const PaymentRequestModel({
    required this.id,
    required this.requesterId,
    this.requesterName,
    this.requesterSafiTag,
    this.requesterEmail,
    this.requesterAvatarUrl,
    this.payerId,
    this.payerName,
    required this.payerSafiTag,
    this.payerEmail,
    this.payerAvatarUrl,
    required this.amount,
    this.currency = 'USD',
    this.note,
    required this.status,
    required this.createdAt,
  });

  factory PaymentRequestModel.fromJson(Map<String, dynamic> json) {
    return PaymentRequestModel(
      id: json['id']?.toString() ?? '',
      requesterId: json['requester_id']?.toString() ?? '',
      requesterName: json['requester_name']?.toString(),
      requesterSafiTag: json['requester_safi_tag']?.toString(),
      requesterEmail: json['requester_email']?.toString(),
      requesterAvatarUrl: json['requester_avatar_url']?.toString(),
      payerId: json['payer_id']?.toString(),
      payerName: json['payer_name']?.toString(),
      payerSafiTag: json['payer_safi_tag']?.toString() ?? '',
      payerEmail: json['payer_email']?.toString(),
      payerAvatarUrl: json['payer_avatar_url']?.toString(),
      amount: balanceValue(json['amount']),
      currency: json['currency']?.toString() ?? 'USD',
      note: json['note']?.toString(),
      status: json['status']?.toString() ?? 'PENDING',
      createdAt: json['created_at']?.toString() ?? '',
    );
  }
}

class AddressAppealModel {
  final String id;
  final String? currentAddress;
  final String requestedStreet;
  final String requestedCity;
  final String? requestedPostalCode;
  final String requestedCountry;
  final String reason;
  final String? proofR2Key;
  final String status; // PENDING, APPROVED, REJECTED
  final String? adminNotes;
  final String createdAt;

  const AddressAppealModel({
    required this.id,
    this.currentAddress,
    required this.requestedStreet,
    required this.requestedCity,
    this.requestedPostalCode,
    required this.requestedCountry,
    required this.reason,
    this.proofR2Key,
    required this.status,
    this.adminNotes,
    required this.createdAt,
  });

  factory AddressAppealModel.fromJson(Map<String, dynamic> json) {
    return AddressAppealModel(
      id: json['id']?.toString() ?? '',
      currentAddress: json['current_address']?.toString(),
      requestedStreet: json['requested_street']?.toString() ?? '',
      requestedCity: json['requested_city']?.toString() ?? '',
      requestedPostalCode: json['requested_postal_code']?.toString(),
      requestedCountry: json['requested_country']?.toString() ?? '',
      reason: json['reason']?.toString() ?? '',
      proofR2Key: json['proof_r2_key']?.toString(),
      status: json['status']?.toString() ?? 'PENDING',
      adminNotes: json['admin_notes']?.toString(),
      createdAt: json['created_at']?.toString() ?? '',
    );
  }
}

class NotificationPrefsModel {
  final bool txAlerts;
  final bool depositTransferAlerts;
  final bool cardLifecycleAlerts;
  final bool securityAlerts;
  final bool accountNotices;
  final bool pushEnabled;
  final bool emailEnabled;

  const NotificationPrefsModel({
    this.txAlerts = true,
    this.depositTransferAlerts = true,
    this.cardLifecycleAlerts = true,
    this.securityAlerts = true,
    this.accountNotices = true,
    this.pushEnabled = true,
    this.emailEnabled = true,
  });

  factory NotificationPrefsModel.fromJson(Map<String, dynamic> json) {
    return NotificationPrefsModel(
      txAlerts: json['tx_alerts'] != false,
      depositTransferAlerts: json['deposit_transfer_alerts'] != false,
      cardLifecycleAlerts: json['card_lifecycle_alerts'] != false,
      securityAlerts: json['security_alerts'] != false,
      accountNotices: json['account_notices'] != false,
      pushEnabled: json['push_enabled'] != false,
      emailEnabled: json['email_enabled'] != false,
    );
  }

  NotificationPrefsModel copyWith({
    bool? txAlerts,
    bool? depositTransferAlerts,
    bool? cardLifecycleAlerts,
    bool? securityAlerts,
    bool? accountNotices,
    bool? pushEnabled,
    bool? emailEnabled,
  }) {
    return NotificationPrefsModel(
      txAlerts: txAlerts ?? this.txAlerts,
      depositTransferAlerts:
          depositTransferAlerts ?? this.depositTransferAlerts,
      cardLifecycleAlerts: cardLifecycleAlerts ?? this.cardLifecycleAlerts,
      securityAlerts: securityAlerts ?? this.securityAlerts,
      accountNotices: accountNotices ?? this.accountNotices,
      pushEnabled: pushEnabled ?? this.pushEnabled,
      emailEnabled: emailEnabled ?? this.emailEnabled,
    );
  }
}

class PrivacySettingsModel {
  final bool searchableByTag;
  final bool searchableByEmail;
  final bool searchableByPhone;
  final bool showAvatarInP2p;
  final bool hideAmountsInNotifications;
  final bool analyticsOptIn;
  final String? lastExportRequestedAt;

  const PrivacySettingsModel({
    this.searchableByTag = true,
    this.searchableByEmail = true,
    this.searchableByPhone = true,
    this.showAvatarInP2p = true,
    this.hideAmountsInNotifications = false,
    this.analyticsOptIn = false,
    this.lastExportRequestedAt,
  });

  factory PrivacySettingsModel.fromJson(Map<String, dynamic> json) {
    return PrivacySettingsModel(
      searchableByTag: json['searchable_by_tag'] != false,
      searchableByEmail: json['searchable_by_email'] != false,
      searchableByPhone: json['searchable_by_phone'] != false,
      showAvatarInP2p: json['show_avatar_in_p2p'] != false,
      hideAmountsInNotifications: json['hide_amounts_in_notifications'] == true,
      analyticsOptIn: json['analytics_opt_in'] == true,
      lastExportRequestedAt: json['last_export_requested_at']?.toString(),
    );
  }

  PrivacySettingsModel copyWith({
    bool? searchableByTag,
    bool? searchableByEmail,
    bool? searchableByPhone,
    bool? showAvatarInP2p,
    bool? hideAmountsInNotifications,
    bool? analyticsOptIn,
    String? lastExportRequestedAt,
  }) {
    return PrivacySettingsModel(
      searchableByTag: searchableByTag ?? this.searchableByTag,
      searchableByEmail: searchableByEmail ?? this.searchableByEmail,
      searchableByPhone: searchableByPhone ?? this.searchableByPhone,
      showAvatarInP2p: showAvatarInP2p ?? this.showAvatarInP2p,
      hideAmountsInNotifications:
          hideAmountsInNotifications ?? this.hideAmountsInNotifications,
      analyticsOptIn: analyticsOptIn ?? this.analyticsOptIn,
      lastExportRequestedAt:
          lastExportRequestedAt ?? this.lastExportRequestedAt,
    );
  }
}

class SecurityAuditLogModel {
  final String id;
  final String eventType;
  final String severity;
  final String? deviceName;
  final String? deviceModel;
  final String? osVersion;
  final String? deviceCategory;
  final String? deviceId;
  final String? ipAddress;
  final String? countryCode;
  final String? countryName;
  final String? city;
  final String? isp;
  final String? lastSeenAt;
  final String createdAt;

  const SecurityAuditLogModel({
    required this.id,
    required this.eventType,
    this.severity = 'INFO',
    this.deviceName,
    this.deviceModel,
    this.osVersion,
    this.deviceCategory,
    this.deviceId,
    this.ipAddress,
    this.countryCode,
    this.countryName,
    this.city,
    this.isp,
    this.lastSeenAt,
    required this.createdAt,
  });

  bool get isDesktop {
    final cat = (deviceCategory ?? '').toLowerCase();
    if (cat == 'desktop') return true;
    final lower = '${deviceModel ?? ''} ${deviceName ?? ''} ${osVersion ?? ''}'.toLowerCase();
    return lower.contains('macos') ||
        lower.contains('windows') ||
        lower.contains('linux') ||
        lower.contains('macbook') ||
        lower.contains('imac') ||
        lower.contains('chrome') ||
        lower.contains('safari') ||
        lower.contains('firefox') ||
        lower.contains('edge') ||
        lower.contains('web');
  }

  bool get isTablet {
    final cat = (deviceCategory ?? '').toLowerCase();
    if (cat == 'tablet') return true;
    final lower = '${deviceModel ?? ''} ${deviceName ?? ''}'.toLowerCase();
    return lower.contains('ipad') ||
        lower.contains('tablet') ||
        lower.contains('tab ') ||
        lower.contains('sm-x') ||
        lower.contains('sm-t');
  }

  factory SecurityAuditLogModel.fromJson(Map<String, dynamic> json) {
    final meta = json['metadata'] as Map<String, dynamic>? ?? const {};
    return SecurityAuditLogModel(
      id: json['id']?.toString() ?? '',
      eventType: json['event_type']?.toString() ?? 'SESSION_ACTIVE',
      severity: json['severity']?.toString() ?? 'INFO',
      deviceName:
          json['device_name']?.toString() ?? meta['device_name']?.toString(),
      deviceModel:
          meta['device_model']?.toString() ?? json['device_name']?.toString(),
      osVersion: meta['os_version']?.toString(),
      deviceCategory: meta['device_category']?.toString(),
      deviceId: json['device_id']?.toString() ?? meta['device_id']?.toString(),
      ipAddress:
          json['ip_address']?.toString() ?? meta['ip_address']?.toString(),
      countryCode: meta['country_code']?.toString(),
      countryName: meta['country_name']?.toString(),
      city: meta['city']?.toString(),
      isp: meta['isp']?.toString(),
      lastSeenAt: meta['last_seen_at']?.toString(),
      createdAt: json['created_at']?.toString() ?? '',
    );
  }
}

class SupportChatThreadModel {
  final String id;
  final String subject;
  final String status;
  final String? assignedAdminName;
  final String? lastMessagePreview;
  final String updatedAt;

  const SupportChatThreadModel({
    required this.id,
    required this.subject,
    required this.status,
    this.assignedAdminName,
    this.lastMessagePreview,
    required this.updatedAt,
  });

  factory SupportChatThreadModel.fromJson(Map<String, dynamic> json) {
    return SupportChatThreadModel(
      id: json['id']?.toString() ?? '',
      subject: json['subject']?.toString() ?? 'Live Concierge Support',
      status: json['status']?.toString() ?? 'OPEN',
      assignedAdminName: json['assigned_admin_name']?.toString(),
      lastMessagePreview: json['last_message_preview']?.toString(),
      updatedAt: json['updated_at']?.toString() ?? '',
    );
  }
}

class SupportChatMessageModel {
  final String id;
  final String threadId;
  final String senderRole; // USER, ADMIN, SYSTEM
  final String senderName;
  final String message;
  final String? attachmentR2Key;
  final String? attachmentName;
  final String? attachmentMime;
  final bool isRead;
  final String createdAt;

  const SupportChatMessageModel({
    required this.id,
    required this.threadId,
    required this.senderRole,
    required this.senderName,
    required this.message,
    this.attachmentR2Key,
    this.attachmentName,
    this.attachmentMime,
    this.isRead = false,
    required this.createdAt,
  });

  bool get hasAttachment =>
      attachmentR2Key != null && attachmentR2Key!.trim().isNotEmpty;

  factory SupportChatMessageModel.fromJson(Map<String, dynamic> json) {
    return SupportChatMessageModel(
      id: json['id']?.toString() ?? '',
      threadId: json['thread_id']?.toString() ?? '',
      senderRole: json['sender_role']?.toString() ?? 'USER',
      senderName: json['sender_name']?.toString() ?? 'SafiPay',
      message: json['message']?.toString() ?? '',
      attachmentR2Key: json['attachment_r2_key']?.toString(),
      attachmentName: json['attachment_name']?.toString(),
      attachmentMime: json['attachment_mime']?.toString(),
      isRead: json['is_read'] == true,
      createdAt: json['created_at']?.toString() ?? '',
    );
  }
}

class CryptoWithdrawalModel {
  final String id;
  final String referenceCode;
  final String assetCode; // USDT, USDC
  final String network; // TRC20, BEP20, ERC20
  final String destinationAddress;
  final double grossAmountUsd;
  final double networkFeeUsd;
  final double safipayFeeUsd;
  final double netCryptoSent;
  final String? txHash;
  final String status; // PENDING, PROCESSING, COMPLETED, FAILED, CANCELLED
  final String? note;
  final String createdAt;

  const CryptoWithdrawalModel({
    required this.id,
    required this.referenceCode,
    required this.assetCode,
    required this.network,
    required this.destinationAddress,
    required this.grossAmountUsd,
    required this.networkFeeUsd,
    required this.safipayFeeUsd,
    required this.netCryptoSent,
    this.txHash,
    required this.status,
    this.note,
    required this.createdAt,
  });

  factory CryptoWithdrawalModel.fromJson(Map<String, dynamic> json) {
    return CryptoWithdrawalModel(
      id: json['id']?.toString() ?? '',
      referenceCode: json['reference_code']?.toString() ?? '',
      assetCode: json['asset_code']?.toString() ?? 'USDT',
      network: json['network']?.toString() ?? 'TRC20',
      destinationAddress: json['destination_address']?.toString() ?? '',
      grossAmountUsd: (json['gross_amount_usd'] as num?)?.toDouble() ?? 0.0,
      networkFeeUsd: (json['network_fee_usd'] as num?)?.toDouble() ?? 0.0,
      safipayFeeUsd: (json['safipay_fee_usd'] as num?)?.toDouble() ?? 0.0,
      netCryptoSent: (json['net_crypto_sent'] as num?)?.toDouble() ?? 0.0,
      txHash: json['tx_hash']?.toString(),
      status: json['status']?.toString() ?? 'PENDING',
      note: json['note']?.toString(),
      createdAt: json['created_at']?.toString() ?? '',
    );
  }
}

class ThreeDsChallengeModel {
  final String id;
  final String challengeCode;
  final String eventId;
  final String cardId;
  final String ktapCardId;
  final String merchant;
  final String? merchantCountry;
  final double amount;
  final String currency;
  final bool autoApproved;
  final String decision; // PENDING, APPROVED, DECLINED, EXPIRED, AUTO_APPROVED
  final String occurredAt;
  final String expiresAt;

  const ThreeDsChallengeModel({
    required this.id,
    required this.challengeCode,
    required this.eventId,
    required this.cardId,
    required this.ktapCardId,
    required this.merchant,
    this.merchantCountry,
    required this.amount,
    required this.currency,
    required this.autoApproved,
    required this.decision,
    required this.occurredAt,
    required this.expiresAt,
  });

  factory ThreeDsChallengeModel.fromJson(Map<String, dynamic> json) {
    return ThreeDsChallengeModel(
      id: json['id']?.toString() ?? '',
      challengeCode: json['challenge_code']?.toString() ?? '',
      eventId: json['event_id']?.toString() ?? '',
      cardId: json['card_id']?.toString() ?? '',
      ktapCardId: json['ktap_card_id']?.toString() ?? '',
      merchant: json['merchant']?.toString() ?? 'Online Merchant',
      merchantCountry: json['merchant_country']?.toString(),
      amount: balanceValue(json['amount']),
      currency: json['currency']?.toString() ?? 'USD',
      autoApproved: json['auto_approved'] as bool? ?? false,
      decision: json['decision']?.toString().toUpperCase() ?? 'PENDING',
      occurredAt: json['occurred_at']?.toString() ??
          json['created_at']?.toString() ??
          '',
      expiresAt: json['expires_at']?.toString() ?? '',
    );
  }

  bool get isExpired {
    final dt = DateTime.tryParse(expiresAt);
    if (dt == null) return decision == 'EXPIRED';
    return decision == 'EXPIRED' || DateTime.now().toUtc().isAfter(dt.toUtc());
  }

  bool get isPendingAction =>
      decision == 'PENDING' && !autoApproved && !isExpired;
}

class StablecoinAssetModel {
  final String symbol; // USDT | USDC
  final String networkKey; // TRON | POLYGON
  final String networkDisplayName;
  final String standard; // TRC-20 | ERC-20
  final String contractAddress;
  final int decimals;
  final int requiredConfirmations;
  final String minDeposit;
  final String minWithdrawal;
  final String? depositAddress;
  final String availableBalance;
  final String pendingBalance;
  final String reservedBalance;
  final String? explorerAddressUrl;

  const StablecoinAssetModel({
    required this.symbol,
    required this.networkKey,
    required this.networkDisplayName,
    required this.standard,
    required this.contractAddress,
    this.decimals = 6,
    required this.requiredConfirmations,
    this.minDeposit = '5.000000',
    this.minWithdrawal = '10.000000',
    this.depositAddress,
    this.availableBalance = '0.000000',
    this.pendingBalance = '0.000000',
    this.reservedBalance = '0.000000',
    this.explorerAddressUrl,
  });

  factory StablecoinAssetModel.defaults(String symbol) {
    final upper = symbol.toUpperCase() == 'USDC' ? 'USDC' : 'USDT';
    if (upper == 'USDC') {
      return const StablecoinAssetModel(
        symbol: 'USDC',
        networkKey: 'POLYGON',
        networkDisplayName: 'Polygon PoS (Native USDC)',
        standard: 'ERC-20',
        contractAddress: '0x3c499c542cef5e3811e1192ce70d8cc03d5c3359',
        requiredConfirmations: 64,
      );
    }
    return const StablecoinAssetModel(
      symbol: 'USDT',
      networkKey: 'TRON',
      networkDisplayName: 'TRON (TRC-20)',
      standard: 'TRC-20',
      contractAddress: 'TR7NHqjeKQxGTCi8q8ZY4pL8otSzgjLj6t',
      requiredConfirmations: 19,
    );
  }

  factory StablecoinAssetModel.fromJson(Map<String, dynamic> json) {
    final symbol = json['symbol']?.toString().toUpperCase() ?? 'USDT';
    final fallback = StablecoinAssetModel.defaults(symbol);
    final rawAddr = json['depositAddress']?.toString().trim();
    return StablecoinAssetModel(
      symbol: symbol,
      networkKey:
          json['networkKey']?.toString().toUpperCase() ?? fallback.networkKey,
      networkDisplayName:
          json['networkDisplayName']?.toString() ?? fallback.networkDisplayName,
      standard: json['standard']?.toString() ?? fallback.standard,
      contractAddress:
          json['contractAddress']?.toString() ?? fallback.contractAddress,
      decimals: (json['decimals'] as num?)?.toInt() ?? 6,
      requiredConfirmations: (json['requiredConfirmations'] as num?)?.toInt() ??
          fallback.requiredConfirmations,
      minDeposit: json['minDeposit']?.toString() ?? fallback.minDeposit,
      minWithdrawal:
          json['minWithdrawal']?.toString() ?? fallback.minWithdrawal,
      depositAddress: (rawAddr != null && rawAddr.isNotEmpty) ? rawAddr : null,
      availableBalance: json['availableBalance']?.toString() ?? '0.000000',
      pendingBalance: json['pendingBalance']?.toString() ?? '0.000000',
      reservedBalance: json['reservedBalance']?.toString() ?? '0.000000',
      explorerAddressUrl: json['explorerAddressUrl']?.toString(),
    );
  }

  double get availableDouble => balanceValue(availableBalance);
  double get pendingDouble => balanceValue(pendingBalance);
  double get reservedDouble => balanceValue(reservedBalance);
  bool get hasPermanentAddress =>
      depositAddress != null && depositAddress!.isNotEmpty;
}

class StablecoinWalletOverviewModel {
  final String environment; // testnet | mainnet
  final String provisioningStatus; // ACTIVE | PENDING
  final String? provisioningNote;
  final StablecoinAssetModel usdt;
  final StablecoinAssetModel usdc;
  final List<Map<String, dynamic>> deposits;
  final List<Map<String, dynamic>> withdrawals;
  final List<Map<String, dynamic>> transactions;

  const StablecoinWalletOverviewModel({
    required this.environment,
    required this.provisioningStatus,
    this.provisioningNote,
    required this.usdt,
    required this.usdc,
    this.deposits = const [],
    this.withdrawals = const [],
    this.transactions = const [],
  });

  factory StablecoinWalletOverviewModel.pendingFallback({String? note}) {
    return StablecoinWalletOverviewModel(
      environment: 'testnet',
      provisioningStatus: 'PENDING',
      provisioningNote: note,
      usdt: StablecoinAssetModel.defaults('USDT'),
      usdc: StablecoinAssetModel.defaults('USDC'),
    );
  }

  factory StablecoinWalletOverviewModel.fromJson(Map<String, dynamic> json) {
    final assets = (json['assets'] as Map?)?.cast<String, dynamic>() ?? {};
    final usdtMap = (assets['USDT'] as Map?)?.cast<String, dynamic>();
    final usdcMap = (assets['USDC'] as Map?)?.cast<String, dynamic>();
    return StablecoinWalletOverviewModel(
      environment: json['environment']?.toString() ?? 'testnet',
      provisioningStatus:
          json['provisioningStatus']?.toString().toUpperCase() ?? 'PENDING',
      provisioningNote: json['provisioningNote']?.toString(),
      usdt: usdtMap != null
          ? StablecoinAssetModel.fromJson(usdtMap)
          : StablecoinAssetModel.defaults('USDT'),
      usdc: usdcMap != null
          ? StablecoinAssetModel.fromJson(usdcMap)
          : StablecoinAssetModel.defaults('USDC'),
      deposits: ((json['deposits'] as List?) ?? const [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList(),
      withdrawals: ((json['withdrawals'] as List?) ?? const [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList(),
      transactions: ((json['transactions'] as List?) ?? const [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList(),
    );
  }

  StablecoinAssetModel forAsset(String assetSymbol) {
    return assetSymbol.toUpperCase() == 'USDC' ? usdc : usdt;
  }

  double get totalAvailable => usdt.availableDouble + usdc.availableDouble;
  double get totalPending => usdt.pendingDouble + usdc.pendingDouble;
}
