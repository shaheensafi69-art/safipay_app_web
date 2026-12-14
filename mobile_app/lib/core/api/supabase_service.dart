// ==============================================================================
// SAFIPAY CORE API GATEWAY (SUPABASE + EDGE FUNCTIONS + CLOUDFLARE R2)
// File: lib/core/api/supabase_service.dart
// ==============================================================================

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../app/constants/app_config.dart';
import '../../shared/models/models.dart';
import '../errors/app_exception.dart';
import '../network/device_network_service.dart';

class SupabaseService {
  SupabaseService._internal();
  static final SupabaseService _instance = SupabaseService._internal();
  factory SupabaseService() => _instance;

  SupabaseClient get client => Supabase.instance.client;
  User? get currentUser {
    try {
      return Supabase.instance.client.auth.currentUser;
    } catch (_) {
      return null;
    }
  }

  bool get isAuthenticated => currentUser != null;

  Map<String, String> _authHeaders() {
    final token = client.auth.currentSession?.accessToken ?? '';
    return {
      'Content-Type': 'application/json',
      'Authorization': 'Bearer $token',
      'apikey': AppConfig.supabaseAnonKey.isNotEmpty
          ? AppConfig.supabaseAnonKey
          : AppConfig.supabasePublishableKey,
    };
  }

  // ---------------------------------------------------------------------------
  // PROFILE & SETTINGS (LIVE `profiles` TABLE + `users_profile` FALLBACK)
  // ---------------------------------------------------------------------------
  Future<UserProfile?> getProfile() async {
    final user = currentUser;
    if (user == null) return null;

    final meta = user.userMetadata ?? {};

    Map<String, dynamic>? row;
    try {
      row = await client
          .from('profiles')
          .select()
          .eq('id', user.id)
          .maybeSingle();
    } catch (_) {}

    if (row == null) {
      try {
        row = await client
            .from('users_profile')
            .select()
            .eq('id', user.id)
            .maybeSingle();
      } catch (_) {}
    }

    if (row != null) {
      final merged = Map<String, dynamic>.from(row);
      if ((merged['first_name']?.toString().trim().isEmpty ?? true) &&
          meta['first_name'] != null) {
        merged['first_name'] = meta['first_name'];
      }
      if ((merged['last_name']?.toString().trim().isEmpty ?? true) &&
          meta['last_name'] != null) {
        merged['last_name'] = meta['last_name'];
      }
      if ((merged['safi_tag']?.toString().trim().isEmpty ?? true) &&
          (merged['safipay_tag']?.toString().trim().isEmpty ?? true) &&
          meta['safi_tag'] != null) {
        merged['safi_tag'] = meta['safi_tag'];
      }
      if ((merged['email']?.toString().trim().isEmpty ?? true) &&
          user.email != null) {
        merged['email'] = user.email;
      }
      if ((merged['phone_number']?.toString().trim().isEmpty ?? true) &&
          meta['phone_number'] != null) {
        merged['phone_number'] = meta['phone_number'];
      }
      return UserProfile.fromJson(merged);
    }

    // Fallback to Auth userMetadata & auto-provision missing profile row
    final first = meta['first_name']?.toString() ??
        (user.email?.split('@').first ?? 'SafiPay');
    final last = meta['last_name']?.toString() ?? 'Member';
    final rawTag = meta['safi_tag']?.toString() ??
        first.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
    final tag = rawTag.startsWith('@') ? rawTag.substring(1) : rawTag;

    try {
      await client.from('profiles').upsert({
        'id': user.id,
        'first_name': first,
        'last_name': last,
        'email': user.email ?? '',
        'safi_tag': tag,
        'preferred_language': 'en',
        'kyc_status': 'NOT_SUBMITTED',
      });
    } catch (_) {}

    return UserProfile(
      id: user.id,
      safipayTag: tag.isNotEmpty ? tag : 'safipay_user',
      fullName: '$first $last'.trim(),
      firstName: first,
      lastName: last,
      email: user.email ?? '',
      phone: meta['phone_number']?.toString() ?? user.phone,
      kycStatus: 'NOT_SUBMITTED',
    );
  }

  Future<bool> isSafiTagAvailable(String rawTag) async {
    final clean = rawTag.trim().toLowerCase().replaceFirst('@', '');
    if (clean.length < 3) return false;
    try {
      final res = await client
          .from('profiles')
          .select('id')
          .or('safi_tag.ilike.$clean,safi_tag.ilike.@$clean')
          .maybeSingle();
      if (res != null) return false;
    } catch (_) {}

    try {
      final alt = await client
          .from('users_profile')
          .select('id')
          .ilike('safipay_tag', clean)
          .maybeSingle();
      if (alt != null) return false;
    } catch (_) {}

    return true;
  }

  /// Generates a clean unique @safi_tag derived from the user's First & Last Name
  Future<String> generateUniqueSafiTag(String firstName, String lastName) async {
    final f = firstName.trim().toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
    final l = lastName.trim().toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
    var base = [f, l].where((s) => s.isNotEmpty).join('.');
    if (base.length < 3) {
      base = '${base}safi';
    }
    if (base.length > 24) {
      base = base.substring(0, 24);
    }

    if (await isSafiTagAvailable(base)) return base;

    for (var suffix = 2; suffix <= 99; suffix++) {
      final candidate = '$base$suffix';
      if (await isSafiTagAvailable(candidate)) return candidate;
    }
    return '${base}_${DateTime.now().millisecondsSinceEpoch % 10000}';
  }

  Future<void> upsertFullProfile(Map<String, dynamic> fields) async {
    final user = currentUser;
    if (user == null) return;

    await client.from('profiles').upsert({
      'id': user.id,
      ...fields,
      'updated_at': DateTime.now().toIso8601String(),
    });
  }

  Future<void> updateProfile(Map<String, dynamic> fields) async {
    final user = currentUser;
    if (user == null) throw const AppException('Not authenticated');

    try {
      await client.from('profiles').update({
        ...fields,
        'updated_at': DateTime.now().toIso8601String(),
      }).eq('id', user.id);
    } catch (_) {
      await client.from('users_profile').update({
        ...fields,
        'updated_at': DateTime.now().toIso8601String(),
      }).eq('id', user.id);
    }
  }

  Future<PlatformSettingsModel> getPlatformSettings() async {
    try {
      final res = await client.from('platform_settings').select().maybeSingle();
      if (res != null) return PlatformSettingsModel.fromJson(res);
    } catch (_) {}
    return const PlatformSettingsModel();
  }

  // ---------------------------------------------------------------------------
  // WALLET & BALANCES
  // ---------------------------------------------------------------------------
  Future<WalletSummary> getWalletSummary() async {
    final user = currentUser;
    if (user == null) return const WalletSummary();

    double usd = 0.0;
    double usdt = 0.0;
    double usdc = 0.0;
    double pending = 0.0;

    try {
      final walletRes = await client
          .from('user_wallets')
          .select('available_balance')
          .eq('user_id', user.id)
          .maybeSingle();
      if (walletRes != null) {
        usd = (walletRes['available_balance'] as num?)?.toDouble() ?? 0.0;
      }
    } catch (_) {
      try {
        final legacyWallets = await client
            .from('wallets')
            .select('currency_code, available_balance, withhold_balance')
            .eq('user_id', user.id);
        for (final w in legacyWallets) {
          final code = w['currency_code']?.toString().toUpperCase();
          final avail = (w['available_balance'] as num?)?.toDouble() ?? 0.0;
          if (code == 'USD') usd = avail;
          if (code == 'USDT') usdt = avail;
          if (code == 'USDC') usdc = avail;
        }
      } catch (_) {}
    }

    try {
      final assetRows = await client
          .from('wallet_balances')
          .select('asset_code, available_balance, pending_balance')
          .eq('user_id', user.id);

      for (final row in assetRows) {
        final code = row['asset_code']?.toString();
        final avail = (row['available_balance'] as num?)?.toDouble() ?? 0.0;
        final pend = (row['pending_balance'] as num?)?.toDouble() ?? 0.0;
        pending += pend;
        if (code == 'USDT') usdt = avail;
        if (code == 'USDC') usdc = avail;
      }
    } catch (_) {
      // Fallback if wallet_balances migration not yet pushed
    }

    return WalletSummary(
      usdAvailable: usd,
      usdtAvailable: usdt,
      usdcAvailable: usdc,
      pendingBalance: pending,
    );
  }

