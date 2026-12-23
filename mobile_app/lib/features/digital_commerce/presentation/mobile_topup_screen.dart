import 'dart:async';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:phone_numbers_parser/phone_numbers_parser.dart';

import '../../../app/localization/app_localizations.dart';
import '../../../app/theme/app_theme.dart';
import '../../../shared/models/country_data.dart';
import '../../../shared/widgets/country_picker.dart';
import '../../../shared/widgets/safipay_components.dart';
import '../data/digital_catalog_service.dart';

class MobileTopUpScreen extends StatefulWidget {
  const MobileTopUpScreen({super.key});

  @override
  State<MobileTopUpScreen> createState() => _MobileTopUpScreenState();
}

class _MobileTopUpScreenState extends State<MobileTopUpScreen> {
  final _phoneCtrl = TextEditingController();
  CountryInfo _selectedCountry = WorldCountries.byIso2('AF');
  Timer? _debounce;
  int _lookupSeq = 0;

  bool _detecting = false;
  bool _salesEnabled = false;
  String? _lookupError;

  DigitalProductItem? _detectedOperator;
  List<DigitalPackageOption> _detectedPackages = const [];
  List<DigitalProductItem> _altOperators = const [];

  @override
  void dispose() {
    _debounce?.cancel();
    _phoneCtrl.dispose();
    super.dispose();
  }

  IsoCode _toIsoCode(String iso2) {
    final upper = iso2.toUpperCase();
    for (final code in IsoCode.values) {
      if (code.name == upper) return code;
    }
    return IsoCode.AF;
  }

  PhoneNumber? _parsePhone(String rawInput) {
    final trimmed = rawInput.trim();
    if (trimmed.isEmpty) return null;
    try {
      final normalized =
          trimmed.startsWith('00') ? '+${trimmed.substring(2)}' : trimmed;
      if (normalized.startsWith('+')) {
        return PhoneNumber.parse(normalized);
      }
      return PhoneNumber.parse(
        normalized,
        callerCountry: _toIsoCode(_selectedCountry.iso2),
      );
    } catch (_) {
      return null;
    }
  }

  String get _fullE164 {
    final parsed = _parsePhone(_phoneCtrl.text);
    if (parsed != null) return parsed.international;
    final raw = _phoneCtrl.text.replaceAll(RegExp(r'[\s\-()]'), '').trim();
    if (raw.startsWith('+')) return raw;
    if (raw.startsWith('00')) return '+${raw.substring(2)}';
    final stripped = raw.startsWith('0') ? raw.substring(1) : raw;
    return '${_selectedCountry.dialCode}$stripped';
  }

  bool get _isPhoneReady {
    final parsed = _parsePhone(_phoneCtrl.text);
    if (parsed != null && parsed.isValid()) return true;
    final digits = _phoneCtrl.text.replaceAll(RegExp(r'\D'), '');
    return digits.length >= 9;
  }

