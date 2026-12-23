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

class DigitalCatalogService {
  static String? get _accessToken =>
      SupabaseService().client.auth.currentSession?.accessToken;

  static Future<DigitalCatalogResponse> fetchCatalog({
    String? region,
    String? productType,
    String? category,
    String? search,
  }) async {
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

    try {
      final uri = Uri.parse('$base/api/digital/catalog')
          .replace(queryParameters: queryParams.isEmpty ? null : queryParams);
      final res = await http.get(uri).timeout(const Duration(seconds: 10));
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
          return DigitalCatalogResponse(
            salesEnabled: salesEnabled,
            products: list,
          );
        }
      }
    } catch (_) {
      // Fallback to public-safe view on Commerce Supabase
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
    const pageSize = 1000;
    final maxPages = (region != null || productType != null) ? 2 : 7;
    for (var page = 0; page < maxPages; page++) {
      final offset = page * pageSize;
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
          .timeout(const Duration(seconds: 15));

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
      if (parsed.length < pageSize) break;
    }

    return DigitalCatalogResponse(salesEnabled: false, products: allProducts);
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
          .timeout(const Duration(seconds: 15));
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
          return PhoneLookupResult(
            operatorFound: true,
            salesEnabled: salesEnabled,
            countryIso2: json['countryIso2']?.toString(),
            operatorProduct: product,
            packages: pkgs,
          );
        }
        final rawAlts = (json['altOperators'] as List?) ?? const [];
        final altOps = rawAlts
            .whereType<Map>()
            .map((e) => _parseLookupOperator(
                  Map<String, dynamic>.from(e),
                  salesEnabled: salesEnabled,
                ))
            .toList();
        return PhoneLookupResult(
          operatorFound: false,
          salesEnabled: salesEnabled,
          message: json['message']?.toString(),
          countryIso2: json['countryIso2']?.toString(),
          operatorProduct: null,
          packages: const [],
          altOperators: altOps,
        );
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
}
