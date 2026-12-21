import 'package:flutter_test/flutter_test.dart';
import 'package:safipay_app/shared/models/models.dart';

void main() {
  test('transaction history preserves direction, source and fees', () {
    const categories = {
      'P2P_TRANSFER': 'TRANSFER',
      'CARD_PURCHASE': 'CARD_PURCHASE',
      'CARD_FEE': 'FEE',
      'FEE_CHARGE': 'FEE',
      'DEPOSIT': 'DEPOSIT',
      'REMITTANCE_PAYOUT': 'DEPOSIT',
      'WITHDRAWAL': 'TRANSFER',
      'REMITTANCE_SEND': 'TRANSFER',
      'FX_EXCHANGE': 'EXCHANGE',
      'REVERSAL': 'REFUND',
      'OTHER_EVENT': 'TRANSFER'
    };
    for (final e in categories.entries) {
      final tx = TransactionModel.fromPublicTransaction({
        'transaction_type': e.key,
        'id': 'ab-123',
        'user_id': 'me',
        'source_amount': 25.5,
        'destination_amount': 24,
        'fee_amount': 1.5,
        'counterparty_tag': 'other',
        'status': 'COMPLETED',
      }, 'me');
      final credit =
          ['DEPOSIT', 'REMITTANCE_PAYOUT', 'REVERSAL'].contains(e.key);
      expect(tx.category, e.value, reason: e.key);
      expect(tx.amountUsd, credit ? 24 : 25.5);
      expect(tx.feeUsd, 1.5);
      expect(tx.isCredit, credit);
      expect(tx.reviewKey, 'transactions:ab-123');
      expect(tx.referenceId, 'TX-AB');
      expect(tx.title, isNotEmpty);
    }
    final incoming = TransactionModel.fromPublicTransaction({
      'user_id': 'sender',
      'counterparty_user_id': 'me',
      'source_amount': 55,
      'counterparty_tag': 'friend'
    }, 'me');
    expect(incoming.isCredit, isTrue);
    expect(incoming.title, contains('@friend'));
    expect(incoming.amountUsd, 55);
  });

  test(
      'deposits, charges, fees and transfers keep the correct ledger direction',
      () {
    for (final e in {
      'P2P_SEND': 'TRANSFER',
      'P2P_RECEIVE': 'TRANSFER',
      'CARD_LOAD': 'CARD_PURCHASE',
      'CARD_UNLOAD': 'DEPOSIT',
      'CARD_ISSUANCE': 'FEE',
      'CRYPTO_DEPOSIT': 'DEPOSIT',
      'OTHER': 'TRANSFER'
    }.entries) {
      final transaction = TransactionModel.fromLedgerEntry({
        'id': 'entry',
        'tx_group_id': 'reference',
        'category': e.key,
        'amount': 80,
        'entry_type': 'CREDIT',
        'metadata': {
          'network': 'POLYGON',
          'token': 'USDC',
          'recipient_tag': 'merchant'
        }
      });
      expect(transaction.referenceId, 'reference');
      expect(transaction.amountUsd, 80);
      expect(transaction.category, e.value);
      expect(transaction.isCredit, isTrue);
      if (e.key == 'CRYPTO_DEPOSIT') {
        expect(transaction.title, contains('USDC'));
      }
    }
    for (final type in ['REFUND', 'VISA_DIRECT_DEPOSIT', 'SETTLEMENT']) {
      final row = TransactionModel.fromCardTx({
        'id': 'a',
        'tx_type': type,
        'billing_amount_usd': 11,
        'safipay_fee_usd': 0.15
      });
      expect(row.isCredit, type != 'SETTLEMENT');
      expect(row.amountUsd, 11);
      expect(row.feeUsd, 0.15);
      expect(row.source, 'card_transactions');
    }
  });

  test('card state and expiry normalization', () {
    for (final state in [
      'ACTIVE',
      'BLOCKED',
      'FROZEN',
      'DELETED',
      'EXPIRED',
      'CLOSED',
      'PENDING'
    ]) {
      final card = VirtualCardModel.fromJson({
        'id': 'a',
        'last_four': '******1234',
        'expiry_month': 8,
        'expiry_year': '29',
        'provider_status': state.toLowerCase(),
        'status': 'ACTIVE'
      });
      expect(card.last4, '1234');
      expect(card.expiryMonth, '08');
      expect(card.expiryYear, '2029');
      expect(card.isClosed, ['CLOSED', 'DELETED'].contains(state));
      expect(card.isBlocked, state == 'BLOCKED');
      expect(card.isFrozen, state == 'FROZEN');
      expect(card.isActive, state == 'ACTIVE');
      expect(card.isExpired, state == 'EXPIRED');
      expect(card.isUnknown, state == 'PENDING');
      expect(card.activityProgress, 0);
    }
  });

  test(
      '3DS never offers an expired, decided or automatically approved challenge',
      () {
    final future =
        DateTime.now().toUtc().add(const Duration(hours: 1)).toIso8601String();
    for (final row in [
      {'expires_at': '2000-01-01T00:00:00Z'},
      {'expires_at': future, 'decision': 'declined'},
      {'expires_at': future, 'auto_approved': true},
    ]) {
      expect(ThreeDsChallengeModel.fromJson(row).isPendingAction, isFalse);
    }
    expect(
        ThreeDsChallengeModel.fromJson(
            {'expires_at': future, 'decision': 'pending'}).isPendingAction,
        isTrue);
  });

  test('stablecoin overview keeps pending and reserved balances separate', () {
    final w = StablecoinWalletOverviewModel.fromJson({
      'assets': {
        'USDT': {
          'symbol': 'USDT',
          'availableBalance': '10.250000',
          'pendingBalance': '1',
          'reservedBalance': '4',
          'depositAddress': ' Ttest '
        },
        'USDC': {
          'symbol': 'USDC',
          'availableBalance': '3.750000',
          'pendingBalance': '2',
          'depositAddress': ' '
        },
      },
      'deposits': [
        {'id': 'd'}
      ],
      'withdrawals': [
        {'id': 'w'}
      ],
      'transactions': [
        {'id': 't'}
      ],
    });
    expect(w.totalAvailable, 14);
    expect(w.totalPending, 3);
    expect(w.forAsset('usdc').hasPermanentAddress, isFalse);
    expect(w.forAsset('USDT').hasPermanentAddress, isTrue);
    expect(w.usdt.reservedDouble, 4);
    expect(w.deposits.single['id'], 'd');
    expect(w.withdrawals.single['id'], 'w');
    expect(w.transactions.single['id'], 't');
    expect(StablecoinWalletOverviewModel.pendingFallback().totalAvailable, 0);
    expect(StablecoinWalletOverviewModel.fromJson({}).totalPending, 0);
  });

  test('fees, requested USD amount and crypto withdrawal reconciliation', () {
    final settings = PlatformSettingsModel.fromJson({
      'crypto_topup_fee_percent': 0,
      'crypto_withdrawal_fee_percent': 0.5,
      'visa_direct_deposit_fee_percent': 0
    });
    expect(settings.cryptoTopupFeePercent, 0);
    expect(settings.visaDirectFeePercent, 0);
    final wd = CryptoWithdrawalModel.fromJson({
      'gross_amount_usd': 20,
      'network_fee_usd': 1,
      'safipay_fee_usd': 0.10,
      'net_crypto_sent': 18.9,
      'reference_code': 'CW-1'
    });
    expect(wd.grossAmountUsd,
        closeTo(wd.netCryptoSent + wd.networkFeeUsd + wd.safipayFeeUsd, 1e-8));
    expect(wd.grossAmountUsd * settings.cryptoWithdrawalFeePercent / 100,
        wd.safipayFeeUsd);
    final req = PaymentRequestModel.fromJson(
        {'payer_id': 'a', 'requester_id': 'b', 'amount': 23.45});
    expect(req.status, 'PENDING');
    expect(req.payerId, 'a');
    expect(req.currency, 'USD');
    expect(req.amount, 23.45);
  });

  test('security preferences and account locks survive decoding', () {
    final prefs = NotificationPrefsModel.fromJson(
        {'tx_alerts': false, 'email_enabled': false});
    expect(prefs.copyWith(pushEnabled: false).txAlerts, isFalse);
    expect(prefs.copyWith(txAlerts: true).emailEnabled, isFalse);
    final privacy = PrivacySettingsModel.fromJson(
        {'searchable_by_email': false, 'analytics_opt_in': false});
    expect(privacy.copyWith(hideAmountsInNotifications: true).searchableByEmail,
        isFalse);
    expect(privacy.copyWith().analyticsOptIn, isFalse);
    for (final key in ['is_blacklisted', 'is_account_frozen']) {
      final profile = UserProfile.fromJson({
        key: true,
        'first_name': 'Test',
        'last_name': 'User',
        'residential_address': {'city': 'Kabul', 'postal_code': '1001'}
      });
      expect(profile.isAccountFrozen, isTrue);
      expect(profile.city, 'Kabul');
    }
  });
}
