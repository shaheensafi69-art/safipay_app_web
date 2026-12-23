import 'dart:convert';
import 'dart:math';

import 'package:http/http.dart' as http;

import '../../../app/constants/app_config.dart';
import '../../../core/api/supabase_service.dart';

class DigitalPackageOption {
  final String externalPackageId;
  final double? faceValue;
  final String? faceCurrency;
  final double? priceUsd;
  final double? originalPriceUsd;
  final double? discountPercent;

  const DigitalPackageOption({
    required this.externalPackageId,
    this.faceValue,
    this.faceCurrency,
    this.priceUsd,
    this.originalPriceUsd,
    this.discountPercent,
  });

  String get displayLabel {
    final suffix = externalPackageId.contains('<&>')
        ? externalPackageId.split('<&>').last.trim()
        : externalPackageId.trim();
    if (faceValue != null && faceValue! > 0) {
      final numStr =
          faceValue!.toStringAsFixed(faceValue! % 1 == 0 ? 0 : 2);
      final cur = (faceCurrency ?? '').trim();
      return cur.isNotEmpty ? '$numStr $cur' : numStr;
    }
    return suffix.isNotEmpty ? suffix : externalPackageId;
  }

  factory DigitalPackageOption.fromJson(Map<String, dynamic> json) {
    final fv = json['face_value'] ?? json['faceValue'];
    final p = json['priceUsd'] ?? json['price_usd'];
    final op = json['originalPriceUsd'] ?? json['original_price_usd'];
    final dp = json['discountPercent'] ?? json['discount_percent'];
    return DigitalPackageOption(
      externalPackageId:
          (json['external_package_id'] ?? json['externalPackageId'] ?? '')
              .toString(),
      faceValue: fv is num ? fv.toDouble() : double.tryParse('$fv'),
      faceCurrency:
          (json['face_currency'] ?? json['faceCurrency'])?.toString(),
      priceUsd: p is num ? p.toDouble() : double.tryParse('$p'),
      originalPriceUsd: op is num ? op.toDouble() : double.tryParse('$op'),
      discountPercent: dp is num ? dp.toDouble() : double.tryParse('$dp'),
    );
  }
}

class PhoneLookupResult {
  final bool operatorFound;
  final bool salesEnabled;
  final String? message;
  final String? countryIso2;
  final DigitalProductItem? operatorProduct;
  final List<DigitalPackageOption> packages;
  final List<DigitalProductItem> altOperators;

  const PhoneLookupResult({
    required this.operatorFound,
    required this.salesEnabled,
    this.message,
    this.countryIso2,
    required this.operatorProduct,
    required this.packages,
    this.altOperators = const [],
  });
}

class DigitalProductItem {
  final String offerId;
  final String productId;
  final String title;
  final String description;
  final String countryName;
  final String category;
  final String region;
  final String productType;
  final String recipientType;
  final String? imageRef;
  final int inStock;
  final double priceUsd;
  final double originalPriceUsd;
  final double discountPercent;
  final bool available;
  final List<DigitalPackageOption> packages;

  const DigitalProductItem({
    required this.offerId,
    required this.productId,
    required this.title,
    required this.description,
    required this.countryName,
    required this.category,
    required this.region,
    required this.productType,
    required this.recipientType,
    required this.imageRef,
    required this.inStock,
    required this.priceUsd,
    required this.originalPriceUsd,
    required this.discountPercent,
    required this.available,
    required this.packages,
  });

  bool get isRefill {
    final c = category.toLowerCase();
    final t = productType.toLowerCase();
    return c.contains('refill') ||
        c.contains('top') ||
        t.contains('refill') ||
        recipientType == 'phone_number';
  }

  bool get isEsim {
    final c = category.toLowerCase();
    final t = productType.toLowerCase();
    final n = title.toLowerCase();
    return c.contains('esim') || t.contains('esim') || n.contains('esim');
  }

  bool get isGiftCard => !isRefill && !isEsim;

