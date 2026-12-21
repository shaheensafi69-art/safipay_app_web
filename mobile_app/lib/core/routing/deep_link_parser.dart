// ==============================================================================
// SAFIPAY CENTRALIZED DEEP LINK PARSER, SANITIZER & UNIVERSAL URL BUILDER
// File: lib/core/routing/deep_link_parser.dart
// Supports:
//   - https://safipay.net/pay?tag=...&amount=...&note=...
//   - https://www.safipay.net/pay/<tag>
//   - https://safipay.net/p/<tag>
//   - safipay://pay?tag=...&amount=...&note=...  & safipay://pay/<tag>
//   - https://safipay.net/request?...  & safipay://request?...
//   - safipay://cards | wallet | funding | activity | support | login-callback
// ==============================================================================

import 'package:safipay_app/core/utils/payment_amount.dart';
class SafiDeepLink {
  SafiDeepLink._();

  static const String webDomain = 'safipay.net';
  static const String appScheme = 'safipay';

  static const Set<String> _trustedWebHosts = {
    'safipay.net',
    'www.safipay.net',
  };

  static const Set<String> _allowedInternalPrefixes = {
    '/home',
    '/pay',
    '/transfers',
    '/receive',
    '/wallet',
    '/funding',
    '/cards',
    '/contacts',
    '/activity',
    '/transactions',
    '/notifications',
    '/support',
    '/profile',
    '/visa-direct',
    '/kyc',
    '/security',
  };

  /// Normalizes a `@SafiTag`, stripping `@` and disallowed characters.
  static String sanitizeTag(String? raw) {
    if (raw == null) return '';
    final trimmed = raw.trim().replaceFirst(RegExp(r'^@+'), '');
    final cleaned = trimmed.replaceAll(RegExp(r'[^A-Za-z0-9._@-]'), '');
    return cleaned.length > 48 ? cleaned.substring(0, 48) : cleaned;
  }

  /// Validates and formats a positive USD amount query value.
  static String? sanitizeAmount(String? raw) {
    if (raw == null) return null;
    final cleaned = raw.trim().replaceAll('٫', '.');
    if (cleaned.isEmpty) return null;
    final val = parsePaymentAmount(cleaned);
    if (val == null || !val.isFinite || val <= 0 || val > 1000000) {
      return null;
    }
    return val == val.roundToDouble() && !cleaned.contains('.')
        ? val.toStringAsFixed(0)
        : val.toStringAsFixed(2);
  }

  /// Trims and bounds optional payment memo notes.
  static String? sanitizeNote(String? raw) {
    if (raw == null) return null;
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    return trimmed.length > 140 ? trimmed.substring(0, 140) : trimmed;
  }

  /// Ensures redirect targets are strictly safe, relative SafiPay internal paths.
  static String? sanitizeInternalRedirect(String? raw) {
    if (raw == null) return null;
    var candidate = raw.trim();
    if (candidate.isEmpty) return null;

    if (candidate.startsWith('%2F') || candidate.startsWith('%2f')) {
      try {
        candidate = Uri.decodeComponent(candidate);
      } catch (_) {}
    }

    final parsed = Uri.tryParse(candidate);
    if (parsed == null) return null;

    // External URL? Only allow trusted safipay.net or safipay:// converted to internal route
    if (parsed.hasScheme || parsed.host.isNotEmpty) {
      return resolveDeepLinkLocation(parsed);
    }

    if (!candidate.startsWith('/') || candidate.startsWith('//')) {
      return null;
    }

    final p = parsed.path;
    final allowed = _allowedInternalPrefixes.any(
      (prefix) => p == prefix || p.startsWith('$prefix/'),
    );
    return allowed ? parsed.toString() : null;
  }

  /// Checks whether the incoming URI is a Supabase / SafiPay Auth callback.
  static bool isAuthCallbackUri(Uri uri) {
    if (uri.scheme == appScheme && uri.host == 'login-callback') {
      return true;
    }
    if ((uri.scheme == 'https' || uri.scheme == 'http') &&
        _trustedWebHosts.contains(uri.host.toLowerCase())) {
      return uri.path == '/auth/callback' ||
          uri.path == '/login-callback' ||
          uri.path.startsWith('/auth/');
    }
    return uri.path == '/login-callback' || uri.path == '/auth/callback';
  }

