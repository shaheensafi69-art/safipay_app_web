import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

import '../../../app/constants/app_config.dart';
import '../../../app/localization/app_localizations.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/api/supabase_service.dart';
import '../../../shared/widgets/safipay_components.dart';

import '../../../shared/widgets/app_back_navigation_scope.dart';

class DigitalCardsScreen extends StatefulWidget {
  final String initialTab;

  const DigitalCardsScreen({super.key, this.initialTab = 'gift_cards'});

  @override
  State<DigitalCardsScreen> createState() => _DigitalCardsScreenState();
}

class _DigitalCardsScreenState extends State<DigitalCardsScreen> {
  final _searchCtrl = TextEditingController();
  bool _loading = true;
  bool _enabled = false;
  String? _error;
  List<Map<String, dynamic>> _products = const [];
  List<Map<String, dynamic>> _orders = const [];
  final String _selectedRegion = 'ALL';
  late String _activeTab;

  @override
  void initState() {
    super.initState();
    _activeTab = const {'gift_cards', 'refill', 'esim'}.contains(widget.initialTab)
        ? widget.initialTab
        : 'gift_cards';
    _load();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  String? get _accessToken =>
      SupabaseService().client.auth.currentSession?.accessToken;

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final base = AppConfig.backendApiBaseUrl;
      final q = Uri.encodeQueryComponent(_searchCtrl.text.trim());
      final reg = Uri.encodeQueryComponent(_selectedRegion);
      final catRes = await http
          .get(Uri.parse('$base/api/digital/catalog?search=$q&region=$reg'))
          .timeout(const Duration(seconds: 20));
      if (catRes.statusCode >= 200 && catRes.statusCode < 300) {
        final json = jsonDecode(catRes.body) as Map<String, dynamic>;
        _enabled = json['enabled'] == true;
        _products = ((json['products'] as List?) ?? const [])
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList();
      }

      final token = _accessToken;
      if (token != null && token.isNotEmpty) {
        final ordRes = await http
            .get(
              Uri.parse('$base/api/digital/orders'),
              headers: {'Authorization': 'Bearer $token'},
            )
            .timeout(const Duration(seconds: 20));
        if (ordRes.statusCode >= 200 && ordRes.statusCode < 300) {
          final json = jsonDecode(ordRes.body) as Map<String, dynamic>;
          _orders = ((json['orders'] as List?) ?? const [])
              .map((e) => Map<String, dynamic>.from(e as Map))
              .toList();
        }
      }
    } catch (e) {
      _error = e.toString();
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _startPurchase(Map<String, dynamic> product) async {
    final token = _accessToken;
    if (token == null || token.isEmpty) return;
    final base = AppConfig.backendApiBaseUrl;
    try {
      final quoteRes = await http
          .post(
            Uri.parse('$base/api/digital/quotes'),
            headers: {
              'Authorization': 'Bearer $token',
              'Content-Type': 'application/json',
            },
            body: jsonEncode({
              'offerId': product['offerId'],
              'quantity': 1,
              'walletId': 'primary',
            }),
          )
          .timeout(const Duration(seconds: 20));
      final quoteJson = jsonDecode(quoteRes.body) as Map<String, dynamic>;
      if (quoteRes.statusCode < 200 || quoteRes.statusCode >= 300) {
        throw StateError(quoteJson['error']?.toString() ?? 'Quote failed');
      }
      if (!mounted) return;

      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(product['title']?.toString() ?? 'Gift Card'),
          content: Text(
            'Region: ${quoteJson['region']}\n'
            'Total: \$${(quoteJson['totalUsd'] as num).toStringAsFixed(2)} USD\n'
            'Includes SafiPay service fee: \$${(quoteJson['feeUsd'] as num).toStringAsFixed(2)}',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(context.tr('Cancel')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(context.tr('Confirm')),
            ),
          ],
        ),
      );
      if (confirmed != true) return;

      final rand = Random.secure();
      final idempotencyKey =
          'sp_${DateTime.now().microsecondsSinceEpoch}_${rand.nextInt(1 << 31)}';
      final orderRes = await http
          .post(
            Uri.parse('$base/api/digital/orders'),
            headers: {
              'Authorization': 'Bearer $token',
              'Content-Type': 'application/json',
              'Idempotency-Key': idempotencyKey,
            },
            body: jsonEncode({'quoteId': quoteJson['quoteId']}),
          )
          .timeout(const Duration(seconds: 125));
      final orderJson = jsonDecode(orderRes.body) as Map<String, dynamic>;
      if (orderRes.statusCode < 200 || orderRes.statusCode >= 300) {
        throw StateError(orderJson['error']?.toString() ?? 'Order failed');
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Order ${orderJson['state']}')),
      );
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString())),
      );
    }
  }

  Future<void> _revealOrder(String orderId) async {
    final token = _accessToken;
    if (token == null || token.isEmpty) return;
    final base = AppConfig.backendApiBaseUrl;
    try {
      final res = await http.post(
        Uri.parse('$base/api/digital/orders/$orderId/reveal'),
        headers: {'Authorization': 'Bearer $token'},
      );
      final json = jsonDecode(res.body) as Map<String, dynamic>;
      if (res.statusCode < 200 || res.statusCode >= 300) {
        throw StateError(json['error']?.toString() ?? 'Unable to reveal code');
      }
      final pins = ((json['pins'] as List?) ?? const [])
          .map((p) => jsonEncode(p))
          .join('\n');
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Digital Card Code'),
          content: SelectableText(pins.isEmpty ? 'No code returned' : pins),
          actions: [
            TextButton(
              onPressed: () {
                Clipboard.setData(ClipboardData(text: pins));
                Navigator.pop(ctx);
              },
              child: const Text('Copy'),
            ),
          ],
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString())),
      );
    }
  }

  List<Map<String, dynamic>> get _filteredByTab {
    return _products.where((p) {
      final cat = (p['category']?.toString() ?? '').toLowerCase();
      final title = (p['title']?.toString() ?? '').toLowerCase();
      if (_activeTab == 'refill') {
        return cat.contains('refill') || cat.contains('top') || cat.contains('mobile');
      }
      if (_activeTab == 'esim') {
        return cat.contains('esim') || title.contains('esim');
      }
      return !cat.contains('refill') && !cat.contains('esim') && !title.contains('esim');
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.safiColors;
    final tabProducts = _filteredByTab;
    return Scaffold(
      backgroundColor: c.background,
      appBar: AppBar(leading: const SafiBackButton(), 
        title: Text(
          _activeTab == 'refill'
              ? context.tr('Mobile Top-Up')
              : _activeTab == 'esim'
                  ? context.tr('Travel eSIM')
                  : context.tr('Gift Cards & Gaming'),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Row(
              children: [
                for (final item in const [
                  ('gift_cards', 'Gift Cards', Icons.card_giftcard_rounded),
                  ('refill', 'Top-Up', Icons.phone_android_rounded),
                  ('esim', 'eSIM', Icons.sim_card_rounded),
                ])
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      child: ChoiceChip(
                        avatar: Icon(item.$3, size: 16),
                        label: Text(
                          context.tr(item.$2),
                          overflow: TextOverflow.ellipsis,
                        ),
                        selected: _activeTab == item.$1,
                        onSelected: (_) => setState(() => _activeTab = item.$1),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            SafiClayContainer(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              child: TextField(
                controller: _searchCtrl,
                onSubmitted: (_) => _load(),
                decoration: InputDecoration(
                  border: InputBorder.none,
                  icon: const Icon(Icons.search),
                  hintText: context.tr('Search gift cards, top-ups or eSIMs...'),
                ),
              ),
            ),
            const SizedBox(height: 12),
            if (_loading)
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(32),
                  child: CircularProgressIndicator(),
                ),
              )
            else if (!_enabled || tabProducts.isEmpty)
              SafiClayContainer(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    Icon(
                      _activeTab == 'refill'
                          ? Icons.phone_android_rounded
                          : _activeTab == 'esim'
                              ? Icons.sim_card_rounded
                              : Icons.card_giftcard_rounded,
                      size: 40,
                      color: c.primary,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      _activeTab == 'refill'
                          ? context.tr('Mobile Top-Up Unavailable')
                          : _activeTab == 'esim'
                              ? context.tr('Travel eSIM Unavailable')
                              : context.tr('Gift Cards Unavailable'),
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                        color: c.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _error ??
                          context.tr(
                              'Live provider catalog is awaiting activation. No demo products are shown in production.'),
                      textAlign: TextAlign.center,
                      style: TextStyle(color: c.textSecondary, fontSize: 12.5),
                    ),
                  ],
                ),
              )
            else
              ...tabProducts.map((p) {
                final avail = p['available'] == true;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: SafiClayContainer(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        if (p['imageRef'] != null &&
                            p['imageRef'].toString().isNotEmpty) ...[
                          ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: Image.network(
                              p['imageRef'].toString(),
                              width: 52,
                              height: 36,
                              fit: BoxFit.contain,
                              errorBuilder: (_, __, ___) =>
                                  const Icon(Icons.card_giftcard_rounded),
                            ),
                          ),
                          const SizedBox(width: 12),
                        ],
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                p['title']?.toString() ?? '',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: c.textPrimary,
                                ),
                              ),
                              if ((p['description']?.toString() ?? '')
                                  .isNotEmpty) ...[
                                const SizedBox(height: 2),
                                Text(
                                  p['description'].toString(),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: c.textSecondary,
                                  ),
                                ),
                              ],
                              const SizedBox(height: 4),
                              Text(
                                '${p['category'] ?? 'Gift Card'} • ${p['region']} • Stock: ${p['inStock']}',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: c.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            if (((p['discountPercent'] as num?) ?? 0) > 0)
                              Container(
                                margin: const EdgeInsets.only(bottom: 4),
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: Colors.red.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  '-${(p['discountPercent'] as num).toStringAsFixed(1)}%',
                                  style: const TextStyle(
                                    color: Colors.red,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            FilledButton(
                              onPressed:
                                  avail ? () => _startPurchase(p) : null,
                              child: Text(
                                '\$${((p['priceUsd'] as num?) ?? 0).toStringAsFixed(2)}',
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              }),
            if (_orders.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text(
                context.tr('Recent Digital Orders'),
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: c.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              ..._orders.map((o) {
                final completed = o['state'] == 'COMPLETED';
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: SafiClayContainer(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Order ${o['id'].toString().substring(0, 8)}',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: c.textPrimary,
                                ),
                              ),
                              Text(
                                '${o['state']} • \$${((o['sale_total_minor'] as num) / 100).toStringAsFixed(2)}',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: c.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (completed)
                          TextButton(
                            onPressed: () => _revealOrder(o['id'].toString()),
                            child: const Text('Reveal Code'),
                          ),
                      ],
                    ),
                  ),
                );
              }),
            ],
          ],
        ),
      ),
    );
  }
}