  String get cleanTitle => title
      .replaceAll(RegExp(r'\bbitrefill\b', caseSensitive: false), 'SafiPay')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  String get cleanDescription => description
      .replaceAll('&nbsp;', ' ')
      .replaceAll('&amp;', '&')
      .replaceAll('&quot;', '"')
      .replaceAll('&#39;', "'")
      .replaceAll('&rsquo;', "'")
      .replaceAll('&lsquo;', "'")
      .replaceAll('&ldquo;', '"')
      .replaceAll('&rdquo;', '"')
      .replaceAll('&ndash;', '–')
      .replaceAll('&mdash;', '—')
      .replaceAll(RegExp(r'\bbitrefill\b', caseSensitive: false), 'SafiPay')
      .replaceAll(RegExp(r'[ \t]+'), ' ')
      .trim();

  /// Formats flat or HTML-derived descriptions into clean, readable paragraphs & bullets.
  List<String> get formattedDescriptionBlocks {
    final text = cleanDescription;
    if (text.isEmpty) return const [];

    // 1. Respect existing newlines if present
    if (text.contains('\n')) {
      return text
          .split(RegExp(r'\n+'))
          .map((s) => s.trim())
          .where((s) => s.isNotEmpty)
          .toList();
    }

    // 2. Break flattened legal/terms clauses into structured blocks
    var structured = text
        .replaceAllMapped(
          RegExp(r'\.\s+(Definition\.|Terms|How to|Note:|Important:|Compatibility|Validity)'),
          (m) => '.\n${m.group(1)}',
        )
        .replaceAllMapped(
          RegExp(r';\s+([A-Z][A-Za-z0-9\s]{1,28}\s+(?:means|is|are|includes))'),
          (m) => '.\n• ${m.group(1)}',
        )
        .replaceAllMapped(
          RegExp(r'\.\s+([A-Z][a-zA-Z\s]{2,26}\s+means\b)'),
          (m) => '.\n• ${m.group(1)}',
        );

    final rawBlocks = structured
        .split('\n')
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();

    // 3. Split overly long paragraphs into crisp 2-sentence blocks
    final result = <String>[];
    for (final block in rawBlocks) {
      if (block.length <= 220 || block.startsWith('•')) {
        result.add(block);
        continue;
      }
      final sentences = block.split(RegExp(r'(?<=\.)\s+'));
      final buf = StringBuffer();
      var count = 0;
      for (final s in sentences) {
        if (buf.isNotEmpty) buf.write(' ');
        buf.write(s);
        count++;
        if (count >= 2 && buf.length >= 140) {
          result.add(buf.toString().trim());
          buf.clear();
          count = 0;
        }
      }
      if (buf.isNotEmpty) result.add(buf.toString().trim());
    }
    return result;
  }

  factory DigitalProductItem.fromJson(
    Map<String, dynamic> json, {
    bool salesEnabled = false,
  }) {
    final rawPkgs = (json['packages'] as List?) ?? const [];
    final pkgs = rawPkgs
        .whereType<Map>()
        .map((e) => DigitalPackageOption.fromJson(Map<String, dynamic>.from(e)))
        .toList();

    final priceRaw = json['priceUsd'] ?? json['price_usd'] ?? 0;
    final origRaw =
        json['originalPriceUsd'] ?? json['original_price_usd'] ?? priceRaw;
    final discRaw = json['discountPercent'] ?? json['discount_percent'] ?? 0;

    return DigitalProductItem(
      offerId: (json['offerId'] ?? json['offer_id'] ?? '').toString(),
      productId: (json['productId'] ?? json['product_id'] ?? '').toString(),
      title: (json['title'] ?? '').toString(),
      description: (json['description'] ?? '').toString(),
      countryName: (json['countryName'] ?? json['country_name'] ?? '').toString(),
      category: (json['category'] ?? 'gift-cards').toString(),
      region: (json['region'] ?? 'GLOBAL').toString(),
      productType:
          (json['productType'] ?? json['product_type'] ?? 'GIFT_CARD').toString(),
      recipientType:
          (json['recipientType'] ?? json['recipient_type'] ?? '').toString(),
      imageRef: json['imageRef']?.toString() ?? json['image_ref']?.toString(),
      inStock: (json['inStock'] ?? json['in_stock'] ?? 0) is num
          ? ((json['inStock'] ?? json['in_stock']) as num).toInt()
          : 0,
      priceUsd: priceRaw is num ? priceRaw.toDouble() : double.tryParse('$priceRaw') ?? 0,
      originalPriceUsd:
          origRaw is num ? origRaw.toDouble() : double.tryParse('$origRaw') ?? 0,
      discountPercent:
          discRaw is num ? discRaw.toDouble() : double.tryParse('$discRaw') ?? 0,
      available: json['available'] == true && salesEnabled,
      packages: pkgs,
    );
  }
}