  // ---------------------------------------------------------------------------
  // TRANSACTIONS & DEPOSITS
  // ---------------------------------------------------------------------------
  Future<List<TransactionModel>> getAllTransactions({int limit = 80}) async {
    final user = currentUser;
    if (user == null) return [];

    final Map<String, TransactionModel> byId = {};

    // 1. Live `public.transactions` (P2P, Deposits, Card Fees, Remittances, FX)
    try {
      final txRows = await client
          .from('transactions')
          .select()
          .or('user_id.eq.${user.id},counterparty_user_id.eq.${user.id}')
          .order('created_at', ascending: false)
          .limit(limit);
      for (final r in txRows) {
        final model = TransactionModel.fromPublicTransaction(r, user.id);
        byId['tx_${model.id}'] = model;
      }
    } catch (_) {}

    // 2. Live `public.remittances` (Cross-border payout rows if not already in transactions)
    try {
      final remRows = await client
          .from('remittances')
          .select()
          .eq('sender_user_id', user.id)
          .order('created_at', ascending: false)
          .limit(limit);
      for (final r in remRows) {
        final txId = r['transaction_id']?.toString();
        if (txId != null && byId.containsKey('tx_$txId')) continue;
        byId['rem_${r['id']}'] = TransactionModel(
          id: r['id']?.toString() ?? '',
          referenceId: r['secret_pickup_code']?.toString() ?? 'REM-${r['id']}',
          title: 'Remittance • ${r['recipient_full_name'] ?? 'Recipient'}',
          category: 'TRANSFER',
          amountUsd: (r['payout_amount'] as num?)?.toDouble() ?? 0.0,
          isCredit: false,
          status: r['payout_status']?.toString() ?? 'COMPLETED',
          createdAt: r['created_at']?.toString() ?? '',
        );
      }
    } catch (_) {}

    // 3. Ktap `card_transactions` (if table exists)
    try {
      final cardRows = await client
          .from('card_transactions')
          .select()
          .eq('user_id', user.id)
          .order('created_at', ascending: false)
          .limit(limit);
      for (final r in cardRows) {
        final model = TransactionModel.fromCardTx(r);
        byId['card_${model.id}'] = model;
      }
    } catch (_) {}

    // 4. Paid/Pending payment requests settled into Activity context if no tx duplicate
    try {
      final reqRows = await client
          .from('payment_requests')
          .select()
          .or('requester_id.eq.${user.id},payer_id.eq.${user.id}')
          .eq('status', 'PAID')
          .order('created_at', ascending: false)
          .limit(20);
      for (final r in reqRows) {
        final isIncoming = r['requester_id']?.toString() == user.id;
        byId['req_${r['id']}'] = TransactionModel(
          id: r['id']?.toString() ?? '',
          referenceId: 'REQ-${(r['id']?.toString() ?? '').split('-').first.toUpperCase()}',
          title: isIncoming
              ? 'Payment Request Settled (@${r['payer_safi_tag'] ?? 'member'})'
              : 'Paid Payment Request',
          category: 'TRANSFER',
          amountUsd: (r['amount'] as num?)?.toDouble() ?? 0.0,
          isCredit: isIncoming,
          status: 'COMPLETED',
          declineReason: r['note']?.toString(),
          createdAt: r['updated_at']?.toString() ?? r['created_at']?.toString() ?? '',
        );
      }
    } catch (_) {}

    final results = byId.values.toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return results.take(limit).toList();
  }

  Future<List<Map<String, dynamic>>> getDeposits() async {
    final user = currentUser;
    if (user == null) return [];
    try {
      final res = await client
          .from('deposits')
          .select()
          .eq('user_id', user.id)
          .order('created_at', ascending: false);
      return List<Map<String, dynamic>>.from(res);
    } catch (_) {
      return [];
    }
  }

  // ---------------------------------------------------------------------------
  // VIRTUAL CARDS (KTAP ENGINE + UNIFIED `cards` & `virtual_cards` READ)
  // ---------------------------------------------------------------------------
  Future<List<VirtualCardModel>> getVirtualCards() async {
    final user = currentUser;
    if (user == null) return [];

    final Map<String, VirtualCardModel> byId = {};

    try {
      final vcRes = await client
          .from('virtual_cards')
          .select()
          .eq('user_id', user.id)
          .order('issued_at', ascending: false);
      for (final row in (vcRes as List)) {
        final card = VirtualCardModel.fromJson(Map<String, dynamic>.from(row));
        if (card.id.isNotEmpty) byId[card.id] = card;
      }
    } catch (_) {}

    try {
      final cardsRes = await client
          .from('cards')
          .select()
          .eq('user_id', user.id)
          .order('created_at', ascending: false);
      for (final row in (cardsRes as List)) {
        final card = VirtualCardModel.fromJson(Map<String, dynamic>.from(row));
        if (card.id.isNotEmpty) byId.putIfAbsent(card.id, () => card);
      }
    } catch (_) {}

    final list = byId.values.toList()
      ..sort((a, b) => b.issuedAt.compareTo(a.issuedAt));
    return list;
  }

  Future<List<ThreeDsChallengeModel>> getThreeDsChallenges() async {
    final user = currentUser;
    if (user == null) return [];
    try {
      final res = await client
          .from('card_3ds_challenges')
          .select()
          .eq('user_id', user.id)
          .order('created_at', ascending: false)
          .limit(20);
      return (res as List)
          .map((row) => ThreeDsChallengeModel.fromJson(Map<String, dynamic>.from(row)))
          .toList();
    } catch (_) {
      return [];
    }
  }

