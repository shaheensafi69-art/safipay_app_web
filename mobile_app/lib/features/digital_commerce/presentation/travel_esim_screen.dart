import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/localization/app_localizations.dart';
import '../../../app/theme/app_theme.dart';
import '../../../shared/widgets/safipay_components.dart';
import '../data/digital_catalog_service.dart';
import 'widgets/digital_product_clay_card.dart';

class TravelEsimScreen extends StatefulWidget {
  const TravelEsimScreen({super.key});

  @override
  State<TravelEsimScreen> createState() => _TravelEsimScreenState();
}

class _TravelEsimScreenState extends State<TravelEsimScreen> {
  final _searchCtrl = TextEditingController();
  bool _loading = true;
  bool _salesEnabled = false;
  String? _error;
  List<DigitalProductItem> _items = const [];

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
        _items = res.products.where((p) => p.isEsim).toList();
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
    final q = _searchCtrl.text.trim().toLowerCase();
    final filtered = _items.where((p) {
      if (q.isEmpty) return true;
      return p.title.toLowerCase().contains(q) ||
          p.countryName.toLowerCase().contains(q) ||
          p.region.toLowerCase().contains(q);
    }).toList();

    return Scaffold(
      backgroundColor: c.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text(context.tr('Travel eSIM')),
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _load,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: [
              SafiClayContainer(
                radius: 22,
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: c.secondarySurface,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(Icons.sim_card_rounded, color: c.primary),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        context.tr(
                            'Instant global data eSIMs. Compatible with unlocked eSIM-ready iPhone & Android devices.'),
                        style: TextStyle(
                          fontSize: 12,
                          color: c.textSecondary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              SafiClayContainer(
                radius: 20,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                child: TextField(
                  controller: _searchCtrl,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    border: InputBorder.none,
                    icon: Icon(Icons.search_rounded, color: c.primary),
                    hintText: context.tr('Search destination country or eSIM plan...'),
                  ),
                ),
              ),
              const SizedBox(height: 14),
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
                      Icon(Icons.sim_card_rounded, size: 42, color: c.primary),
                      const SizedBox(height: 8),
                      Text(
                        context.tr('No eSIM plans synced yet'),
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
