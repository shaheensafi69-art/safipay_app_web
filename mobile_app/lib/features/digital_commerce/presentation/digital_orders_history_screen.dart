import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../app/localization/app_localizations.dart';
import '../../../app/theme/app_theme.dart';
import '../../../shared/widgets/safipay_components.dart';
import '../data/digital_catalog_service.dart';

import '../../../shared/widgets/app_back_navigation_scope.dart';

/// Dedicated Vault Screen for viewing purchased **Gift Card Redeem Codes**
/// or **eSIM QR Codes & Activation Details** (NOT general transaction history).
class DigitalOrdersHistoryScreen extends StatefulWidget {
  final bool isEsimVault;

  const DigitalOrdersHistoryScreen({
    super.key,
    this.isEsimVault = false,
  });

  @override
  State<DigitalOrdersHistoryScreen> createState() =>
      _DigitalOrdersHistoryScreenState();
}

class _DigitalOrdersHistoryScreenState
    extends State<DigitalOrdersHistoryScreen> {
  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _orders = const [];
  final Set<String> _revealing = {};
  final Map<String, List<Map<String, dynamic>>> _revealedPins = {};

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
      final list = await DigitalCatalogService.fetchMyOrders();
      if (!mounted) return;
      final filtered = list.where((order) {
        final state = (order['state'] ?? '').toString().toUpperCase();
        if (state != 'COMPLETED') return false;
        final prod = _extractProduct(order);
        final type = (prod['product_type'] ?? '').toString().toUpperCase();
        if (widget.isEsimVault) {
          return type == 'ESIM' ||
              (prod['title'] ?? '').toString().toLowerCase().contains('esim');
        }
        return type == 'GIFT_CARD' || (type != 'ESIM' && type != 'PHONE_REFILL');
      }).toList();
      setState(() => _orders = filtered);
    } catch (e) {
      if (mounted) {
        setState(() => _error = e.toString().replaceFirst('Bad state: ', ''));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _reveal(String orderId) async {
    setState(() => _revealing.add(orderId));
    try {
      final pins = await DigitalCatalogService.revealOrderCodes(orderId);
      if (!mounted) return;
      setState(() => _revealedPins[orderId] = pins);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceFirst('Bad state: ', '')),
        ),
      );
    } finally {
      if (mounted) setState(() => _revealing.remove(orderId));
    }
  }

  Map<String, dynamic> _extractProduct(Map<String, dynamic> order) {
    final q = order['digital_quotes'];
    if (q is Map) {
      final o = q['digital_provider_offers'];
      if (o is Map) {
        final p = o['digital_products'];
        if (p is Map) return Map<String, dynamic>.from(p);
      }
    }
    return const {};
  }

  String _cleanTitle(String raw) => raw
      .replaceAll(RegExp(r'\bbitrefill\b', caseSensitive: false), 'SafiPay')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  @override
  Widget build(BuildContext context) {
    final c = context.safiColors;
    final accent = c.primary;

    return Scaffold(
      backgroundColor: c.background,
      appBar: AppBar(leading: const SafiBackButton(), 
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text(
          widget.isEsimVault
              ? context.tr('My eSIM QR Codes')
              : context.tr('My Gift Card Codes'),
        ),
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _load,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
            children: [
              // Clean Vault Notice Banner
              SafiClayContainer(
                radius: 20,
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(9),
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        widget.isEsimVault
                            ? Icons.qr_code_2_rounded
                            : Icons.vpn_key_rounded,
                        color: accent,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        widget.isEsimVault
                            ? context.tr(
                                'Access your active eSIM QR codes and manual activation details anytime.')
                            : context.tr(
                                'Your purchased gift card redeem codes & PINs are securely stored here.'),
                        style: TextStyle(
                          fontSize: 12,
                          color: c.textSecondary,
                          fontWeight: FontWeight.w600,
                          height: 1.35,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              if (_loading)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.all(42),
                    child: CircularProgressIndicator(),
                  ),
                )
              else if (_error != null)
                SafiClayContainer(
                  radius: 22,
                  padding: const EdgeInsets.all(18),
                  child: Text(
                    _error!,
                    style: TextStyle(color: c.error, fontSize: 13),
                  ),
                )
              else if (_orders.isEmpty)
                SafiClayContainer(
                  radius: 26,
                  padding: const EdgeInsets.all(28),
                  child: Column(
                    children: [
                      Container(
                        width: 68,
                        height: 68,
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.12),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          widget.isEsimVault
                              ? Icons.sim_card_rounded
                              : Icons.card_giftcard_rounded,
                          size: 34,
                          color: accent,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        widget.isEsimVault
                            ? context.tr('No eSIM QR codes yet')
                            : context.tr('No gift card codes yet'),
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                          color: c.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        widget.isEsimVault
                            ? context.tr(
                                'After buying an eSIM, tap here anytime to scan its QR code or copy the manual activation code.')
                            : context.tr(
                                'After buying a gift card, tap here anytime to reveal and copy your redeem code or PIN.'),
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12.5,
                          color: c.textSecondary,
                          height: 1.45,
                        ),
                      ),
                    ],
                  ),
                )
              else
                ..._orders.map((order) {
                  final id = (order['id'] ?? '').toString();
                  final tracking = (order['tracking_number'] ?? id).toString();
                  final createdAt =
                      (order['created_at'] ?? '').toString().split('T').first;
                  final prod = _extractProduct(order);
                  final title = _cleanTitle(
                    (prod['title'] ??
                            (widget.isEsimVault ? 'Travel eSIM' : 'Gift Card'))
                        .toString(),
                  );
                  final imageRef = prod['image_ref']?.toString();
                  final pins = _revealedPins[id];
                  final isBusy = _revealing.contains(id);

                  return Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: SafiClayContainer(
                      radius: 26,
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 56,
                                height: 42,
                                padding: const EdgeInsets.all(5),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: imageRef != null && imageRef.isNotEmpty
                                    ? Image.network(
                                        imageRef,
                                        fit: BoxFit.contain,
                                        errorBuilder: (_, __, ___) => Icon(
                                          widget.isEsimVault
                                              ? Icons.sim_card_rounded
                                              : Icons.card_giftcard_rounded,
                                          color: accent,
                                        ),
                                      )
                                    : Icon(
                                        widget.isEsimVault
                                            ? Icons.sim_card_rounded
                                            : Icons.card_giftcard_rounded,
                                        color: accent,
                                      ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 15.5,
                                        fontWeight: FontWeight.w900,
                                        color: c.textPrimary,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '$createdAt • $tracking',
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        color: c.textSecondary,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 9, vertical: 4),
                                decoration: BoxDecoration(
                                  color: c.success.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  context.tr('Ready'),
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w900,
                                    color: c.success,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (pins == null) ...[
                            const SizedBox(height: 14),
                            SafiClayButton(
                              label: widget.isEsimVault
                                  ? context.tr('Show eSIM QR Code')
                                  : context.tr('Reveal Redeem Code'),
                              icon: widget.isEsimVault
                                  ? Icons.qr_code_2_rounded
                                  : Icons.vpn_key_rounded,
                              isLoading: isBusy,
                              onPressed: isBusy ? null : () => _reveal(id),
                            ),
                          ] else if (pins.isEmpty) ...[
                            const SizedBox(height: 12),
                            Text(
                              context.tr(
                                  'Code is being prepared. Please refresh in a moment.'),
                              style: TextStyle(
                                  fontSize: 12, color: c.textSecondary),
                            ),
                          ] else ...[
                            const SizedBox(height: 14),
                            for (final pin in pins)
                              widget.isEsimVault
                                  ? _EsimQrCard(pinData: pin, accent: accent)
                                  : _RedeemPinCard(
                                      pinData: pin, accent: accent),
                          ],
                        ],
                      ),
                    ),
                  );
                }),
            ],
          ),
        ),
      ),
    );
  }
}