  /// Parses an incoming Universal Link, App Link, `safipay://` URI, or path into
  /// a canonical internal GoRouter location (or `null` if not a deep-link route).
  static String? resolveDeepLinkLocation(Uri uri) {
    final scheme = uri.scheme.toLowerCase();
    final host = uri.host.toLowerCase();

    // Reject untrusted external web domains
    if ((scheme == 'https' || scheme == 'http') &&
        !_trustedWebHosts.contains(host)) {
      return null;
    }
    if (uri.hasScheme &&
        scheme != appScheme &&
        scheme != 'https' &&
        scheme != 'http') {
      return null;
    }

    // Derive logical target segments:
    // - safipay://pay/sahel  -> target = 'pay', extraSegments = ['sahel']
    // - https://safipay.net/pay/sahel -> target = 'pay', extraSegments = ['sahel']
    // - /pay -> target = 'pay', extraSegments = []
    String targetSegment = '';
    List<String> subSegments = const [];

    if (scheme == appScheme && host.isNotEmpty) {
      targetSegment = host;
      subSegments = uri.pathSegments.where((s) => s.isNotEmpty).toList();
    } else {
      final segs = uri.pathSegments.where((s) => s.isNotEmpty).toList();
      if (segs.isEmpty) return null;
      targetSegment = segs.first.toLowerCase();
      subSegments = segs.length > 1 ? segs.sublist(1) : const [];
    }

    final qp = uri.queryParameters;

    // 1. /pay | /p | safipay://pay
    if (targetSegment == 'pay' || targetSegment == 'p') {
      final tagCandidate = qp['tag'] ??
          qp['to'] ??
          qp['recipient'] ??
          qp['user'] ??
          (subSegments.isNotEmpty ? subSegments.first : null);
      final tag = sanitizeTag(tagCandidate);
      final amount = sanitizeAmount(qp['amount'] ?? qp['usd'] ?? qp['value']);
      final note = sanitizeNote(qp['note'] ?? qp['memo'] ?? qp['reason']);
      final tabRaw = qp['tab']?.toLowerCase();
      final tab = tabRaw == 'visa' || tabRaw == 'crypto' ? tabRaw : null;
      final requestId = qp['requestId']?.trim().isNotEmpty == true
          ? qp['requestId']!.trim()
          : qp['request_id']?.trim();

      return buildInternalPayPath(
        tag: tag.isNotEmpty ? tag : null,
        amount: amount,
        note: note,
        tab: tab,
        requestId: requestId,
      );
    }

    // 2. /request | safipay://request
    if (targetSegment == 'request' || targetSegment == 'receive') {
      final tagCandidate = qp['tag'] ??
          qp['from'] ??
          (subSegments.isNotEmpty ? subSegments.first : null);
      final tag = sanitizeTag(tagCandidate);
      final amount = sanitizeAmount(qp['amount'] ?? qp['usd']);
      final note = sanitizeNote(qp['note'] ?? qp['memo']);
      final outQp = <String, String>{};
      if (tag.isNotEmpty) outQp['tag'] = tag;
      if (amount != null) outQp['amount'] = amount;
      if (note != null) outQp['note'] = note;
      return Uri(
        path: '/receive',
        queryParameters: outQp.isEmpty ? null : outQp,
      ).toString();
    }

    // 3. /cards | safipay://cards
    if (targetSegment == 'cards') {
      if (subSegments.isNotEmpty) {
        final sub = subSegments.first.toLowerCase();
        if (sub == 'order') return '/cards/order';
        if (sub == 'transactions') return '/cards/transactions';
      }
      if (uri.hasScheme) return '/cards';
      return null;
    }

    // 4. /wallet | /funding | /activity | /transactions | /contacts | /support
    if (targetSegment == 'wallet' && uri.hasScheme) return '/wallet';
    if (targetSegment == 'funding') {
      if (subSegments.isNotEmpty && subSegments.first.toLowerCase() == 'history') {
        return '/funding/history';
      }
      if (uri.hasScheme) return '/funding';
      return null;
    }
    if ((targetSegment == 'activity' || targetSegment == 'transactions') &&
        uri.hasScheme) {
      return '/activity';
    }
    if (targetSegment == 'contacts' && uri.hasScheme) return '/contacts';
    if (targetSegment == 'support') {
      if (subSegments.isNotEmpty) {
        final sub = subSegments.first.toLowerCase();
        if (sub == 'chat') return '/support/chat';
        if (sub == 'ticket') return '/support/ticket';
      }
      if (uri.hasScheme) return '/support';
      return null;
    }

    if (targetSegment == 'send-crypto') {
      return '/pay?tab=crypto';
    }

    // 5. External scheme safipay://transfers?tag=...
    if (targetSegment == 'transfers' && uri.hasScheme) {
      final tag = sanitizeTag(qp['tag'] ?? qp['to']);
      final amount = sanitizeAmount(qp['amount'] ?? qp['usd']);
      final note = sanitizeNote(qp['note'] ?? qp['memo']);
      return buildInternalPayPath(
        tag: tag.isNotEmpty ? tag : null,
        amount: amount,
        note: note,
        routePath: '/transfers',
      );
    }

    return null;
  }

