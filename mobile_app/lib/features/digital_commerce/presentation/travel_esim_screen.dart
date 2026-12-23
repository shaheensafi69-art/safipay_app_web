import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../../app/localization/app_localizations.dart';
import '../../../app/theme/app_theme.dart';
import '../../../shared/models/country_data.dart';
import '../../../shared/widgets/country_picker.dart';
import '../../../shared/widgets/safipay_components.dart';
import '../data/digital_catalog_service.dart';

class TravelEsimScreen extends StatefulWidget {
  const TravelEsimScreen({super.key});

  @override
  State<TravelEsimScreen> createState() => _TravelEsimScreenState();
}

class _TravelEsimScreenState extends State<TravelEsimScreen> {
  CountryInfo _selectedCountry = WorldCountries.byIso2('AE');
  bool _loading = true;
  bool _salesEnabled = false;
  String? _error;
  List<DigitalProductItem> _esims = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await DigitalCatalogService.fetchCatalog(productType: 'esim');
      if (!mounted) return;
      setState(() {
        _salesEnabled = res.salesEnabled;
        _esims = res.products
            .where((p) =>
                p.isEsim && !p.title.toLowerCase().contains('test product'))
            .toList();
        final allowed = _allowedCountryCodes;
        if (allowed.isNotEmpty &&
            !allowed.contains(_selectedCountry.iso2.toUpperCase())) {
          final firstIso = allowed.first;
          _selectedCountry = WorldCountries.byIso2(firstIso);
        }
      });
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Set<String> get _allowedCountryCodes => _esims
      .map((e) => e.region.toUpperCase())
      .where((r) => r.length == 2 && r != 'XI' && r != 'XX')
      .toSet();

  Future<void> _pickCountry() async {
    final allowed = _allowedCountryCodes;
    final picked = await showCountryPickerSheet(
      context: context,
      title: context.tr('Select Destination Country'),
      selectedIso2: _selectedCountry.iso2,
      showDialCode: false,
      allowedIso2Codes: allowed.isEmpty ? null : allowed,
    );
    if (picked != null && mounted) {
      setState(() {
        _selectedCountry = picked;
        _error = null;
      });
    }
  }

  void _continueToPlans() {
    if (_loading) return;
    final iso = _selectedCountry.iso2.toUpperCase();
    final countryMatches = _esims
        .where((p) => p.region.toUpperCase() == iso)
        .toList()
      ..sort((a, b) => b.packages.length.compareTo(a.packages.length));

    if (countryMatches.isNotEmpty) {
      context.push('/esim-plans', extra: {
        'product': countryMatches.first,
        'salesEnabled': _salesEnabled,
      });
      return;
    }

    // Fallback to Global / Regional eSIM if country-specific plan isn't in catalog
    final globalMatches = _esims
        .where((p) =>
            p.region.toUpperCase() == 'XI' ||
            p.region.toUpperCase() == 'GLOBAL' ||
            p.title.toLowerCase().contains('global'))
        .toList()
      ..sort((a, b) => b.packages.length.compareTo(a.packages.length));

    if (globalMatches.isNotEmpty) {
      context.push('/esim-plans', extra: {
        'product': globalMatches.first,
        'salesEnabled': _salesEnabled,
      });
      return;
    }

    setState(() {
      _error = context.tr(
          'No eSIM plans found for this destination. Try another country.');
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.safiColors;
    final isDark = c.isDark;
    final accent = isDark ? c.primary : const Color(0xFF0E7A60);
    final claySurface =
        isDark ? const Color(0xFF171C26) : const Color(0xFFFDFEFE);

    final iso = _selectedCountry.iso2.toUpperCase();
    final hasCountryMatch =
        _esims.any((p) => p.region.toUpperCase() == iso);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: c.background,
        body: Stack(
          children: [
            // 1. Full-screen edge-to-edge eSIM Poster (zero margins/borders)
            Positioned.fill(
              child: Image.asset(
                'assets/images/Safi Pay eSIM Global Connectivity.webp',
                fit: BoxFit.cover,
                alignment: Alignment.topCenter,
                errorBuilder: (_, __, ___) => Container(color: c.background),
              ),
            ),

            // 2. Smooth bottom mist
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: MediaQuery.sizeOf(context).height * 0.30,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      stops: const [0.0, 0.35, 0.78, 1.0],
                      colors: [
                        Colors.transparent,
                        (isDark ? const Color(0xFF0B0E14) : Colors.white)
                            .withValues(alpha: 0.74),
                        (isDark ? const Color(0xFF0B0E14) : Colors.white)
                            .withValues(alpha: 0.94),
                        (isDark ? const Color(0xFF0B0E14) : Colors.white),
                      ],
                    ),
                  ),
                ),
              ),
            ),