class _EsimQrCard extends StatelessWidget {
  final Map<String, dynamic> pinData;
  final Color accent;

  const _EsimQrCard({required this.pinData, required this.accent});

  @override
  Widget build(BuildContext context) {
    final c = context.safiColors;
    final lpa = (pinData['lpa'] ??
            pinData['code'] ??
            pinData['pin'] ??
            pinData['qr_code'] ??
            pinData['activation_code'] ??
            '')
        .toString();
    final smdp = (pinData['smdp_address'] ?? pinData['smdp'] ?? '').toString();

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: c.secondarySurface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: accent.withValues(alpha: 0.3)),
      ),
      child: Column(
        children: [
          if (lpa.isNotEmpty)
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
              ),
              child: QrImageView(
                data: lpa,
                version: QrVersions.auto,
                size: 180,
                backgroundColor: Colors.white,
              ),
            ),
          const SizedBox(height: 12),
          if (lpa.isNotEmpty)
            Row(
              children: [
                Expanded(
                  child: SelectableText(
                    lpa,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: c.textPrimary,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: lpa));
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                          content: Text(context.tr('Activation code copied'))),
                    );
                  },
                  icon: Icon(Icons.copy_rounded, size: 18, color: accent),
                ),
              ],
            ),
          if (smdp.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              'SM-DP+: $smdp',
              style: TextStyle(fontSize: 11.5, color: c.textSecondary),
            ),
          ],
        ],
      ),
    );
  }
}

class _RedeemPinCard extends StatelessWidget {
  final Map<String, dynamic> pinData;
  final Color accent;

  const _RedeemPinCard({
    required this.pinData,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.safiColors;
    final code = (pinData['code'] ??
            pinData['pin'] ??
            pinData['number'] ??
            pinData['link'] ??
            pinData['redemption_url'] ??
            '')
        .toString();
    final serial = (pinData['serial'] ?? '').toString();

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: c.success.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: c.success.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.verified_rounded, size: 16, color: c.success),
              const SizedBox(width: 6),
              Text(
                context.tr('Redeem Code / PIN'),
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  color: c.success,
                ),
              ),
              const Spacer(),
              if (code.isNotEmpty)
                InkWell(
                  onTap: () {
                    Clipboard.setData(ClipboardData(text: code));
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(context.tr('Redeem code copied'))),
                    );
                  },
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.copy_rounded, size: 14, color: accent),
                      const SizedBox(width: 4),
                      Text(
                        context.tr('Copy'),
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          color: accent,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          SelectableText(
            code.isNotEmpty ? code : pinData.toString(),
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w900,
              color: c.textPrimary,
              letterSpacing: 0.5,
            ),
          ),
          if (serial.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              'Serial: $serial',
              style: TextStyle(fontSize: 11.5, color: c.textSecondary),
            ),
          ],
        ],
      ),
    );
  }
}