  void _onPhoneChanged(String value) {
    _debounce?.cancel();
    _lookupSeq++;

    final parsed = _parsePhone(value);
    // If user typed or pasted an international number (+44..., 00971...), sync country flag
    if (parsed != null &&
        value.trim().startsWith(RegExp(r'(\+|00)')) &&
        parsed.isoCode.name != _selectedCountry.iso2.toUpperCase()) {
      final matchedCountry = WorldCountries.byIso2(parsed.isoCode.name);
      if (matchedCountry.iso2.toUpperCase() == parsed.isoCode.name) {
        _selectedCountry = matchedCountry;
      }
    }

    if (!_isPhoneReady) {
      setState(() {
        _detecting = false;
        _detectedOperator = null;
        _detectedPackages = const [];
        _altOperators = const [];
        _lookupError = null;
      });
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 380), _detectOperator);
  }

  Future<void> _detectOperator() async {
    final parsed = _parsePhone(_phoneCtrl.text);
    final e164 = parsed?.international ?? _fullE164;
    if (!RegExp(r'^\+[1-9]\d{6,14}$').hasMatch(e164)) {
      setState(() {
        _lookupError = context.tr(
            'Enter a valid mobile number for the selected country.');
      });
      return;
    }

    final seq = ++_lookupSeq;
    setState(() {
      _detecting = true;
      _lookupError = null;
      _altOperators = const [];
    });

    try {
      final res = await DigitalCatalogService.lookupPhone(
        e164,
        fallbackCountryIso2:
            parsed?.isoCode.name ?? _selectedCountry.iso2,
      );
      if (!mounted || seq != _lookupSeq) return;

      setState(() {
        _salesEnabled = res.salesEnabled || _salesEnabled;
        if (res.operatorFound && res.operatorProduct != null) {
          _detectedOperator = res.operatorProduct;
          _detectedPackages = res.packages;
          _altOperators = const [];
          _lookupError = null;
        } else {
          _detectedOperator = null;
          _detectedPackages = const [];
          _altOperators = res.altOperators;
          _lookupError = res.message ??
              context.tr(
                  'Could not auto-detect operator for this number. Choose an available operator below.');
        }
      });
    } catch (e) {
      if (!mounted || seq != _lookupSeq) return;
      setState(() => _lookupError = e.toString());
    } finally {
      if (mounted && seq == _lookupSeq) {
        setState(() => _detecting = false);
      }
    }
  }

  Future<void> _pickCountry() async {
    final picked = await showCountryPickerSheet(
      context: context,
      title: context.tr('Select Country'),
      selectedIso2: _selectedCountry.iso2,
      showDialCode: true,
    );
    if (picked != null && mounted) {
      _lookupSeq++;
      setState(() {
        _selectedCountry = picked;
        _detectedOperator = null;
        _detectedPackages = const [];
        _altOperators = const [];
        _lookupError = null;
      });
      if (_isPhoneReady) {
        await _detectOperator();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.safiColors;
    final isDark = c.isDark;
    final accent = isDark ? const Color(0xFFE8C168) : const Color(0xFF0E7A60);
    final claySurface =
        isDark ? const Color(0xFF171C26) : const Color(0xFFFDFEFE);
    final hasResults = _detectedOperator != null ||
        _altOperators.isNotEmpty ||
        _lookupError != null ||
        _detecting;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: c.background,
        body: Stack(
          children: [
            // 1. Full-screen edge-to-edge Top-Up Poster (no borders or margins)
            Positioned.fill(
              child: Image.asset(
                'assets/images/Top-Up Poster.webp',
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
              height: hasResults
                  ? MediaQuery.sizeOf(context).height * 0.80
                  : MediaQuery.sizeOf(context).height * 0.28,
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
                  // Minimal glass back button over top-left of poster
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
                    child: Row(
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
                      ],
                    ),
                  ),

                  // Expandable Result Area
                  if (hasResults)
                    Expanded(
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                        children: [
                          if (_detecting)
                            SafiClayContainer(
                              radius: 20,
                              padding: const EdgeInsets.all(16),
                              child: Row(
                                children: [
                                  SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.2,
                                      color: accent,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Text(
                                    context.tr('Detecting mobile operator...'),
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w800,
                                      color: c.textPrimary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          if (_lookupError != null && !_detecting)
                            SafiClayContainer(
                              radius: 18,
                              padding: const EdgeInsets.all(14),
                              child: Row(
                                children: [
                                  Icon(Icons.info_outline_rounded,
                                      color: c.warning),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      _lookupError!,
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        color: c.warning,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          // Fallback operator selector ONLY when carrier couldn't be auto-identified
                          if (_altOperators.isNotEmpty &&
                              _detectedOperator == null &&
                              !_detecting) ...[
                            const SizedBox(height: 12),
                            Text(
                              '${context.tr('Available operators in')} ${_selectedCountry.name}',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w800,
                                color: c.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: _altOperators.map((op) {
                                return SafiClayContainer(
                                  radius: 16,
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 12, vertical: 10),
                                  onTap: () {
                                    setState(() {
                                      _detectedOperator = op;
                                      _detectedPackages = op.packages;
                                      _lookupError = null;
                                    });
                                  },
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      if (op.imageRef != null) ...[
                                        Image.network(
                                          op.imageRef!,
                                          width: 24,
                                          height: 18,
                                          fit: BoxFit.contain,
                                          errorBuilder: (_, __, ___) => Icon(
                                              Icons.cell_tower_rounded,
                                              size: 16,
                                              color: accent),
                                        ),
                                        const SizedBox(width: 8),
                                      ],
                                      Text(
                                        op.title,
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w800,
                                          color: c.textPrimary,
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              }).toList(),
                            ),
                          ],
                          if (_detectedOperator != null && !_detecting) ...[
                            SafiClayContainer(
                              radius: 22,
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Container(
                                        width: 54,
                                        height: 40,
                                        padding: const EdgeInsets.all(4),
                                        decoration: BoxDecoration(
                                          color: Colors.white,
                                          borderRadius:
                                              BorderRadius.circular(12),
                                          boxShadow: [
                                            BoxShadow(
                                              color: Colors.black
                                                  .withValues(alpha: 0.06),
                                              blurRadius: 8,
                                            ),
                                          ],
                                        ),
                                        child: _detectedOperator!.imageRef !=
                                                null
                                            ? Image.network(
                                                _detectedOperator!.imageRef!,
                                                fit: BoxFit.contain,
                                                errorBuilder: (_, __, ___) =>
                                                    Icon(
                                                  Icons.cell_tower_rounded,
                                                  color: accent,
                                                ),
                                              )
                                            : Icon(
                                                Icons.cell_tower_rounded,
                                                color: accent,
                                              ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              context.tr('Detected Operator'),
                                              style: TextStyle(
                                                fontSize: 10.5,
                                                fontWeight: FontWeight.w800,
                                                color: accent,
                                              ),
                                            ),
                                            Text(
                                              _detectedOperator!.title,
                                              style: TextStyle(
                                                fontSize: 16,
                                                fontWeight: FontWeight.w900,
                                                color: c.textPrimary,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      Container(
                                        padding: const EdgeInsets.all(6),
                                        decoration: BoxDecoration(
                                          color: c.success
                                              .withValues(alpha: 0.14),
                                          shape: BoxShape.circle,
                                        ),
                                        child: Icon(Icons.check_rounded,
                                            color: c.success, size: 18),
                                      ),
                                    ],
                                  ),
                                  if (_detectedOperator!
                                      .description.isNotEmpty) ...[
                                    const SizedBox(height: 10),
                                    Text(
                                      _detectedOperator!.description,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: c.textSecondary,
                                        height: 1.35,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            const SizedBox(height: 14),
                            Text(
                              context.tr('Select Top-Up Package'),
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w900,
                                color: c.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 10),
                            ..._detectedPackages.map((pkg) {
                              final face = pkg.faceValue != null
                                  ? '${pkg.faceValue!.toStringAsFixed(pkg.faceValue! % 1 == 0 ? 0 : 2)} ${pkg.faceCurrency ?? ''}'
                                      .trim()
                                  : pkg.externalPackageId;
                              final usd =
                                  pkg.priceUsd ?? _detectedOperator!.priceUsd;
                              final origUsd = pkg.originalPriceUsd ??
                                  _detectedOperator!.originalPriceUsd;
                              final disc = pkg.discountPercent ??
                                  _detectedOperator!.discountPercent;

                              return Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: SafiClayContainer(
                                  radius: 20,
                                  padding: const EdgeInsets.all(14),
                                  onTap: () {
                                    context.push('/digital-checkout', extra: {
                                      'product': _detectedOperator!,
                                      'salesEnabled': _salesEnabled,
                                      'package': pkg,
                                      'quantity': 1,
                                      'phoneNumber': _fullE164,
                                    });
                                  },
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 44,
                                        height: 44,
                                        decoration: BoxDecoration(
                                          color: accent.withValues(alpha: 0.14),
                                          borderRadius:
                                              BorderRadius.circular(14),
                                        ),
                                        child: Icon(
                                          Icons.bolt_rounded,
                                          color: accent,
                                          size: 22,
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              face,
                                              style: TextStyle(
                                                fontSize: 15,
                                                fontWeight: FontWeight.w900,
                                                color: c.textPrimary,
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              '${_detectedOperator!.title} • ${context.tr('Instant top-up to')} $_fullE164',
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontSize: 11.5,
                                                color: c.textSecondary,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.end,
                                        children: [
                                          Text(
                                            '\$${usd.toStringAsFixed(2)}',
                                            style: TextStyle(
                                              fontSize: 15.5,
                                              fontWeight: FontWeight.w900,
                                              color: accent,
                                            ),
                                          ),
                                          if (disc > 0 && origUsd > usd)
                                            Text(
                                              '\$${origUsd.toStringAsFixed(2)}',
                                              style: TextStyle(
                                                fontSize: 11,
                                                color: c.textMuted,
                                                decoration:
                                                    TextDecoration.lineThrough,
                                              ),
                                            ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            }),
                          ],
                        ],
                      ),
                    )
                  else
                    const Spacer(),

                  // 4. Premium Claymorphic Bottom Controls: [ Circle Flag ] [ Seamless Pill Input ]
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

                        // Right: Seamless Claymorphic Phone Input Pill (NO inner white rectangle)
                        Expanded(
                          child: Container(
                            height: 56,
                            padding: const EdgeInsets.fromLTRB(14, 0, 7, 0),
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
                                InkWell(
                                  onTap: _pickCountry,
                                  borderRadius: BorderRadius.circular(999),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        _selectedCountry.dialCode,
                                        style: TextStyle(
                                          fontWeight: FontWeight.w900,
                                          fontSize: 14.5,
                                          color: accent,
                                        ),
                                      ),
                                      Icon(
                                        Icons.keyboard_arrow_down_rounded,
                                        size: 18,
                                        color: accent,
                                      ),
                                    ],
                                  ),
                                ),
                                Container(
                                  width: 1.2,
                                  height: 22,
                                  margin:
                                      const EdgeInsets.symmetric(horizontal: 8),
                                  color: c.border.withValues(alpha: 0.7),
                                ),
                                Expanded(
                                  child: TextField(
                                    controller: _phoneCtrl,
                                    keyboardType: TextInputType.phone,
                                    onChanged: _onPhoneChanged,
                                    onSubmitted: (_) => _detectOperator(),
                                    cursorColor: accent,
                                    style: TextStyle(
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.w800,
                                      color: c.textPrimary,
                                    ),
                                    decoration: InputDecoration(
                                      filled: false,
                                      fillColor: Colors.transparent,
                                      isDense: true,
                                      contentPadding: EdgeInsets.zero,
                                      border: InputBorder.none,
                                      enabledBorder: InputBorder.none,
                                      focusedBorder: InputBorder.none,
                                      hintText:
                                          context.tr('Enter mobile number'),
                                      hintStyle: TextStyle(
                                        color: c.textMuted,
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                GestureDetector(
                                  onTap: _detecting ? null : _detectOperator,
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 220),
                                    width: 42,
                                    height: 42,
                                    decoration: BoxDecoration(
                                      color: _isPhoneReady
                                          ? accent
                                          : accent.withValues(alpha: 0.14),
                                      shape: BoxShape.circle,
                                    ),
                                    child: Center(
                                      child: _detecting
                                          ? SizedBox(
                                              width: 18,
                                              height: 18,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2.2,
                                                color: _isPhoneReady
                                                    ? (isDark
                                                        ? Colors.black
                                                        : Colors.white)
                                                    : accent,
                                              ),
                                            )
                                          : Icon(
                                              Icons.arrow_forward_rounded,
                                              size: 20,
                                              color: _isPhoneReady
                                                  ? (isDark
                                                      ? Colors.black
                                                      : Colors.white)
                                                  : accent,
                                            ),
                                    ),
                                  ),
                                ),
                              ],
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
