import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/localization/app_localizations.dart';
import '../../../app/theme/app_theme.dart';
import '../../../shared/widgets/safipay_components.dart';
import '../data/digital_catalog_service.dart';
import 'widgets/digital_product_clay_card.dart';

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

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await DigitalCatalogService.fetchCatalog();
      if (!mounted) return;
      setState(() {
        _salesEnabled = res.salesEnabled;
        _items = res.products.where((p) => p.isGiftCard).toList();
      });
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.safiColors;
    final cats = <String>{'ALL', ..._items.map((e) => e.category)}.toList();
    final q = _searchCtrl.text.trim().toLowerCase();
    final filtered = _items.where((p) {
      if (_selectedCat != 'ALL' && p.category != _selectedCat) return false;
      if (q.isNotEmpty &&
          !p.title.toLowerCase().contains(q) &&
          !p.countryName.toLowerCase().contains(q) &&
          !p.region.toLowerCase().contains(q)) {
        return false;
      }
      return true;
    }).toList();

    return Scaffold(
      backgroundColor: c.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text(context.tr('Gift Cards & Gaming')),
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _load,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: [
              SafiClayContainer(
                radius: 20,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                child: TextField(
                  controller: _searchCtrl,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    border: InputBorder.none,
                    icon: Icon(Icons.search_rounded, color: c.primary),
                    hintText: context.tr('Search gift cards & gaming brands...'),
                  ),
                ),
              ),
              const SizedBox(height: 12),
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
                      return ChoiceChip(
                        label: Text(
                          cat == 'ALL' ? context.tr('All') : cat,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: selected ? c.onPrimary : c.textPrimary,
                          ),
                        ),
                        selected: selected,
                        selectedColor: c.primary,
                        backgroundColor: c.surface,
                        onSelected: (_) => setState(() => _selectedCat = cat),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 14),
              ],
              if (_loading)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.all(36),
                    child: CircularProgressIndicator(),
                  ),
                )
              else if (_error != null)
                SafiClayContainer(
                  padding: const EdgeInsets.all(18),
                  child: Text(_error!, style: TextStyle(color: c.error)),
                )
              else if (filtered.isEmpty)
                SafiClayContainer(
                  padding: const EdgeInsets.all(22),
                  child: Column(
                    children: [
                      Icon(Icons.card_giftcard_rounded, size: 42, color: c.primary),
                      const SizedBox(height: 8),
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
              else
                ...filtered.map(
                  (p) => DigitalProductClayCard(
                    product: p,
                    onTap: () => context.push('/digital-product', extra: {
                      'product': p,
                      'salesEnabled': _salesEnabled,
                    }),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
