// ==============================================================================
// SAFIPAY CIRCULAR SVG FLAG & SEARCHABLE COUNTRY PICKER
// File: lib/shared/widgets/country_picker.dart
// Uses bundled authentic SVG flags (assets/flags/<iso2>.svg) rendered in circles.
// ==============================================================================

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../../app/localization/app_localizations.dart';
import '../../app/theme/app_theme.dart';
import '../models/country_data.dart';

class CircularCountryFlag extends StatelessWidget {
  final String isoCode;
  final double size;
  final bool showBorder;

  const CircularCountryFlag({
    super.key,
    required this.isoCode,
    this.size = 28,
    this.showBorder = true,
  });

  @override
  Widget build(BuildContext context) {
    final country = WorldCountries.byIso2(isoCode);

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: AppColors.secondarySurface,
        border:
            showBorder ? Border.all(color: AppColors.border, width: 1) : null,
      ),
      child: ClipOval(
        child: SvgPicture.asset(
          country.flagAsset,
          width: size,
          height: size,
          fit: BoxFit.cover,
        ),
      ),
    );
  }
}

Future<CountryInfo?> showCountryPickerSheet({
  required BuildContext context,
  String title = 'Select Country',
  String? selectedIso2,
  bool showDialCode = false,
  Set<String> excludedIso2 = const {},
  Set<String>? allowedIso2Codes,
}) {
  return showModalBottomSheet<CountryInfo>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.surface,
    builder: (ctx) => _CountryPickerSheet(
      title: title,
      selectedIso2: selectedIso2,
      showDialCode: showDialCode,
      excludedIso2: excludedIso2,
      allowedIso2Codes: allowedIso2Codes,
    ),
  );
}

class _CountryPickerSheet extends StatefulWidget {
  final String title;
  final String? selectedIso2;
  final bool showDialCode;
  final Set<String> excludedIso2;
  final Set<String>? allowedIso2Codes;

  const _CountryPickerSheet({
    required this.title,
    this.selectedIso2,
    required this.showDialCode,
    required this.excludedIso2,
    this.allowedIso2Codes,
  });

  @override
  State<_CountryPickerSheet> createState() => _CountryPickerSheetState();
}

class _CountryPickerSheetState extends State<_CountryPickerSheet> {
  final _searchCtrl = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final q = _query.trim().toLowerCase();
    final available = WorldCountries.all.where((c) {
      if (widget.excludedIso2.contains(c.iso2)) return false;
      if (widget.allowedIso2Codes != null &&
          !widget.allowedIso2Codes!.contains(c.iso2.toUpperCase())) {
        return false;
      }
      return true;
    }).toList();
    final filtered = q.isEmpty
        ? available
        : available.where((c) {
            return c.name.toLowerCase().contains(q) ||
                c.iso2.toLowerCase().contains(q) ||
                c.dialCode.contains(q);
          }).toList();

    return DraggableScrollableSheet(
      initialChildSize: 0.82,
      minChildSize: 0.50,
      maxChildSize: 0.94,
      expand: false,
      builder: (context, scrollController) {
        return Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 42,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.border,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        context.tr(widget.title),
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      IconButton(
                        icon: Icon(Icons.close_rounded,
                            color: AppColors.textSecondary),
                        onPressed: () => Navigator.pop(context),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _searchCtrl,
                    onChanged: (v) => setState(() => _query = v),
                    decoration: InputDecoration(
                      hintText: context.tr('Search country, code, or dial code...'),
                      prefixIcon: const Icon(Icons.search_rounded, size: 20),
                      suffixIcon: _query.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear_rounded, size: 18),
                              onPressed: () {
                                _searchCtrl.clear();
                                setState(() => _query = '');
                              },
                            )
                          : null,
                    ),
                  ),
                ],
              ),
            ),
            const Divider(),
            Expanded(
              child: ListView.separated(
                controller: scrollController,
                itemCount: filtered.length,
                separatorBuilder: (_, __) => const Divider(),
                itemBuilder: (_, i) {
                  final country = filtered[i];
                  final isSelected =
                      widget.selectedIso2?.toUpperCase() == country.iso2;

                  return ListTile(
                    onTap: () => Navigator.pop(context, country),
                    leading:
                        CircularCountryFlag(isoCode: country.iso2, size: 32),
                    title: Text(
                      country.name,
                      style: TextStyle(
                        fontWeight:
                            isSelected ? FontWeight.w800 : FontWeight.w600,
                        fontSize: 14,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    subtitle: Text(
                      country.iso2,
                      style: TextStyle(
                          fontSize: 11, color: AppColors.textMuted),
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (widget.showDialCode)
                          Text(
                            country.dialCode,
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                              color: AppColors.primaryDark,
                            ),
                          ),
                        if (isSelected) ...[
                          const SizedBox(width: 8),
                          Icon(Icons.check_circle_rounded,
                              color: AppColors.primary, size: 20),
                        ],
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }
}

class CountrySelectorField extends StatelessWidget {
  final String label;
  final String selectedIso2;
  final ValueChanged<CountryInfo> onSelected;

  const CountrySelectorField({
    super.key,
    required this.label,
    required this.selectedIso2,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final country = WorldCountries.byIso2(selectedIso2);

    return InkWell(
      onTap: () async {
        final picked = await showCountryPickerSheet(
          context: context,
          title: label,
          selectedIso2: selectedIso2,
        );
        if (picked != null) onSelected(picked);
      },
      borderRadius: BorderRadius.circular(AppSpacing.radiusInput),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          suffixIcon: Icon(Icons.keyboard_arrow_down_rounded,
              color: AppColors.textSecondary),
        ),
        child: Row(
          children: [
            CircularCountryFlag(isoCode: country.iso2, size: 24),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                '${country.name} (${country.iso2})',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