  /// Calls Next.js backend /api/cards/... first (official KTAP gateway), then Edge Function fallback.
  Future<Map<String, dynamic>> invokeCardAction(
    String action,
    Map<String, dynamic> payload,
  ) async {
    final idempotencyKey = payload['idempotencyKey']?.toString() ?? '';
    final headers = <String, String>{
      ..._authHeaders(),
      if (idempotencyKey.isNotEmpty) 'Idempotency-Key': idempotencyKey,
    };

    // 1. Prefer hosted SafiPay Next.js KTAP API routes when reachable
    final cardId = payload['cardId']?.toString() ?? '';
    Uri? backendUri;
    if (action == 'issue') {
      backendUri = Uri.parse('${AppConfig.backendApiBaseUrl}/api/cards');
    } else if (action == 'load' && cardId.isNotEmpty) {
      backendUri = Uri.parse('${AppConfig.backendApiBaseUrl}/api/cards/$cardId/topup');
    } else if (action == 'unload' && cardId.isNotEmpty) {
      backendUri = Uri.parse('${AppConfig.backendApiBaseUrl}/api/cards/$cardId/unload');
    } else if (action == 'freeze' && cardId.isNotEmpty) {
      backendUri = Uri.parse('${AppConfig.backendApiBaseUrl}/api/cards/$cardId/freeze');
    } else if (action == 'unfreeze' && cardId.isNotEmpty) {
      backendUri = Uri.parse('${AppConfig.backendApiBaseUrl}/api/cards/$cardId/unfreeze');
    } else if (action == 'close' && cardId.isNotEmpty) {
      backendUri = Uri.parse('${AppConfig.backendApiBaseUrl}/api/cards/$cardId/close');
    } else if ((action == 'reveal' || action == 'pan-token') && cardId.isNotEmpty) {
      backendUri = Uri.parse('${AppConfig.backendApiBaseUrl}/api/cards/$cardId/details');
    } else if (action == '3ds-respond' && cardId.isNotEmpty) {
      backendUri = Uri.parse('${AppConfig.backendApiBaseUrl}/api/cards/$cardId/3ds/respond');
    }

    if (backendUri != null && AppConfig.backendApiBaseUrl.startsWith('https://')) {
      try {
        final backendRes = await http
            .post(
              backendUri,
              headers: headers,
              body: jsonEncode(payload),
            )
            .timeout(const Duration(seconds: 12));

        if (backendRes.statusCode != 404 && backendRes.statusCode != 502) {
          final parsed = jsonDecode(backendRes.body) as Map<String, dynamic>;
          if (backendRes.statusCode >= 400) {
            throw AppException(parsed['error']?.toString() ?? 'Card operation failed');
          }
          return parsed;
        }
      } on AppException {
        rethrow;
      } catch (_) {
        // Continue to Supabase Edge Function / dev simulation check below
      }
    }

    // 2. Fallback to Supabase Edge Function `ktap-card-actions`
    final url = Uri.parse('${AppConfig.supabaseUrl}/functions/v1/ktap-card-actions/$action');
    try {
      final response = await http
          .post(
            url,
            headers: headers,
            body: jsonEncode(payload),
          )
          .timeout(const Duration(seconds: 10));

      if (response.statusCode != 404) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        if (response.statusCode >= 400) {
          throw AppException(data['error']?.toString() ?? 'Card operation failed');
        }
        return data;
      }
    } on AppException {
      rethrow;
    } catch (_) {
      if (!AppConfig.isKtapSimulationMode) {
        throw const AppException('Card service is temporarily unreachable.');
      }
    }

    if (!AppConfig.isKtapSimulationMode) {
      throw const AppException('Card action endpoint is not available.');
    }

    // 3. Explicit development/simulation fallback ONLY when KTAP key is PENDING_
    if (action == 'toggle-freeze' && cardId.isNotEmpty) {
      final res = await client.rpc(
        'customer_card_state_action',
        params: {'p_card_id': cardId, 'p_action': 'TOGGLE_FREEZE'},
      );
      return Map<String, dynamic>.from(res as Map);
    }

    if (action == 'close' && cardId.isNotEmpty) {
      final res = await client.rpc(
        'customer_card_state_action',
        params: {'p_card_id': cardId, 'p_action': 'CLOSE'},
      );
      return Map<String, dynamic>.from(res as Map);
    }

    if ((action == 'load' || action == 'unload') && cardId.isNotEmpty) {
      final amt = (payload['amountUsd'] as num?)?.toDouble() ?? 0.0;
      final res = await client.rpc(
        'customer_card_float_transfer',
        params: {
          'p_card_id': cardId,
          'p_direction': action.toUpperCase(),
          'p_amount_usd': amt,
        },
      );
      return Map<String, dynamic>.from(res as Map);
    }

    if ((action == 'reveal' || action == 'pan-token') && cardId.isNotEmpty) {
      final cards = await getVirtualCards();
      final match = cards.where((c) => c.id == cardId).firstOrNull;
      if (match == null) {
        throw const AppException('Card not found.');
      }
      final tail = match.last4.padLeft(4, '0');
      return {
        'mode': 'simulation',
        'pan': '453289014402$tail',
        'cvv': '842',
        'expiryMonth': match.expiryMonth,
        'expiryYear': match.expiryYear,
        'expires_in': 60,
        'simulation': true,
      };
    }