class DigitalCatalogResponse {
  final bool salesEnabled;
  final List<DigitalProductItem> products;

  const DigitalCatalogResponse({
    required this.salesEnabled,
    required this.products,
  });
}

class _CachedCatalogEntry {
  final DigitalCatalogResponse data;
  final DateTime savedAt;
  const _CachedCatalogEntry(this.data, this.savedAt);
}

class _CachedLookupEntry {
  final PhoneLookupResult data;
  final DateTime savedAt;
  const _CachedLookupEntry(this.data, this.savedAt);
}

class DigitalCatalogService {
  static const _cacheTtl = Duration(minutes: 5);
  static final Map<String, _CachedCatalogEntry> _catalogCache = {};
  static final Map<String, _CachedLookupEntry> _lookupCache = {};

  static String? get _accessToken =>
      SupabaseService().client.auth.currentSession?.accessToken;

  static String _cacheKey({
    String? region,
    String? productType,
    String? category,
    String? search,
  }) =>
      '${(region ?? '').toUpperCase()}|${(productType ?? '').toLowerCase()}|${(category ?? '').toLowerCase()}|${(search ?? '').toLowerCase()}';

  /// Synchronous in-memory cache lookup for instant 0ms screen rendering.
  static DigitalCatalogResponse? getCachedCatalog({
    String? region,
    String? productType,
    String? category,
    String? search,
  }) {
    final key = _cacheKey(
      region: region,
      productType: productType,
      category: category,
      search: search,
    );
    final entry = _catalogCache[key];
    if (entry == null) return null;
    if (DateTime.now().difference(entry.savedAt) > _cacheTtl) {
      _catalogCache.remove(key);
      return null;
    }
    return entry.data;
  }

