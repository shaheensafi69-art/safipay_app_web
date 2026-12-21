import 'package:safipay_app/shared/models/models.dart';
import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:safipay_app/core/api/supabase_service.dart';

class _Activity extends SupabaseService {
  _Activity(super.client) : super.withClient();
  @override
  User get currentUser => const User(
      id: 'me',
      appMetadata: {},
      userMetadata: {},
      aud: 'authenticated',
      createdAt: '2026-01-01');
}

void main() {
  test('Wallet totals preserve decimal strings and separate pending funds',
      () async {
    final client = SupabaseClient('https://fixture.invalid', 'fixture',
        httpClient: MockClient((request) async {
      final rows = switch (request.url.pathSegments.last) {
        'stripe_funding' => [
            {'created_at': '2026-03-01', 'state': 'credited', 'net': 9400},
            {'created_at': '2026-03-03', 'state': 'review', 'net': 4700},
          ],
        'deposits' => [
            {'created_at': '2026-03-02', 'asset_code': 'USDC'}
          ],
        'user_wallets' => [
            {'available_balance': '100.25'}
          ],
        'wallet_balances' => [
            {
              'asset_code': 'USDT',
              'available_balance': '10.9',
              'pending_balance': 2
            },
            {
              'asset_code': 'USDC',
              'available_balance': 5,
              'pending_balance': '0.5'
            }
          ],
        'virtual_cards' => [
            {'id': 'one', 'status': 'FROZEN'}
          ],
        'cards' => [
            {'id': 'one', 'status': 'ACTIVE'},
            {'id': 'two'}
          ],
        _ => []
      };
      return http.Response(jsonEncode(rows), 200,
          request: request, headers: {'content-type': 'application/json'});
    }));
    addTearDown(client.dispose);
    final service = _Activity(client);
    final history = await service.getDeposits();
    expect(history.first['status'], 'PENDING');
    expect(history[1]['asset_code'], 'USDC');
    expect(history.last['status'], 'COMPLETED');
    expect(history.last['net_credited_usd'], 94);
    final wallet = await service.getWalletSummary();
    expect(wallet.usdAvailable, 100.25);
    expect(wallet.usdtAvailable, 10.9);
    expect(wallet.usdcAvailable, 5);
    expect(wallet.pendingBalance, 2.5);
    final cards = await service.getVirtualCards();
    expect(cards, hasLength(2));
    expect(cards.singleWhere((c) => c.id == 'one').status, 'FROZEN');
    expect(cards.singleWhere((c) => c.id == 'two').isUnknown, isTrue);
    for (final value in ['NaN', 'Infinity', '-Infinity', null, 'bad']) {
      expect(balanceValue(value), 0);
    }
  });

  for (final incoming in [true, false]) {
    test(
        'wallet history scopes rows and counts paid request once, incoming=$incoming',
        () async {
      final requests = <Uri>[];
      final client = SupabaseClient('https://fixture.invalid', 'fixture',
          httpClient: MockClient((request) async {
        requests.add(request.url);
        final rows = switch (request.url.pathSegments.last) {
          'ledger_entries' => [
              {
                'id': 'transfer',
                'entry_type': incoming ? 'CREDIT' : 'DEBIT',
                'category': incoming ? 'P2P_RECEIVE' : 'P2P_SEND',
                'amount': 12.5,
                'metadata': {'request': 'paid'},
                'created_at': '2026-01-02'
              },
              {
                'id': 'deposit',
                'entry_type': 'CREDIT',
                'category': 'CRYPTO_DEPOSIT',
                'amount': 20,
                'created_at': '2026-01-03'
              }
            ],
          'payment_requests' => [
              for (final id in ['paid', 'legacy'])
                {
                  'id': id,
                  'requester_id': incoming ? 'me' : 'other',
                  'amount': 12.5,
                  'created_at': '2026-01-01'
                }
            ],
          _ => []
        };
        return http.Response(jsonEncode(rows), 200,
            request: request, headers: {'content-type': 'application/json'});
      }));
      addTearDown(client.dispose);
      expect(await SupabaseService.withClient(client).getAllTransactions(),
          isEmpty);
      expect(requests, isEmpty);
      final history = await _Activity(client).getAllTransactions();
      final query = requests
          .singleWhere((u) => u.path.endsWith('/ledger_entries'))
          .queryParameters;
      expect(query['account_owner_id'], 'eq.me');
      expect(query['account_code'], 'eq.USER_WALLET');
      expect(history.map((x) => x.id), ['deposit', 'transfer', 'legacy']);
      expect(history.first.isCredit, isTrue);
      expect(history[1].isCredit, incoming);
      expect(history[1].amountUsd, 12.5);
    });
  }
}