            // 3. Foreground UI
            SafeArea(
              child: Column(
                children: [
                  // Minimal glass back button + My eSIMs QR Vault button over top of poster
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        ClipOval(
                          child: BackdropFilter(
                            filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                            child: Material(
                              color: Colors.black.withValues(alpha: 0.28),
                              shape: CircleBorder(
                                side: BorderSide(
                                  color: Colors.white.withValues(alpha: 0.28),
                                ),
                              ),
                              child: InkWell(
                                customBorder: const CircleBorder(),
                                onTap: () => context.pop(),
                                child: const Padding(
                                  padding: EdgeInsets.all(10),
                                  child: Icon(
                                    Icons.arrow_back_ios_new_rounded,
                                    color: Colors.white,
                                    size: 18,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(999),
                          child: BackdropFilter(
                            filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                            child: Material(
                              color: Colors.black.withValues(alpha: 0.30),
                              shape: StadiumBorder(
                                side: BorderSide(
                                  color: Colors.white.withValues(alpha: 0.28),
                                ),
                              ),
                              child: InkWell(
                                onTap: () => context.push('/my-esims'),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 13, vertical: 8),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(
                                        Icons.qr_code_2_rounded,
                                        color: Colors.white,
                                        size: 17,
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        context.tr('My eSIMs'),
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const Spacer(),

                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(18, 0, 18, 10),
                      child: SafiClayContainer(
                        radius: 18,
                        padding: const EdgeInsets.all(12),
                        child: Row(
                          children: [
                            Icon(Icons.info_outline_rounded,
                                color: c.warning, size: 18),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _error!,
                                style:
                                    TextStyle(fontSize: 12, color: c.warning),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                  // 4. Bottom Claymorphic Controls: [ Circle Flag ] [ Country Pill + Circular Continue Button ]
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 6, 18, 18),
                    child: Row(
                      children: [
                        // Left: Claymorphic Country Flag Circle
                        GestureDetector(
                          onTap: _pickCountry,
                          child: Container(
                            width: 56,
                            height: 56,
                            decoration: BoxDecoration(
                              color: claySurface,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: accent.withValues(alpha: 0.45),
                                width: 1.6,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: accent.withValues(alpha: 0.22),
                                  blurRadius: 18,
                                  offset: const Offset(0, 8),
                                ),
                                BoxShadow(
                                  color: Colors.white.withValues(
                                      alpha: isDark ? 0.06 : 0.90),
                                  blurRadius: 6,
                                  offset: const Offset(0, -2),
                                ),
                              ],
                            ),
                            child: Center(
                              child: CircularCountryFlag(
                                isoCode: _selectedCountry.iso2,
                                size: 40,
                                showBorder: false,
                              ),
                            ),
                          ),
                        ),

                        const SizedBox(width: 12),

                        // Right: Claymorphic Destination Pill + Continue Arrow
                        Expanded(
                          child: GestureDetector(
                            onTap: _pickCountry,
                            child: Container(
                              height: 56,
                              padding: const EdgeInsets.fromLTRB(16, 0, 7, 0),
                              decoration: BoxDecoration(
                                color: claySurface,
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: accent.withValues(alpha: 0.45),
                                  width: 1.6,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: accent.withValues(alpha: 0.22),
                                    blurRadius: 18,
                                    offset: const Offset(0, 8),
                                  ),
                                  BoxShadow(
                                    color: Colors.white.withValues(
                                        alpha: isDark ? 0.06 : 0.90),
                                    blurRadius: 6,
                                    offset: const Offset(0, -2),
                                  ),
                                ],
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          _selectedCountry.name,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 14.5,
                                            fontWeight: FontWeight.w900,
                                            color: c.textPrimary,
                                          ),
                                        ),
                                        Text(
                                          _loading
                                              ? context.tr('Loading eSIMs...')
                                              : (hasCountryMatch
                                                  ? context.tr(
                                                      'Local eSIM available')
                                                  : context.tr(
                                                      'Global eSIM available')),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                            color: accent,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Icon(
                                    Icons.keyboard_arrow_down_rounded,
                                    color: c.textMuted,
                                    size: 20,
                                  ),
                                  const SizedBox(width: 6),
                                  GestureDetector(
                                    onTap: _loading ? null : _continueToPlans,
                                    child: Container(
                                      width: 42,
                                      height: 42,
                                      decoration: BoxDecoration(
                                        color: _loading
                                            ? accent.withValues(alpha: 0.25)
                                            : accent,
                                        shape: BoxShape.circle,
                                      ),
                                      child: Center(
                                        child: _loading
                                            ? SizedBox(
                                                width: 18,
                                                height: 18,
                                                child:
                                                    CircularProgressIndicator(
                                                  strokeWidth: 2.2,
                                                  color: isDark
                                                      ? Colors.black
                                                      : Colors.white,
                                                ),
                                              )
                                            : Icon(
                                                Icons.arrow_forward_rounded,
                                                size: 20,
                                                color: isDark
                                                    ? Colors.black
                                                    : Colors.white,
                                              ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