  static Future<DigitalCatalogResponse> fetchCatalog({
    String? region,
    String? productType,
    String? category,
    String? search,
    bool forceRefresh = false,
    void Function(DigitalCatalogResponse partial)? onPartialBatch,
  }) async {
    final key = _cacheKey(
      region: region,
      productType: productType,
      category: category,
      search: search,
    );
    if (!forceRefresh) {
      final cached = getCachedCatalog(
        region: region,
        productType: productType,
        category: category,
        search: search,
      );
      if (cached != null && cached.products.isNotEmpty) {
        return cached;
      }
    }

    final base = AppConfig.backendApiBaseUrl;
    final queryParams = <String, String>{};
    if (region != null && region.isNotEmpty) {
      queryParams['region'] = region.toUpperCase();
    }
    if (productType != null && productType.isNotEmpty) {
      queryParams['type'] = productType;
    }
    if (category != null && category.isNotEmpty) {
      queryParams['category'] = category;
    }
    if (search != null && search.isNotEmpty) {
      queryParams['search'] = search;
    }

    // For huge Gift Card catalog, stream the first fast batch directly from
    // Supabase view so cards appear immediately (<300ms) while the rest loads.
    final isLargeGiftCardFetch =
        (productType == 'gift-card' || productType == 'GIFT_CARD') &&
            (region == null || region.isEmpty) &&
            (category == null || category.isEmpty) &&
            (search == null || search.isEmpty);

    if (!isLargeGiftCardFetch) {
      try {
        final uri = Uri.parse('$base/api/digital/catalog')
            .replace(queryParameters: queryParams.isEmpty ? null : queryParams);
        final res = await http.get(uri).timeout(const Duration(seconds: 7));
        if (res.statusCode >= 200 && res.statusCode < 300) {
          final json = jsonDecode(res.body) as Map<String, dynamic>;
          final salesEnabled = json['enabled'] == true;
          final list = ((json['products'] as List?) ?? const [])
              .whereType<Map>()
              .map((e) => DigitalProductItem.fromJson(
                    Map<String, dynamic>.from(e),
                    salesEnabled: salesEnabled,
                  ))
              .toList();
          if (list.isNotEmpty || queryParams.isNotEmpty) {
            final result = DigitalCatalogResponse(
              salesEnabled: salesEnabled,
              products: list,
            );
            _catalogCache[key] = _CachedCatalogEntry(result, DateTime.now());
            return result;
          }
        }
      } catch (_) {
        // Fallback to public-safe view on Commerce Supabase
      }
    }

    final supaUrl = AppConfig.commerceSupabaseUrl;
    final pubKey = AppConfig.commerceSupabasePublishableKey;
    final filters = <String>['select=*'];
    if (region != null && region.isNotEmpty) {
      filters.add('region=eq.${Uri.encodeQueryComponent(region.toUpperCase())}');
    }
    if (productType == 'refill' || productType == 'PHONE_REFILL') {
      filters.add('product_type=eq.PHONE_REFILL');
    } else if (productType == 'esim' || productType == 'ESIM') {
      filters.add('product_type=eq.ESIM');
    } else if (productType == 'gift-card' || productType == 'GIFT_CARD') {
      filters.add('product_type=eq.GIFT_CARD');
    }

    final allProducts = <DigitalProductItem>[];
    final firstPageSize = isLargeGiftCardFetch ? 120 : 1000;
    const subsequentPageSize = 1000;
    final maxPages = isLargeGiftCardFetch
        ? 7
        : (region != null || productType != null)
            ? 2
            : 7;

    var offset = 0;
    for (var page = 0; page < maxPages; page++) {
      final pageSize = page == 0 ? firstPageSize : subsequentPageSize;
      final res = await http
          .get(
            Uri.parse(
                '$supaUrl/rest/v1/public_digital_catalog?${filters.join('&')}&limit=$pageSize&offset=$offset'),
            headers: {
              'apikey': pubKey,
              'Authorization': 'Bearer $pubKey',
              'Accept': 'application/json',
            },
          )
          .timeout(const Duration(seconds: 12));

      if (res.statusCode < 200 || res.statusCode >= 300) {
        if (allProducts.isNotEmpty) break;
        throw StateError('Unable to load digital catalog (${res.statusCode})');
      }
      final rows = jsonDecode(res.body) as List;
      final parsed = rows
          .whereType<Map>()
          .map((e) => DigitalProductItem.fromJson(
                Map<String, dynamic>.from(e),
                salesEnabled: false,
              ))
          .toList();
      allProducts.addAll(parsed);
      offset += parsed.length;

      // Deliver page 0 immediately so the UI renders in <300ms!
      if (page == 0 && onPartialBatch != null && allProducts.isNotEmpty) {
        onPartialBatch(DigitalCatalogResponse(
          salesEnabled: false,
          products: List<DigitalProductItem>.from(allProducts),
        ));
      }
      if (parsed.length < pageSize) break;
    }

    final result = DigitalCatalogResponse(
      salesEnabled: false,
      products: allProducts,
    );
    _catalogCache[key] = _CachedCatalogEntry(result, DateTime.now());
    return result;
  }

  static Future<DigitalCatalogResponse> fetchCountryRefillOperators(
    String countryIso2,
  ) {
    return fetchCatalog(
      region: countryIso2.toUpperCase(),
      productType: 'refill',
    );
  }

  static DigitalProductItem _parseLookupOperator(
    Map<String, dynamic> op, {
    required bool salesEnabled,
    List<DigitalPackageOption>? overridePackages,
  }) {
    final rawPkgs = (op['packages'] as List?) ?? const [];
    final pkgs = overridePackages ??
        rawPkgs
            .whereType<Map>()
            .map((e) =>
                DigitalPackageOption.fromJson(Map<String, dynamic>.from(e)))
            .toList();
    return DigitalProductItem(
      offerId: (op['offerId'] ?? '').toString(),
      productId: (op['productId'] ?? '').toString(),
      title: (op['title'] ?? '').toString(),
      description: (op['description'] ?? '').toString(),
      countryName: (op['countryName'] ?? '').toString(),
      category: 'refill',
      region: (op['region'] ?? 'GLOBAL').toString(),
      productType: 'PHONE_REFILL',
      recipientType: 'phone_number',
      imageRef: op['imageRef']?.toString(),
      inStock: op['inStock'] == true ? 100 : 0,
      priceUsd: pkgs.isNotEmpty ? (pkgs.first.priceUsd ?? 0) : 0,
      originalPriceUsd:
          pkgs.isNotEmpty ? (pkgs.first.originalPriceUsd ?? 0) : 0,
      discountPercent: pkgs.isNotEmpty ? (pkgs.first.discountPercent ?? 0) : 0,
      available: salesEnabled,
      packages: pkgs,
    );
  }