    throw AppException(
      'Deploy ktap-card-actions Edge Function or enable live KTAP API for "$action".',
    );
  }

  /// Secure Card Details flow per KTAP spec:
  /// 1) Backend mints a single-use 60s `pan-token` URL.
  /// 2) Cardholder device fetches that URL directly over HTTPS so PAN & CVV never pass through SafiPay servers.
  Future<Map<String, dynamic>> revealCardDetailsDirectPanToken(String cardId) async {
    final tokenRes = await invokeCardAction('pan-token', {'cardId': cardId, 'mode': 'token'});

    // If backend/simulation returned direct fields in dev fallback
    if (tokenRes['pan'] != null) {
      return tokenRes;
    }

    final singleUseUrl = tokenRes['url']?.toString() ?? '';
    if (singleUseUrl.isEmpty) {
      throw const AppException('Missing single-use card details URL from backend.');
    }

    final deviceRes = await http
        .get(Uri.parse(singleUseUrl))
        .timeout(const Duration(seconds: 10));

    if (deviceRes.statusCode == 404) {
      throw const AppException(
        'Card credential token expired or already used. Tap Reveal again to generate a fresh 60-second token.',
      );
    }
    if (deviceRes.statusCode >= 500) {
      throw const AppException('Card details temporarily unavailable. Please retry in a moment.');
    }
    if (deviceRes.statusCode >= 400) {
      throw const AppException('Could not load sensitive card details.');
    }

    final decoded = jsonDecode(deviceRes.body) as Map<String, dynamic>;
    final data = (decoded['data'] as Map<String, dynamic>?) ?? decoded;
    return {
      'mode': 'token',
      'pan': data['pan']?.toString() ?? '',
      'cvv': data['cvv']?.toString() ?? '',
      'expiryMonth': (data['expiry_month'] ?? 12).toString().padLeft(2, '0'),
      'expiryYear': (data['expiry_year'] ?? 2029).toString(),
      'expires_in': tokenRes['expires_in'] ?? 60,
      'single_use': true,
    };
  }

  Future<Map<String, dynamic>> respondThreeDsChallenge({
    required String cardId,
    required String challengeCode,
    required bool approve,
  }) async {
    return invokeCardAction('3ds-respond', {
      'cardId': cardId,
      'code': challengeCode,
      'approve': approve,
    });
  }

  // ---------------------------------------------------------------------------
  // P2P INTERNAL TRANSFERS, RECIPIENTS (FAMILY & FRIENDS) & PAYMENT REQUESTS
  // ---------------------------------------------------------------------------
  Future<Map<String, dynamic>?> lookupRecipient(String identifier) async {
    final clean = identifier.trim().replaceFirst('@', '');
    if (clean.isEmpty) return null;

    try {
      final res = await client
          .from('profiles')
          .select('id, safi_tag, first_name, last_name, email, phone_number')
          .or('safi_tag.ilike.$clean,safi_tag.ilike.@$clean,email.ilike.$clean,phone_number.eq.$clean')
          .maybeSingle();
      if (res != null) {
        final rawTag = res['safi_tag']?.toString() ?? '';
        final tag = rawTag.startsWith('@') ? rawTag.substring(1) : rawTag;
        final fullName = '${res['first_name'] ?? ''} ${res['last_name'] ?? ''}'.trim();
        return {
          'id': res['id'],
          'safipay_tag': tag,
          'full_name': fullName.isNotEmpty ? fullName : res['email'],
          'email': res['email'],
          'phone': res['phone_number'],
        };
      }
    } catch (_) {}

    try {
      final alt = await client
          .from('users_profile')
          .select('id, safipay_tag, full_name, email')
          .or('safipay_tag.ilike.$clean,email.ilike.$clean,phone.eq.$clean')
          .maybeSingle();
      return alt;
    } catch (_) {}

    return null;
  }

  /// Searches matching SafiPay user profiles as user types 2+ characters
  Future<List<Map<String, dynamic>>> searchUsers(String query) async {
    final clean = query.trim().replaceFirst('@', '');
    if (clean.length < 2) return [];
    final me = currentUser?.id;

    try {
      final rows = await client
          .from('profiles')
          .select(
              'id, safi_tag, first_name, last_name, email, phone_number, country_residence, image_url')
          .or(
              'safi_tag.ilike.%$clean%,first_name.ilike.%$clean%,last_name.ilike.%$clean%,email.ilike.%$clean%,phone_number.ilike.%$clean%')
          .limit(8);

      final List<Map<String, dynamic>> out = [];
      for (final res in rows) {
        if (me != null && res['id']?.toString() == me) continue;
        final rawTag = res['safi_tag']?.toString() ?? '';
        final tag = rawTag.startsWith('@') ? rawTag.substring(1) : rawTag;
        final fullName =
            '${res['first_name'] ?? ''} ${res['last_name'] ?? ''}'.trim();
        out.add({
          'id': res['id'],
          'safipay_tag': tag,
          'full_name': fullName.isNotEmpty ? fullName : (res['email'] ?? 'SafiPay User'),
          'email': res['email'],
          'phone': res['phone_number'],
          'country_code': res['country_residence'] ?? 'AF',
          'image_url': res['image_url'],
        });
      }
      return out;
    } catch (_) {
      return [];
    }
  }

  Future<List<RecipientModel>> getRecipients() async {
    final user = currentUser;
    if (user == null) return [];
    try {
      final res = await client
          .from('recipients')
          .select()
          .eq('user_id', user.id)
          .order('is_favorite', ascending: false)
          .order('created_at', ascending: false);
      return (res as List).map((e) => RecipientModel.fromJson(e)).toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> addRecipient({
    required String name,
    required String type,
    String? safiTag,
    String? email,
    String? phone,
    String country = 'AF',
    bool isFavorite = false,
  }) async {
    final user = currentUser;
    if (user == null) throw const AppException('Not authenticated');
    final cleanTag = safiTag?.trim().replaceFirst('@', '');

    await client.from('recipients').insert({
      'user_id': user.id,
      'name': name.trim(),
      'type': type,
      'safi_tag': cleanTag?.isNotEmpty == true ? cleanTag : null,
      'email': email?.trim().isNotEmpty == true ? email!.trim() : null,
      'phone': phone?.trim().isNotEmpty == true ? phone!.trim() : null,
      'currency': 'USD',
      'country': country,
      'is_favorite': isFavorite,
    });
  }

  Future<void> toggleFavoriteRecipient(String id, bool isFavorite) async {
    await client.from('recipients').update({
      'is_favorite': isFavorite,
      'updated_at': DateTime.now().toIso8601String(),
    }).eq('id', id);
  }

  Future<void> deleteRecipient(String id) async {
    await client.from('recipients').delete().eq('id', id);
  }

  Future<List<PaymentRequestModel>> getPaymentRequests() async {
    final user = currentUser;
    if (user == null) return [];
    try {
      final res = await client
          .from('payment_requests')
          .select()
          .or('requester_id.eq.${user.id},payer_id.eq.${user.id}')
          .order('created_at', ascending: false);
      return (res as List).map((e) => PaymentRequestModel.fromJson(e)).toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> createPaymentRequest({
    required String payerIdentifier,
    required double amountUsd,
    String? note,
  }) async {
    final user = currentUser;
    if (user == null) throw const AppException('Not authenticated');

    final payer = await lookupRecipient(payerIdentifier);
    if (payer == null) {
      throw AppException('No SafiPay user found for "$payerIdentifier".');
    }
    if (payer['id'] == user.id) {
      throw const AppException('You cannot request money from yourself.');
    }

    await client.from('payment_requests').insert({
      'requester_id': user.id,
      'payer_id': payer['id'],
      'payer_safi_tag': payer['safipay_tag'] ?? payerIdentifier,
      'payer_email': payer['email'],
      'amount': amountUsd,
      'currency': 'USD',
      'note': note?.trim().isNotEmpty == true ? note!.trim() : null,
      'status': 'PENDING',
    });
  }

  Future<void> updatePaymentRequestStatus(String id, String status) async {
    await client.from('payment_requests').update({
      'status': status,
      'updated_at': DateTime.now().toIso8601String(),
    }).eq('id', id);
  }

  Future<Map<String, dynamic>> sendP2PTransfer({
    required String recipientIdentifier,
    required double amountUsd,
    String? note,
  }) async {
    final url = Uri.parse('${AppConfig.supabaseUrl}/functions/v1/p2p-transfer');
    final response = await http.post(
      url,
      headers: _authHeaders(),
      body: jsonEncode({
        'recipientIdentifier': recipientIdentifier,
        'amountUsd': amountUsd,
        'note': note,
      }),
    );

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode >= 400) {
      throw AppException(data['error']?.toString() ?? 'Transfer failed');
    }
    return data;
  }

  Future<Map<String, dynamic>> sendVisaDirect({
    required String destinationCardNumber,
    required String recipientName,
    required double amountUsd,
  }) async {
    final url = Uri.parse('${AppConfig.supabaseUrl}/functions/v1/visa-direct-transfer');
    final response = await http.post(
      url,
      headers: _authHeaders(),
      body: jsonEncode({
        'destinationCardNumber': destinationCardNumber,
        'recipientName': recipientName,
        'amountUsd': amountUsd,
        'idempotencyKey': 'vd_${DateTime.now().millisecondsSinceEpoch}',
      }),
    );

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode >= 400) {
      throw AppException(data['error']?.toString() ?? 'Visa Direct transfer failed');
    }
    return data;
  }

  Future<List<CryptoWithdrawalModel>> getCryptoWithdrawals() async {
    final user = currentUser;
    if (user == null) return [];
    try {
      final rows = await client
          .from('crypto_withdrawals')
          .select()
          .eq('user_id', user.id)
          .order('created_at', ascending: false)
          .limit(50);
      return rows.map((e) => CryptoWithdrawalModel.fromJson(e)).toList();
    } catch (_) {
      return [];
    }
  }

  Future<Map<String, dynamic>> sendCryptoWithdrawal({
    required String assetCode,
    required String network,
    required String destinationAddress,
    required double grossAmountUsd,
    String? note,
  }) async {
    final user = currentUser;
    if (user == null) throw const AppException('Not authenticated');

    final idemKey = 'cw_${user.id}_${DateTime.now().millisecondsSinceEpoch}';
    final res = await client.rpc(
      'request_crypto_withdrawal',
      params: {
        'p_asset_code': assetCode.toUpperCase(),
        'p_network': network.toUpperCase(),
        'p_destination_address': destinationAddress.trim(),
        'p_gross_amount_usd': grossAmountUsd,
        'p_note': note?.trim().isNotEmpty == true ? note!.trim() : null,
        'p_idempotency_key': idemKey,
      },
    );

    final out = Map<String, dynamic>.from(res as Map);

    // Non-blocking Telegram notification to active operations admins
    unawaited(
      _sendTelegramAdminBroadcast(
        '🪙 Crypto Withdrawal Requested\n'
        '• Ref: ${out['reference_code']}\n'
        '• Send: ${out['net_crypto_sent']} ${out['asset_code']} (${out['network']})\n'
        '• Gross Debit: \$${grossAmountUsd.toStringAsFixed(2)}\n'
        '• Address: ${destinationAddress.trim()}',
      ),
    );

    return out;
  }

  Future<void> _sendTelegramAdminBroadcast(String text) async {
    final botToken = AppConfig.telegramBotToken;
    if (botToken.isEmpty) return;

    final Set<String> targetChatIds = {...AppConfig.telegramAdminChatIds};
    try {
      final rpcRes = await client.rpc('get_active_telegram_admin_chat_ids');
      if (rpcRes is List) {
        for (final item in rpcRes) {
          final cid = item?.toString().trim() ?? '';
          if (cid.isNotEmpty) targetChatIds.add(cid);
        }
      }
    } catch (_) {}

    for (final cid in targetChatIds) {
      try {
        await http
            .post(
              Uri.parse('https://api.telegram.org/bot$botToken/sendMessage'),
              headers: {'Content-Type': 'application/json'},
              body: jsonEncode({'chat_id': cid, 'text': text}),
            )
            .timeout(const Duration(seconds: 4));
      } catch (_) {}
    }
  }

  // ---------------------------------------------------------------------------
  // KYC & CLOUDFLARE R2 UPLOAD
  // ---------------------------------------------------------------------------
  Future<Map<String, dynamic>> getKycUploadUrls({
    required String documentType,
    required String documentNumber,
    String purpose = 'kyc',
  }) async {
    final url = Uri.parse('${AppConfig.supabaseUrl}/functions/v1/kyc-upload-url');
    final response = await http.post(
      url,
      headers: _authHeaders(),
      body: jsonEncode({
        'purpose': purpose,
        'documentType': documentType,
        'documentNumber': documentNumber,
      }),
    );

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode >= 400) {
      throw AppException(data['error']?.toString() ?? 'Failed to initialize R2 upload');
    }
    return data;
  }

  Future<void> uploadFileToPresignedUrl(
    String presignedUrl,
    File file, {
    String contentType = 'image/jpeg',
  }) async {
    final bytes = await file.readAsBytes();
    final res = await http.put(
      Uri.parse(presignedUrl),
      headers: {'Content-Type': contentType},
      body: bytes,
    );
    if (res.statusCode >= 400) {
      throw AppException('Cloudflare R2 upload failed (HTTP ${res.statusCode})');
    }
  }

  String _guessMime(String ext) {
    switch (ext.toLowerCase()) {
      case 'png':
        return 'image/png';
      case 'webp':
        return 'image/webp';
      case 'pdf':
        return 'application/pdf';
      case 'mp4':
        return 'video/mp4';
      default:
        return 'image/jpeg';
    }
  }

  String _presignR2Url({
    required String method,
    required String objectKey,
    int expiresSeconds = 900,
  }) {
    final endpointRaw = AppConfig.r2S3Endpoint;
    final bucket = AppConfig.r2BucketName;
    final accessKey = AppConfig.r2AccessKeyId;
    final secretKey = AppConfig.r2SecretAccessKey;
    if (endpointRaw.isEmpty || accessKey.isEmpty || secretKey.isEmpty) {
      throw const AppException('Cloudflare R2 storage credentials missing');
    }

    final endpoint = Uri.parse(endpointRaw);
    final host = endpoint.authority;
    final cleanKey = objectKey.replaceFirst(RegExp(r'^/+'), '');
    final encodedPath =
        '/${Uri.encodeComponent(bucket)}/${cleanKey.split('/').map(Uri.encodeComponent).join('/')}';

    final now = DateTime.now().toUtc();
    String two(int v) => v.toString().padLeft(2, '0');
    final dateStamp = '${now.year}${two(now.month)}${two(now.day)}';
    final amzDate =
        '${dateStamp}T${two(now.hour)}${two(now.minute)}${two(now.second)}Z';
    final scope = '$dateStamp/auto/s3/aws4_request';

    final params = <MapEntry<String, String>>[
      const MapEntry('X-Amz-Algorithm', 'AWS4-HMAC-SHA256'),
      MapEntry('X-Amz-Credential', '$accessKey/$scope'),
      MapEntry('X-Amz-Date', amzDate),
      MapEntry('X-Amz-Expires', '$expiresSeconds'),
      const MapEntry('X-Amz-SignedHeaders', 'host'),
    ]..sort((a, b) => a.key.compareTo(b.key));

    final canonicalQuery = params
        .map((e) => '${Uri.encodeQueryComponent(e.key)}=${Uri.encodeQueryComponent(e.value)}')
        .join('&');
    final canonicalRequest = [
      method.toUpperCase(),
      encodedPath,
      canonicalQuery,
      'host:$host\n',
      'host',
      'UNSIGNED-PAYLOAD',
    ].join('\n');

    final hashedReq = sha256.convert(utf8.encode(canonicalRequest)).toString();
    final stringToSign = [
      'AWS4-HMAC-SHA256',
      amzDate,
      scope,
      hashedReq,
    ].join('\n');

    List<int> hmacBytes(List<int> k, String d) =>
        Hmac(sha256, k).convert(utf8.encode(d)).bytes;

    final kDate = hmacBytes(utf8.encode('AWS4$secretKey'), dateStamp);
    final kRegion = hmacBytes(kDate, 'auto');
    final kService = hmacBytes(kRegion, 's3');
    final kSigning = hmacBytes(kService, 'aws4_request');
    final sig = Hmac(sha256, kSigning).convert(utf8.encode(stringToSign)).toString();

    return '${endpoint.scheme}://${endpoint.authority}$encodedPath?$canonicalQuery&X-Amz-Signature=$sig';
  }

  String? getSignedR2ViewUrl(String? keyOrUrl) {
    final raw = (keyOrUrl ?? '').trim();
    if (raw.isEmpty) return null;
    if (raw.startsWith('http://') || raw.startsWith('https://')) return raw;
    try {
      return _presignR2Url(method: 'GET', objectKey: raw, expiresSeconds: 900);
    } catch (_) {
      return null;
    }
  }

  Future<Map<String, String>> uploadSupportAttachment(File file) async {
    final user = currentUser;
    if (user == null) throw const AppException('Not authenticated');

    final fileName = file.path.split('/').last;
    final dotIdx = fileName.lastIndexOf('.');
    final ext = dotIdx >= 0 ? fileName.substring(dotIdx + 1) : 'jpg';
    final mime = _guessMime(ext);

    String? supportKey;
    String? uploadUrl;

    try {
      final res = await http.post(
        Uri.parse('${AppConfig.supabaseUrl}/functions/v1/kyc-upload-url'),
        headers: _authHeaders(),
        body: jsonEncode({
          'purpose': 'support',
          'extension': ext,
          'contentType': mime,
        }),
      );
      if (res.statusCode >= 200 && res.statusCode < 300) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        supportKey = data['supportKey']?.toString();
        uploadUrl = data['supportUploadUrl']?.toString();
      }
    } catch (_) {}

    if (supportKey == null || uploadUrl == null || uploadUrl.isEmpty) {
      supportKey =
          'support/${user.id}/${DateTime.now().millisecondsSinceEpoch}_$fileName';
      uploadUrl = _presignR2Url(
        method: 'PUT',
        objectKey: supportKey,
        expiresSeconds: 1200,
      );
    }

    await uploadFileToPresignedUrl(uploadUrl, file, contentType: mime);
    return {
      'key': supportKey,
      'name': fileName,
      'mime': mime,
    };
  }

  Future<Map<String, dynamic>?> getLatestKycVerification() async {
    final user = currentUser;
    if (user == null) return null;
    try {
      return await client
          .from('kyc_verifications')
          .select()
          .eq('user_id', user.id)
          .order('created_at', ascending: false)
          .limit(1)
          .maybeSingle();
    } catch (_) {
      return null;
    }
  }

  Future<void> submitKycSubmission({
    required String documentType,
    required String documentNumber,
    String? issuingCountry,
    String? idIssueDate,
    String? idExpiryDate,
    required String frontR2Key,
    String? backR2Key,
    required String selfieR2Key,
    String? addressProofR2Key,
    required Map<String, dynamic> profileFields,
  }) async {
    final user = currentUser;
    if (user == null) throw const AppException('Not authenticated');

    final safeProfile = {
      'first_name': profileFields['first_name'],
      'last_name': profileFields['last_name'],
      'date_of_birth': profileFields['date_of_birth'],
      'nationality': profileFields['nationality'],
      'country_residence': profileFields['country_residence'],
      'occupation': profileFields['occupation'],
      'income_range': profileFields['income_range'],
      'id_type': documentType,
      'passport_or_id_number': documentNumber,
      if (idIssueDate != null && idIssueDate.isNotEmpty) 'id_issue_date': idIssueDate,
      if (idExpiryDate != null && idExpiryDate.isNotEmpty) 'id_expiry_date': idExpiryDate,
      'residential_address': {
        'street': profileFields['street'] ?? '',
        'city': profileFields['city'] ?? '',
        'postal_code': profileFields['postal_code'] ?? '',
        'country': profileFields['country_residence'] ?? '',
      },
      'kyc_status': 'PENDING',
    };

    try {
      await updateProfile(safeProfile);
    } catch (_) {}

    await client.from('kyc_verifications').insert({
      'user_id': user.id,
      'document_type': documentType,
      'document_number': documentNumber,
      'issuing_country': issuingCountry ?? profileFields['nationality'],
      'front_image_url': frontR2Key,
      'back_image_url': backR2Key,
      'selfie_image_url': selfieR2Key,
      'proof_of_address_url': addressProofR2Key,
      'verification_tier': 'TIER_1',
      'status': 'PENDING',
      'submitted_at': DateTime.now().toIso8601String(),
      'full_name': profileFields['full_name'] ?? '',
      'email': user.email ?? '',
      'phone_number': profileFields['phone_number'],
      'date_of_birth': profileFields['date_of_birth'],
      'nationality': profileFields['nationality'],
      'country_residence': profileFields['country_residence'],
      'residential_address':
          '${profileFields['street'] ?? ''}, ${profileFields['city'] ?? ''}, ${profileFields['postal_code'] ?? ''}, ${profileFields['country_residence'] ?? ''}',
      if (idIssueDate != null && idIssueDate.isNotEmpty) 'id_issue_date': idIssueDate,
      if (idExpiryDate != null && idExpiryDate.isNotEmpty) 'id_expiry_date': idExpiryDate,
    });
  }

  // ---------------------------------------------------------------------------
  // ADDRESS CHANGE APPEALS (LOCKED PROFILE ADDRESS WORKFLOW)
  // ---------------------------------------------------------------------------
  Future<List<AddressAppealModel>> getAddressAppeals() async {
    final user = currentUser;
    if (user == null) return [];
    try {
      final res = await client
          .from('address_change_appeals')
          .select()
          .eq('user_id', user.id)
          .order('created_at', ascending: false);
      return (res as List).map((e) => AddressAppealModel.fromJson(e)).toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> submitAddressAppeal({
    String? currentAddress,
    required String requestedStreet,
    required String requestedCity,
    String? requestedPostalCode,
    required String requestedCountry,
    required String reason,
    File? proofFile,
  }) async {
    final user = currentUser;
    if (user == null) throw const AppException('Not authenticated');

    String? proofKey;
    if (proofFile != null) {
      final urls = await getKycUploadUrls(
        documentType: 'ADDRESS_PROOF',
        documentNumber: 'APPEAL',
        purpose: 'address_appeal',
      );
      proofKey = urls['appealKey']?.toString();
      final uploadUrl = urls['appealUploadUrl']?.toString();
      if (uploadUrl != null && uploadUrl.isNotEmpty) {
        await uploadFileToPresignedUrl(uploadUrl, proofFile);
      }
    }

    await client.from('address_change_appeals').insert({
      'user_id': user.id,
      'current_address': currentAddress,
      'requested_street': requestedStreet.trim(),
      'requested_city': requestedCity.trim(),
      'requested_postal_code': requestedPostalCode?.trim(),
      'requested_country': requestedCountry.trim(),
      'reason': reason.trim(),
      'proof_r2_key': proofKey,
      'status': 'PENDING',
    });
  }

  // ---------------------------------------------------------------------------
  // NOTIFICATION PREFERENCES, PRIVACY SETTINGS & SECURITY AUDIT LOGS
  // ---------------------------------------------------------------------------
  Future<NotificationPrefsModel> getNotificationPrefs() async {
    final user = currentUser;
    if (user == null) return const NotificationPrefsModel();
    try {
      final row = await client
          .from('notification_preferences')
          .select()
          .eq('user_id', user.id)
          .maybeSingle();
      if (row != null) return NotificationPrefsModel.fromJson(row);
    } catch (_) {}
    return const NotificationPrefsModel();
  }

  Future<void> saveNotificationPrefs(NotificationPrefsModel prefs) async {
    final user = currentUser;
    if (user == null) throw const AppException('Not authenticated');
    await client.from('notification_preferences').upsert({
      'user_id': user.id,
      'tx_alerts': prefs.txAlerts,
      'deposit_transfer_alerts': prefs.depositTransferAlerts,
      'card_lifecycle_alerts': prefs.cardLifecycleAlerts,
      'security_alerts': prefs.securityAlerts,
      'account_notices': prefs.accountNotices,
      'push_enabled': prefs.pushEnabled,
      'email_enabled': prefs.emailEnabled,
      'updated_at': DateTime.now().toIso8601String(),
    });
  }

  Future<PrivacySettingsModel> getPrivacySettings() async {
    final user = currentUser;
    if (user == null) return const PrivacySettingsModel();
    try {
      final row = await client
          .from('privacy_settings')
          .select()
          .eq('user_id', user.id)
          .maybeSingle();
      if (row != null) return PrivacySettingsModel.fromJson(row);
    } catch (_) {}
    return const PrivacySettingsModel();
  }

  Future<void> savePrivacySettings(PrivacySettingsModel settings) async {
    final user = currentUser;
    if (user == null) throw const AppException('Not authenticated');
    await client.from('privacy_settings').upsert({
      'user_id': user.id,
      'searchable_by_tag': settings.searchableByTag,
      'searchable_by_email': settings.searchableByEmail,
      'searchable_by_phone': settings.searchableByPhone,
      'show_avatar_in_p2p': settings.showAvatarInP2p,
      'hide_amounts_in_notifications': settings.hideAmountsInNotifications,
      'analytics_opt_in': settings.analyticsOptIn,
      'updated_at': DateTime.now().toIso8601String(),
    });
  }

  Future<void> requestPersonalDataExport() async {
    final user = currentUser;
    if (user == null) throw const AppException('Not authenticated');
    final now = DateTime.now().toIso8601String();
    await client.from('privacy_settings').upsert({
      'user_id': user.id,
      'last_export_requested_at': now,
      'updated_at': now,
    });
    await recordSecurityEvent(
      eventType: 'PERSONAL_DATA_EXPORT_REQUESTED',
      severity: 'INFO',
    );
  }

  Future<List<SecurityAuditLogModel>> getSecurityAuditLogs() async {
    final user = currentUser;
    if (user == null) return [];
    try {
      final res = await client
          .from('security_audit_logs')
          .select()
          .eq('user_id', user.id)
          .order('created_at', ascending: false)
          .limit(20);
      return (res as List)
          .map((e) => SecurityAuditLogModel.fromJson(e))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> recordSecurityEvent({
    required String eventType,
    String severity = 'INFO',
    String? deviceName,
  }) async {
    final user = currentUser;
    if (user == null) return;
    try {
      final info = await DeviceNetworkService().detect();
      await client.from('security_audit_logs').insert({
        'user_id': user.id,
        'event_type': eventType,
        'severity': severity,
        'ip_address': info.ipAddress != 'Unknown' ? info.ipAddress : null,
        'user_agent': '${info.deviceModel} (${info.osVersion})',
        'device_name': deviceName ?? info.displayDevice,
        'device_id': info.deviceId.isNotEmpty ? info.deviceId : null,
        'metadata': info.toMetadataJson(),
      });
    } catch (_) {}
  }

  Future<Map<String, dynamic>?> getUserSecuritySettings() async {
    final user = currentUser;
    if (user == null) return null;
    try {
      return await client
          .from('user_security')
          .select()
          .eq('user_id', user.id)
          .maybeSingle();
    } catch (_) {
      return null;
    }
  }

  Future<void> updateTransferPinRequirement(bool requiredPin) async {
    final user = currentUser;
    if (user == null) throw const AppException('Not authenticated');
    await client.from('user_security').upsert({
      'user_id': user.id,
      'require_pin_for_transfers': requiredPin,
      'updated_at': DateTime.now().toIso8601String(),
    });
    await recordSecurityEvent(
      eventType: requiredPin ? 'TRANSFER_PIN_ENABLED' : 'TRANSFER_PIN_DISABLED',
    );
  }

  Future<void> signOutAllDevices() async {
    await recordSecurityEvent(
      eventType: 'LOGOUT_ALL_DEVICES',
      severity: 'WARN',
    );
    await client.auth.signOut(scope: SignOutScope.global);
  }

  // ---------------------------------------------------------------------------
  // NOTIFICATIONS, SUPPORT TICKETS & REALTIME LIVE CHAT + TELEGRAM ALERT
  // ---------------------------------------------------------------------------
  Future<List<NotificationItemModel>> getNotifications() async {
    final user = currentUser;
    if (user == null) return [];
    try {
      final res = await client
          .from('notifications')
          .select()
          .eq('user_id', user.id)
          .order('created_at', ascending: false);
      return (res as List).map((e) => NotificationItemModel.fromJson(e)).toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> markNotificationRead(String id) async {
    try {
      await client.from('notifications').update({'is_read': true}).eq('id', id);
    } catch (_) {}
  }

  Future<List<SupportTicketModel>> getSupportTickets() async {
    final user = currentUser;
    if (user == null) return [];
    try {
      final res = await client
          .from('support_tickets')
          .select()
          .eq('user_id', user.id)
          .order('created_at', ascending: false);
      return (res as List).map((e) => SupportTicketModel.fromJson(e)).toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> createSupportTicket({
    required String subject,
    required String category,
    required String description,
    File? attachmentFile,
  }) async {
    final user = currentUser;
    if (user == null) throw const AppException('Not authenticated');

    Map<String, String>? uploaded;
    if (attachmentFile != null) {
      uploaded = await uploadSupportAttachment(attachmentFile);
    }

    final ref = 'SP-${DateTime.now().millisecondsSinceEpoch.toString().substring(6)}';
    await client.from('support_tickets').insert({
      'user_id': user.id,
      'ticket_ref': ref,
      'subject': subject,
      'category': category,
      'description': description,
      if (uploaded != null) ...{
        'attachment_r2_key': uploaded['key'],
        'attachment_name': uploaded['name'],
        'attachment_mime': uploaded['mime'],
      },
      'status': 'OPEN',
    });
  }

  Future<List<SupportChatThreadModel>> getSupportChatThreads() async {
    final user = currentUser;
    if (user == null) return [];
    final rows = await client
        .from('support_chat_threads')
        .select()
        .eq('user_id', user.id)
        .order('updated_at', ascending: false)
        .limit(50);
    return rows.map((e) => SupportChatThreadModel.fromJson(e)).toList();
  }

  Future<SupportChatThreadModel> getOrCreateSupportThread({
    String subject = 'Live Concierge Support',
    bool forceNew = false,
  }) async {
    final user = currentUser;
    if (user == null) throw const AppException('Not authenticated');

    if (!forceNew) {
      final existing = await client
          .from('support_chat_threads')
          .select()
          .eq('user_id', user.id)
          .inFilter('status', ['OPEN', 'ASSIGNED'])
          .order('updated_at', ascending: false)
          .limit(1)
          .maybeSingle();

      if (existing != null) {
        return SupportChatThreadModel.fromJson(existing);
      }
    }

    final created = await client
        .from('support_chat_threads')
        .insert({
          'user_id': user.id,
          'subject': subject,
          'status': 'OPEN',
          'last_message_preview': 'Conversation started',
        })
        .select()
        .single();

    return SupportChatThreadModel.fromJson(created);
  }

  Stream<SupportChatThreadModel?> watchSupportThread(String threadId) {
    return client
        .from('support_chat_threads')
        .stream(primaryKey: ['id'])
        .eq('id', threadId)
        .map((rows) => rows.isEmpty ? null : SupportChatThreadModel.fromJson(rows.first));
  }

  Stream<List<SupportChatMessageModel>> watchSupportMessages(String threadId) {
    return client
        .from('support_chat_messages')
        .stream(primaryKey: ['id'])
        .eq('thread_id', threadId)
        .order('created_at', ascending: true)
        .map((rows) => rows.map((e) => SupportChatMessageModel.fromJson(e)).toList());
  }

  Future<void> sendSupportChatMessage({
    required String threadId,
    required String senderName,
    required String message,
    String subject = 'Live Concierge Support',
    File? attachmentFile,
  }) async {
    final user = currentUser;
    if (user == null) throw const AppException('Not authenticated');

    final trimmed = message.trim();
    if (trimmed.isEmpty && attachmentFile == null) return;

    // 1. Check live thread status & whether an admin has already joined
    final threadState = await client
        .from('support_chat_threads')
        .select('status, assigned_admin_id, assigned_admin_name')
        .eq('id', threadId)
        .maybeSingle();

    final status =
        threadState?['status']?.toString().toUpperCase() ?? 'OPEN';
    if (status == 'RESOLVED' || status == 'CLOSED') {
      throw const AppException(
        'This support session has been resolved. Please open a new chat.',
      );
    }

    Map<String, String>? uploaded;
    if (attachmentFile != null) {
      uploaded = await uploadSupportAttachment(attachmentFile);
    }

    final messageText = trimmed.isNotEmpty
        ? trimmed
        : 'Sent an attachment (${uploaded?['name'] ?? 'file'})';

    await client.from('support_chat_messages').insert({
      'thread_id': threadId,
      'user_id': user.id,
      'sender_role': 'USER',
      'sender_name': senderName,
      'message': messageText,
      if (uploaded != null) ...{
        'attachment_r2_key': uploaded['key'],
        'attachment_name': uploaded['name'],
        'attachment_mime': uploaded['mime'],
      },
      'is_read': false,
    });

    await client.from('support_chat_threads').update({
      'last_message_preview': messageText,
      'updated_at': DateTime.now().toIso8601String(),
    }).eq('id', threadId);

    // Silence Telegram bot once an admin has already joined the chat!
    final adminJoined = threadState != null &&
        (status != 'OPEN' ||
            threadState['assigned_admin_id'] != null ||
            (threadState['assigned_admin_name']?.toString().trim().isNotEmpty ??
                false));

    if (!adminJoined) {
      await _dispatchTelegramSupportAlert(
        threadId: threadId,
        senderName: senderName,
        message: messageText,
        subject: subject,
      );
    }
  }

  String _escapeHtml(String s) => s
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;');

  Future<void> _dispatchTelegramSupportAlert({
    required String threadId,
    required String senderName,
    required String message,
    required String subject,
  }) async {
    // 1. Try secure Supabase Edge Function first
    try {
      final url = Uri.parse(
        '${AppConfig.supabaseUrl}/functions/v1/support-telegram-notify',
      );
      final res = await http
          .post(
            url,
            headers: _authHeaders(),
            body: jsonEncode({
              'threadId': threadId,
              'message': message,
              'subject': subject,
            }),
          )
          .timeout(const Duration(seconds: 4));
      if (res.statusCode >= 200 && res.statusCode < 300) {
        return;
      }
    } catch (_) {}

    // 2. Fallback: Direct Bot API using .env credentials + active DB chat IDs
    final botToken = AppConfig.telegramBotToken;
    if (botToken.isEmpty) return;

    final Set<String> targetChatIds = {...AppConfig.telegramAdminChatIds};
    try {
      final rpcRes = await client.rpc('get_active_telegram_admin_chat_ids');
      if (rpcRes is List) {
        for (final item in rpcRes) {
          final cid = item?.toString().trim() ?? '';
          if (cid.isNotEmpty) targetChatIds.add(cid);
        }
      }
    } catch (_) {}

    if (targetChatIds.isEmpty) return;

    final user = currentUser;
    final tag = user?.userMetadata?['safi_tag']?.toString().replaceFirst('@', '');
    final email = user?.email ?? '-';
    final text = [
      '🟢 <b>SafiPay Live Support Message</b>',
      '',
      '<b>User:</b> ${_escapeHtml(senderName)}${tag != null && tag.isNotEmpty ? ' (@${_escapeHtml(tag)})' : ''}',
      '<b>Email:</b> ${_escapeHtml(email)}',
      '<b>Topic:</b> ${_escapeHtml(subject)}',
      '<b>Thread:</b> <code>${_escapeHtml(threadId)}</code>',
      '',
      '💬 <b>Message:</b>\n${_escapeHtml(message)}',
    ].join('\n');

    await Future.wait(
      targetChatIds.map((chatId) async {
        try {
          await http
              .post(
                Uri.parse('https://api.telegram.org/bot$botToken/sendMessage'),
                headers: {'Content-Type': 'application/json'},
                body: jsonEncode({
                  'chat_id': chatId,
                  'text': text,
                  'parse_mode': 'HTML',
                }),
              )
              .timeout(const Duration(seconds: 4));
        } catch (_) {}
      }),
    );
  }

  // ===========================================================================
  // TATUM SMART WALLETS (FIXED: USDT -> TRON TRC-20, USDC -> POLYGON NATIVE)
  // ===========================================================================

  Future<StablecoinWalletOverviewModel> getStablecoinWalletOverview() async {
    final user = currentUser;
    final token = client.auth.currentSession?.accessToken;
    if (user == null || token == null || token.isEmpty) {
      return StablecoinWalletOverviewModel.pendingFallback();
    }

    final uri = Uri.parse('${AppConfig.backendApiBaseUrl}/api/wallet/overview');
    if (uri.scheme == 'https' || uri.scheme == 'http') {
      try {
        final res = await http.get(
          uri,
          headers: {
            'Authorization': 'Bearer $token',
            'Accept': 'application/json',
          },
        ).timeout(const Duration(seconds: 28));
        if (res.statusCode >= 200 && res.statusCode < 300) {
          final parsed = jsonDecode(res.body) as Map<String, dynamic>;
          return StablecoinWalletOverviewModel.fromJson(parsed);
        }
      } catch (_) {
        // Fall through to Supabase permanent address read below
      }
    }

    // Fallback direct authenticated read from Supabase tables (read-only, never fabricates addresses)
    try {
      final addrs = await client
          .from('wallet_deposit_addresses')
          .select('asset_symbol, network_key, contract_address, address, environment')
          .eq('user_id', user.id);
      final balances = await client
          .from('wallet_assets')
          .select('asset_symbol, network_key, available_balance, pending_balance, reserved_balance, environment')
          .eq('user_id', user.id);
      final deposits = await client
          .from('wallet_deposits')
          .select()
          .eq('user_id', user.id)
          .order('detected_at', ascending: false)
          .limit(30);

      Map<String, dynamic> buildAsset(String sym) {
        final def = StablecoinAssetModel.defaults(sym);
        final a = (addrs as List).whereType<Map>().firstWhere(
              (r) => r['asset_symbol']?.toString().toUpperCase() == sym,
              orElse: () => const {},
            );
        final b = (balances as List).whereType<Map>().firstWhere(
              (r) => r['asset_symbol']?.toString().toUpperCase() == sym,
              orElse: () => const {},
            );
        final addrStr = a['address']?.toString().trim();
        return {
          'symbol': sym,
          'networkKey': def.networkKey,
          'networkDisplayName': def.networkDisplayName,
          'standard': def.standard,
          'contractAddress': a['contract_address']?.toString() ?? def.contractAddress,
          'decimals': 6,
          'requiredConfirmations': def.requiredConfirmations,
          'depositAddress': (addrStr != null && addrStr.isNotEmpty) ? addrStr : null,
          'availableBalance': b['available_balance']?.toString() ?? '0.000000',
          'pendingBalance': b['pending_balance']?.toString() ?? '0.000000',
          'reservedBalance': b['reserved_balance']?.toString() ?? '0.000000',
        };
      }

      final hasAll = (addrs as List).length >= 2;
      return StablecoinWalletOverviewModel.fromJson({
        'environment': addrs.isNotEmpty
            ? (addrs.first['environment']?.toString() ?? 'testnet')
            : 'testnet',
        'provisioningStatus': hasAll ? 'ACTIVE' : 'PENDING',
        'provisioningNote': hasAll
            ? null
            : 'Connect backend MPC provisioning service to activate permanent deposit addresses.',
        'assets': {
          'USDT': buildAsset('USDT'),
          'USDC': buildAsset('USDC'),
        },
        'deposits': deposits,
      });
    } catch (e) {
      return StablecoinWalletOverviewModel.pendingFallback(
        note: AppException.readable(e),
      );
    }
  }

  Future<Map<String, dynamic>> submitStablecoinWithdrawal({
    required String asset, // USDT | USDC
    required String destinationAddress,
    required String amount,
    String mode = 'submit', // quote | submit
    String? idempotencyKey,
  }) async {
    final token = client.auth.currentSession?.accessToken;
    if (token == null || token.isEmpty) {
      throw const AppException('Not authenticated');
    }
    final uri = Uri.parse('${AppConfig.backendApiBaseUrl}/api/wallet/withdraw');
    final res = await http
        .post(
          uri,
          headers: {
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
          },
          body: jsonEncode({
            'mode': mode,
            'asset': asset.toUpperCase(),
            'destinationAddress': destinationAddress.trim(),
            'amount': amount.trim(),
            if (idempotencyKey != null) 'idempotencyKey': idempotencyKey,
          }),
        )
        .timeout(const Duration(seconds: 20));
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    if (res.statusCode >= 400) {
      throw AppException(data['error']?.toString() ?? 'Withdrawal failed');
    }
    return data;
  }

  Future<Map<String, dynamic>> fundKtapCardFromStablecoin({
    required String sourceAsset, // USDT | USDC
    required String sourceAmount,
    String? cardId,
    String mode = 'execute', // quote | execute
    String? idempotencyKey,
  }) async {
    final token = client.auth.currentSession?.accessToken;
    if (token == null || token.isEmpty) {
      throw const AppException('Not authenticated');
    }
    final uri = Uri.parse('${AppConfig.backendApiBaseUrl}/api/wallet/ktap-fund');
    final res = await http
        .post(
          uri,
          headers: {
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
          },
          body: jsonEncode({
            'mode': mode,
            'sourceAsset': sourceAsset.toUpperCase(),
            'sourceAmount': sourceAmount.trim(),
            if (cardId != null) 'cardId': cardId,
            if (idempotencyKey != null) 'idempotencyKey': idempotencyKey,
          }),
        )
        .timeout(const Duration(seconds: 20));
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    if (res.statusCode >= 400) {
      throw AppException(data['error']?.toString() ?? 'Card funding failed');
    }
    return data;
  }
}
