import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/localization/app_localizations.dart';
import '../../../app/theme/app_theme.dart';
import '../../../shared/models/country_data.dart';
import '../../../shared/widgets/country_picker.dart';
import '../../../shared/widgets/safipay_components.dart';
import '../data/digital_catalog_service.dart';

import '../../../shared/widgets/app_back_navigation_scope.dart';

class GiftCardsStoreScreen extends StatefulWidget {
  const GiftCardsStoreScreen({super.key});

  @override
  State<GiftCardsStoreScreen> createState() => _GiftCardsStoreScreenState();
}

class _GiftCardsStoreScreenState extends State<GiftCardsStoreScreen> {
  final _searchCtrl = TextEditingController();
  bool _loading = true;
  bool _salesEnabled = false;
  String? _error;
  List<DigitalProductItem> _items = const [];
  String _selectedCat = 'ALL';
  String? _selectedCountryIso;
  int _visibleCount = 40;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load({bool forceRefresh = false}) async {
    final cached = forceRefresh
        ? null
        : DigitalCatalogService.getCachedCatalog(productType: 'gift-card');
    if (cached != null && cached.products.isNotEmpty) {
      setState(() {
        _salesEnabled = cached.salesEnabled;
        _items = cached.products
            .where((p) =>
                p.isGiftCard && !p.title.toLowerCase().contains('test product'))
            .toList();
        _loading = false;
        _error = null;
      });
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await DigitalCatalogService.fetchCatalog(
        productType: 'gift-card',
        forceRefresh: forceRefresh,
        onPartialBatch: (partial) {
          if (!mounted) return;
          setState(() {
            _salesEnabled = partial.salesEnabled;
            _items = partial.products
                .where((p) =>
                    p.isGiftCard &&
                    !p.title.toLowerCase().contains('test product'))
                .toList();
            _loading = false;
          });
        },
      );
      if (!mounted) return;
      setState(() {
        _salesEnabled = res.salesEnabled;
        _items = res.products
            .where((p) =>
                p.isGiftCard && !p.title.toLowerCase().contains('test product'))
            .toList();
      });
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Set<String> get _allowedCountryCodes => _items
      .map((e) => e.region.toUpperCase())
      .where((r) => r.length == 2 && r != 'XI' && r != 'XX')
      .toSet();

  Future<void> _pickCountry() async {
    final allowed = _allowedCountryCodes;
    final picked = await showCountryPickerSheet(
      context: context,
      title: context.tr('Filter by Country'),
      selectedIso2: _selectedCountryIso,
      allowedIso2Codes: allowed.isEmpty ? null : allowed,
    );
    if (picked != null && mounted) {
      setState(() {
        _selectedCountryIso = picked.iso2.toUpperCase();
        _visibleCount = 40;
      });
    }
  }

  String _formatCategory(String raw) {
    if (raw == 'ALL') return 'All';
    return raw
        .replaceAll('-', ' ')
        .replaceAll('_', ' ')
        .split(' ')
        .map((w) => w.isEmpty ? '' : '${w[0].toUpperCase()}${w.substring(1)}')
        .join(' ');
  }

  double _minPriceUsd(DigitalProductItem item) {
    final prices = item.packages
        .map((pkg) => pkg.priceUsd)
        .whereType<double>()
        .where((v) => v > 0)
        .toList();
    if (prices.isEmpty) return item.priceUsd;
    prices.sort();
    return prices.first;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.safiColors;
    final isDark = c.isDark;
    final accent = c.primary;

    final catCounts = <String, int>{};
    for (final item in _items) {
      final k = item.category.trim().toLowerCase();
      if (k.isNotEmpty) catCounts[k] = (catCounts[k] ?? 0) + 1;
    }
    final sortedCats = catCounts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final cats = <String>['ALL', ...sortedCats.take(18).map((e) => e.key)];

    final q = _searchCtrl.text.trim().toLowerCase();
    final filtered = _items.where((p) {
      if (_selectedCat != 'ALL' &&
          p.category.trim().toLowerCase() != _selectedCat) {
        return false;
      }
      if (_selectedCountryIso != null &&
          p.region.toUpperCase() != _selectedCountryIso) {
        return false;
      }
      if (q.isNotEmpty &&
          !p.cleanTitle.toLowerCase().contains(q) &&
          !p.countryName.toLowerCase().contains(q) &&
          !p.region.toLowerCase().contains(q) &&
          !p.category.toLowerCase().contains(q)) {
        return false;
      }
      return true;
    }).toList();

    final visible = filtered.take(_visibleCount).toList();
    final countryInfo = _selectedCountryIso != null
        ? WorldCountries.byIso2(_selectedCountryIso!)
        : null;

    return Scaffold(
      backgroundColor: c.background,
      appBar: AppBar(leading: const SafiBackButton(), 
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text(context.tr('Gift Cards & Gaming')),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: TextButton.icon(
              onPressed: () => context.push('/digital-orders'),
              icon: Icon(Icons.receipt_long_rounded, size: 18, color: accent),
              label: Text(
                context.tr('My Codes'),
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: accent,
                ),
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _load,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
            children: [
              // 1. Clean 3:1 Gift Cards Banner
              Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(22),
                  boxShadow: [
                    BoxShadow(
                      color: accent.withValues(alpha: 0.16),
                      blurRadius: 18,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(22),
                  child: AspectRatio(
                    aspectRatio: 3 / 1,
                    child: Image.asset(
                      'assets/images/4.webp',
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Container(
                        color: c.secondarySurface,
                        alignment: Alignment.center,
                        child: Icon(Icons.card_giftcard_rounded,
                            size: 36, color: accent),
                      ),
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 14),

              // 2. Search Bar + Country Filter Pill
              Row(
                children: [
                  Expanded(
                    child: SafiClayContainer(
                      radius: 20,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 4),
                      child: TextField(
                        controller: _searchCtrl,
                        onChanged: (_) => setState(() => _visibleCount = 40),
                        decoration: InputDecoration(
                          filled: false,
                          fillColor: Colors.transparent,
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          icon: Icon(Icons.search_rounded, color: accent),
                          hintText: context.tr('Search brands & games...'),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  SafiClayContainer(
                    radius: 18,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 11),
                    onTap: _pickCountry,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (countryInfo != null) ...[
                          CircularCountryFlag(
                            isoCode: countryInfo.iso2,
                            size: 22,
                            showBorder: false,
                          ),
                          const SizedBox(width: 6),
                          GestureDetector(
                            onTap: () => setState(() {
                              _selectedCountryIso = null;
                              _visibleCount = 40;
                            }),
                            child: Icon(Icons.close_rounded,
                                size: 16, color: c.textMuted),
                          ),
                        ] else
                          Icon(Icons.public_rounded, color: accent, size: 22),
                      ],
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 12),

              // 3. Scrollable Claymorphic Category Chips
              if (cats.length > 1) ...[
                SizedBox(
                  height: 38,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: cats.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 8),
                    itemBuilder: (_, i) {
                      final cat = cats[i];
                      final selected = cat == _selectedCat;
                      return GestureDetector(
                        onTap: () => setState(() {
                          _selectedCat = cat;
                          _visibleCount = 40;
                        }),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 8),
                          decoration: BoxDecoration(
                            color: selected ? accent : c.surface,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: selected
                                  ? accent
                                  : c.border.withValues(alpha: 0.7),
                            ),
                          ),
                          child: Text(
                            context.tr(_formatCategory(cat)),
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: selected
                                  ? (isDark ? Colors.black : Colors.white)
                                  : c.textPrimary,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 14),
              ],

              // Quick Count Header
              if (!_loading && _error == null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '${filtered.length} ${context.tr('gift cards')}',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: c.textSecondary,
                        ),
                      ),
                      if (_selectedCountryIso != null)
                        Text(
                          countryInfo?.name ?? _selectedCountryIso!,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: accent,
                          ),
                        ),
                    ],
                  ),
                ),

              if (_loading)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.all(42),
                    child: CircularProgressIndicator(),
                  ),
                )
              else if (_error != null)
                SafiClayContainer(
                  radius: 20,
                  padding: const EdgeInsets.all(18),
                  child: Text(_error!, style: TextStyle(color: c.error)),
                )
              else if (visible.isEmpty)
                SafiClayContainer(
                  radius: 24,
                  padding: const EdgeInsets.all(26),
                  child: Column(
                    children: [
                      Icon(Icons.card_giftcard_rounded,
                          size: 44, color: accent),
                      const SizedBox(height: 10),
                      Text(
                        context.tr('No gift cards matched your filter'),
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: c.textPrimary,
                        ),
                      ),
                    ],
                  ),
                )
              else ...[
                // 4. Flagship 2-Column Claymorphic Gift Card Grid
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: visible.length,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    childAspectRatio: 0.86,
                  ),
                  itemBuilder: (_, idx) {
                    final p = visible[idx];
                    final fromUsd = _minPriceUsd(p);
                    return SafiClayContainer(
                      radius: 22,
                      padding: const EdgeInsets.all(12),
                      onTap: () => context.push('/digital-product', extra: {
                        'product': p,
                        'salesEnabled': _salesEnabled,
                      }),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: p.imageRef != null &&
                                      p.imageRef!.isNotEmpty
                                  ? Image.network(
                                      p.imageRef!,
                                      fit: BoxFit.contain,
                                      errorBuilder: (_, __, ___) => Icon(
                                        Icons.card_giftcard_rounded,
                                        color: accent,
                                        size: 32,
                                      ),
                                    )
                                  : Icon(
                                      Icons.card_giftcard_rounded,
                                      color: accent,
                                      size: 32,
                                    ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            p.cleanTitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w900,
                              color: c.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  _formatCategory(p.category),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: c.textSecondary,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              Text(
                                '\$${fromUsd.toStringAsFixed(2)}',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w900,
                                  color: accent,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  },
                ),
                if (visible.length < filtered.length) ...[
                  const SizedBox(height: 16),
                  SafiClayButton(
                    label:
                        '${context.tr('Load More')} (${filtered.length - visible.length})',
                    icon: Icons.expand_more_rounded,
                    onPressed: () => setState(() => _visibleCount += 40),
                  ),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }
}