  static Future<PhoneLookupResult> lookupPhone(
    String phoneE164, {
    String? fallbackCountryIso2,
  }) async {
    final cleaned = phoneE164.replaceAll(RegExp(r'[\s\-()]'), '').trim();
    final lookupKey = '$cleaned|${(fallbackCountryIso2 ?? '').toUpperCase()}';
    final cached = _lookupCache[lookupKey];
    if (cached != null &&
        DateTime.now().difference(cached.savedAt) <= _cacheTtl) {
      return cached.data;
    }
    try {
      final res = await http
          .post(
            Uri.parse('${AppConfig.backendApiBaseUrl}/api/digital/phone-lookup'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'phoneNumber': cleaned,
              if (fallbackCountryIso2 != null && fallbackCountryIso2.isNotEmpty)
                'countryIso2': fallbackCountryIso2.toUpperCase(),
            }),
          )
          .timeout(const Duration(seconds: 6));
      if (res.statusCode >= 200 && res.statusCode < 300) {
        final json = jsonDecode(res.body) as Map<String, dynamic>;
        final salesEnabled = json['salesEnabled'] == true;
        final found = json['operatorFound'] == true && json['operator'] is Map;
        if (found) {
          final op = Map<String, dynamic>.from(json['operator'] as Map);
          final rawPkgs = (json['packages'] as List?) ?? const [];
          final pkgs = rawPkgs
              .whereType<Map>()
              .map((e) =>
                  DigitalPackageOption.fromJson(Map<String, dynamic>.from(e)))
              .toList();
          final product = _parseLookupOperator(
            op,
            salesEnabled: salesEnabled,
            overridePackages: pkgs,
          );
          final result = PhoneLookupResult(
            operatorFound: true,
            salesEnabled: salesEnabled,
            countryIso2: json['countryIso2']?.toString(),
            operatorProduct: product,
            packages: pkgs,
          );
          _lookupCache[lookupKey] = _CachedLookupEntry(result, DateTime.now());
          return result;
        }
        final rawAlts = (json['altOperators'] as List?) ?? const [];
        final altOps = rawAlts
            .whereType<Map>()
            .map((e) => _parseLookupOperator(
                  Map<String, dynamic>.from(e),
                  salesEnabled: salesEnabled,
                ))
            .toList();
        final result = PhoneLookupResult(
          operatorFound: false,
          salesEnabled: salesEnabled,
          message: json['message']?.toString(),
          countryIso2: json['countryIso2']?.toString(),
          operatorProduct: null,
          packages: const [],
          altOperators: altOps,
        );
        _lookupCache[lookupKey] = _CachedLookupEntry(result, DateTime.now());
        return result;
      } else if (res.statusCode >= 400 && res.statusCode < 500) {
        final json = jsonDecode(res.body) as Map<String, dynamic>;
        return PhoneLookupResult(
          operatorFound: false,
          salesEnabled: false,
          message: json['error']?.toString(),
          operatorProduct: null,
          packages: const [],
        );
      }
    } catch (_) {
      // Fallback to synced country refill operators from public_digital_catalog
    }

    if (fallbackCountryIso2 != null && fallbackCountryIso2.isNotEmpty) {
      final supaUrl = AppConfig.commerceSupabaseUrl;
      final pubKey = AppConfig.commerceSupabasePublishableKey;
      final iso = Uri.encodeQueryComponent(fallbackCountryIso2.toUpperCase());
      final res = await http
          .get(
            Uri.parse(
                '$supaUrl/rest/v1/public_digital_catalog?product_type=eq.PHONE_REFILL&region=eq.$iso&select=*&limit=50'),
            headers: {
              'apikey': pubKey,
              'Authorization': 'Bearer $pubKey',
            },
          )
          .timeout(const Duration(seconds: 12));
      if (res.statusCode >= 200 && res.statusCode < 300) {
        final list = (jsonDecode(res.body) as List)
            .whereType<Map>()
            .map((e) => DigitalProductItem.fromJson(
                  Map<String, dynamic>.from(e),
                  salesEnabled: false,
                ))
            .toList();
        if (list.isNotEmpty) {
          return PhoneLookupResult(
            operatorFound: false,
            salesEnabled: false,
            operatorProduct: null,
            packages: const [],
            altOperators: list,
          );
        }
      }
    }