  /// Builds canonical internal GoRouter path `/pay?...` (or `/transfers?...`).
  static String buildInternalPayPath({
    String routePath = '/pay',
    String? tag,
    String? amount,
    String? note,
    String? tab,
    String? requestId,
  }) {
    final qp = <String, String>{};
    final cleanTag = sanitizeTag(tag);
    if (cleanTag.isNotEmpty) qp['tag'] = cleanTag;
    final cleanAmt = sanitizeAmount(amount);
    if (cleanAmt != null) qp['amount'] = cleanAmt;
    final cleanNote = sanitizeNote(note);
    if (cleanNote != null) qp['note'] = cleanNote;
    if (tab == 'visa' || tab == 'crypto') qp['tab'] = tab!;
    if (requestId != null && requestId.trim().isNotEmpty) {
      qp['requestId'] = requestId.trim();
    }
    return Uri(
      path: routePath,
      queryParameters: qp.isEmpty ? null : qp,
    ).toString();
  }

  /// Builds shareable HTTPS Universal / Camera-scannable Pay URL:
  /// `https://safipay.net/pay?tag=...&amount=...&note=...`
  static String buildUniversalPayUrl({
    required String tag,
    double? amountUsd,
    String? note,
    String? requestId,
  }) {
    final cleanTag = sanitizeTag(tag);
    final qp = <String, String>{
      'tag': cleanTag.isNotEmpty ? cleanTag : 'safipay_user',
    };
    if (amountUsd != null && amountUsd > 0 && amountUsd <= 1000000) {
      qp['amount'] = amountUsd.toStringAsFixed(2);
    }
    final cleanNote = sanitizeNote(note);
    if (cleanNote != null) qp['note'] = cleanNote;
    if (requestId != null && requestId.trim().isNotEmpty) {
      qp['requestId'] = requestId.trim();
    }
    return Uri.https(webDomain, '/pay', qp).toString();
  }

  /// Builds direct custom-scheme fallback link: `safipay://pay?tag=...`
  static String buildAppSchemePayUrl({
    required String tag,
    double? amountUsd,
    String? note,
  }) {
    final cleanTag = sanitizeTag(tag);
    final qp = <String, String>{
      'tag': cleanTag.isNotEmpty ? cleanTag : 'safipay_user',
    };
    if (amountUsd != null && amountUsd > 0 && amountUsd <= 1000000) {
      qp['amount'] = amountUsd.toStringAsFixed(2);
    }
    final cleanNote = sanitizeNote(note);
    if (cleanNote != null) qp['note'] = cleanNote;
    return Uri(scheme: appScheme, host: 'pay', queryParameters: qp).toString();
  }
}