    return const PhoneLookupResult(
      operatorFound: false,
      salesEnabled: false,
      operatorProduct: null,
      packages: [],
    );
  }

  static Future<Map<String, dynamic>> createQuote({
    required String offerId,
    required int quantity,
    required String walletId,
    String? packageId,
  }) async {
    final token = _accessToken;
    if (token == null || token.isEmpty) {
      throw StateError('Please sign in to continue.');
    }
    final res = await http
        .post(
          Uri.parse('${AppConfig.backendApiBaseUrl}/api/digital/quotes'),
          headers: {
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
          },
          body: jsonEncode({
            'offerId': offerId,
            'quantity': quantity,
            'walletId': walletId,
            if (packageId != null && packageId.isNotEmpty)
              'packageId': packageId,
          }),
        )
        .timeout(const Duration(seconds: 20));
    final json = jsonDecode(res.body) as Map<String, dynamic>;
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw StateError(json['error']?.toString() ?? 'Quote failed');
    }
    return json;
  }

  static Future<Map<String, dynamic>> placeOrder({
    required String quoteId,
    String? packageId,
    String? phoneNumber,
  }) async {
    final token = _accessToken;
    if (token == null || token.isEmpty) {
      throw StateError('Please sign in to continue.');
    }
    final rand = Random.secure();
    final idempotencyKey =
        'sp_${DateTime.now().microsecondsSinceEpoch}_${rand.nextInt(1 << 31)}';
    final res = await http
        .post(
          Uri.parse('${AppConfig.backendApiBaseUrl}/api/digital/orders'),
          headers: {
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
            'Idempotency-Key': idempotencyKey,
          },
          body: jsonEncode({
            'quoteId': quoteId,
            if (packageId != null) 'packageId': packageId,
            if (phoneNumber != null && phoneNumber.isNotEmpty)
              'phoneNumber': phoneNumber,
          }),
        )
        .timeout(const Duration(seconds: 120));
    final json = jsonDecode(res.body) as Map<String, dynamic>;
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw StateError(json['error']?.toString() ?? 'Order failed');
    }
    return json;
  }

  static Future<List<Map<String, dynamic>>> fetchMyOrders() async {
    final token = _accessToken;
    if (token == null || token.isEmpty) {
      throw StateError('Please sign in to view your orders.');
    }
    final res = await http
        .get(
          Uri.parse('${AppConfig.backendApiBaseUrl}/api/digital/orders'),
          headers: {
            'Authorization': 'Bearer $token',
            'Accept': 'application/json',
          },
        )
        .timeout(const Duration(seconds: 20));
    final json = jsonDecode(res.body) as Map<String, dynamic>;
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw StateError(json['error']?.toString() ?? 'Failed to load orders');
    }
    final list = (json['orders'] as List?) ?? const [];
    return list
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
  }

  static Future<List<Map<String, dynamic>>> revealOrderCodes(
    String orderId,
  ) async {
    final token = _accessToken;
    if (token == null || token.isEmpty) {
      throw StateError('Please sign in to reveal redeem codes.');
    }
    final res = await http
        .post(
          Uri.parse(
              '${AppConfig.backendApiBaseUrl}/api/digital/orders/$orderId/reveal'),
          headers: {
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
          },
        )
        .timeout(const Duration(seconds: 20));
    final json = jsonDecode(res.body) as Map<String, dynamic>;
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw StateError(
          json['error']?.toString() ?? 'Unable to reveal redeem codes');
    }
    final pins = (json['pins'] as List?) ?? const [];
    return pins
        .map((e) => e is Map
            ? Map<String, dynamic>.from(e)
            : <String, dynamic>{'pin': e.toString()})
        .toList();
  }
}
