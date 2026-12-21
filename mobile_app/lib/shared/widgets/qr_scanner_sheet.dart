// ==============================================================================
// SAFIPAY CLAYMORPHIC QR CODE SCANNER SHEET & PAY/CRYPTO DECODER
// File: lib/shared/widgets/qr_scanner_sheet.dart
// Supports:
//   - https://safipay.net/pay?tag=...&amount=...&note=...
//   - safipay://pay?tag=...  &  https://safipay.net/p/<tag>  &  @safitag
//   - Crypto Wallet QRs (tron:T..., ethereum:0x..., bnb:0x..., raw TRC20/EVM)
// ==============================================================================

import 'package:flutter/material.dart';
import 'package:safipay_app/core/utils/payment_amount.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../app/localization/app_localizations.dart';
import '../../app/theme/app_theme.dart';
import '../../core/routing/deep_link_parser.dart';

enum ScannedQrKind { safipayPay, cryptoAddress, unknown }

class SafiScannedQrResult {
  final ScannedQrKind kind;
  final String rawValue;
  final String? tag;
  final String? amount;
  final String? note;
  final String? cryptoAddress;
  final String? cryptoNetwork; // TRC20, BEP20, ERC20
  final String? cryptoAsset; // USDT, USDC

  const SafiScannedQrResult({
    required this.kind,
    required this.rawValue,
    this.tag,
    this.amount,
    this.note,
    this.cryptoAddress,
    this.cryptoNetwork,
    this.cryptoAsset,
  });

  static final RegExp _trc20Regex = RegExp(r'^T[1-9A-HJ-NP-Za-km-z]{33}$');
  static final RegExp _evmRegex = RegExp(r'^0x[a-fA-F0-9]{40}$');

  /// Parses any QR code string or pasted link into a structured payment target.
  static String? _cryptoAmount(String? raw) {
    final amount = parsePaymentAmount(raw, decimals: 6);
    if (amount == null || amount > 1000000) return null;
    return amount.toStringAsFixed(6).replaceFirst(RegExp(r'\.?0+$'), '');
  }

  static SafiScannedQrResult parse(String raw) {
    final cleaned = raw.trim();
    if (cleaned.isEmpty) {
      return const SafiScannedQrResult(
        kind: ScannedQrKind.unknown,
        rawValue: '',
      );
    }

    // 1. SafiPay Deep Link / Universal Pay URL
    final uri = Uri.tryParse(cleaned);
    if (uri != null) {
      final resolved = SafiDeepLink.resolveDeepLinkLocation(uri);
      if (resolved != null) {
        final internal = Uri.parse(resolved);
        if (internal.path == '/pay' || internal.path == '/transfers') {
          return SafiScannedQrResult(
            kind: ScannedQrKind.safipayPay,
            rawValue: cleaned,
            tag: internal.queryParameters['tag'],
            amount: internal.queryParameters['amount'],
            note: internal.queryParameters['note'],
          );
        }
      }

      // 2. Standard Crypto EIP-681 / BIP-21 Payment URIs (tron:T..., ethereum:0x..., bnb:0x...)
      final sch = uri.scheme.toLowerCase();
      if (sch == 'tron' || sch == 'trx') {
        final addr = uri.path.trim();
        if (_trc20Regex.hasMatch(addr)) {
          return SafiScannedQrResult(
            kind: ScannedQrKind.cryptoAddress,
            rawValue: cleaned,
            cryptoAddress: addr,
            cryptoNetwork: 'TRON',
            cryptoAsset: 'USDT',
            amount: _cryptoAmount(
              uri.queryParameters['amount'] ?? uri.queryParameters['value'],
            ),
          );
        }
      }
      if (sch == 'ethereum' || sch == 'eth' || sch == 'polygon' || sch == 'matic') {
        // Handle ethereum:0x1234...@137?value=...
        final pathPart = uri.path.split('@').first.trim();
        final addr = pathPart.isNotEmpty ? pathPart : uri.host.trim();
        if (_evmRegex.hasMatch(addr)) {
          return SafiScannedQrResult(
            kind: ScannedQrKind.cryptoAddress,
            rawValue: cleaned,
            cryptoAddress: addr,
            cryptoNetwork: 'POLYGON',
            cryptoAsset: 'USDC',
            amount: _cryptoAmount(
              uri.queryParameters['amount'],
            ),
          );
        }
      }
    }

    // 3. Raw Blockchain Wallet Addresses
    if (_trc20Regex.hasMatch(cleaned)) {
      return SafiScannedQrResult(
        kind: ScannedQrKind.cryptoAddress,
        rawValue: cleaned,
        cryptoAddress: cleaned,
        cryptoNetwork: 'TRON',
        cryptoAsset: 'USDT',
      );
    }
    if (_evmRegex.hasMatch(cleaned)) {
      return SafiScannedQrResult(
        kind: ScannedQrKind.cryptoAddress,
        rawValue: cleaned,
        cryptoAddress: cleaned,
        cryptoNetwork: 'POLYGON',
        cryptoAsset: 'USDC',
      );
    }

    // 4. Plain @SafiTag or username
    final maybeTag = SafiDeepLink.sanitizeTag(cleaned);
    if (cleaned.startsWith('@') ||
        (maybeTag == cleaned && RegExp(r'^[A-Za-z0-9._-]{3,32}$').hasMatch(maybeTag))) {
      return SafiScannedQrResult(
        kind: ScannedQrKind.safipayPay,
        rawValue: cleaned,
        tag: maybeTag,
      );
    }

    return SafiScannedQrResult(
      kind: ScannedQrKind.unknown,
      rawValue: cleaned,
    );
  }
}

class SafiQrScannerSheet extends StatefulWidget {
  const SafiQrScannerSheet({super.key});

  static Future<SafiScannedQrResult?> show(BuildContext context) {
    return showModalBottomSheet<SafiScannedQrResult>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const SafiQrScannerSheet(),
    );
  }

  @override
  State<SafiQrScannerSheet> createState() => _SafiQrScannerSheetState();
}

class _SafiQrScannerSheetState extends State<SafiQrScannerSheet> {
  final MobileScannerController _scannerController = MobileScannerController(
    detectionSpeed: DetectionSpeed.noDuplicates,
  );
  final TextEditingController _manualCtrl = TextEditingController();
  bool _torchOn = false;
  bool _handled = false;
  String? _scanError;

  @override
  void dispose() {
    _scannerController.dispose();
    _manualCtrl.dispose();
    super.dispose();
  }

  void _acceptPayload(String raw) {
    if (_handled) return;
    final parsed = SafiScannedQrResult.parse(raw);
    if (parsed.kind == ScannedQrKind.unknown) {
      setState(
        () => _scanError =
            'Unrecognized QR code. Scan a SafiPay Pay QR or TRC20/BEP20/ERC20 address.',
      );
      return;
    }
    _handled = true;
    Navigator.of(context).pop(parsed);
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    return Container(
      height: MediaQuery.of(context).size.height * 0.84,
      padding: EdgeInsets.fromLTRB(20, 14, 20, 20 + bottomInset),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 44,
              height: 5,
              decoration: BoxDecoration(
                color: AppColors.border,
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.tr('Scan QR to Pay'),
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      context.tr(
                          'SafiPay Pay QR links & TRC20 / BEP20 / ERC20 wallets'),
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: AppLocalizations.tr('Close Scanner'),
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close_rounded),
              ),
            ],
          ),
          const SizedBox(height: 14),

          if (_scanError != null) ...[
            Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.errorSoft,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(
                _scanError!,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AppColors.error,
                ),
              ),
            ),
          ],

          // Camera Viewport with Emerald Reticle & Torch / Camera Controls
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(28),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Container(color: const Color(0xFF0F201D)),
                  MobileScanner(
                    controller: _scannerController,
                    onDetect: (capture) {
                      for (final barcode in capture.barcodes) {
                        final raw = barcode.rawValue;
                        if (raw != null && raw.trim().isNotEmpty) {
                          _acceptPayload(raw);
                          break;
                        }
                      }
                    },
                    errorBuilder: (_, error) => Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.videocam_off_rounded,
                              color: Colors.white70,
                              size: 42,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              error.errorDetails?.message ??
                                  'Camera permission unavailable. Paste a Pay Link or wallet address below.',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  // Centered Scan Frame Reticle
                  IgnorePointer(
                    child: Center(
                      child: Container(
                        width: 224,
                        height: 224,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(26),
                          border: Border.all(
                            color: const Color(0xFF42D6B8),
                            width: 3,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.primary.withValues(alpha: 0.25),
                              blurRadius: 24,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    bottom: 16,
                    left: 16,
                    right: 16,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _CameraPillButton(
                          icon: _torchOn
                              ? Icons.flash_on_rounded
                              : Icons.flash_off_rounded,
                          label: AppLocalizations.tr(_torchOn ? 'Flash On' : 'Flash'),
                          onTap: () async {
                            await _scannerController.toggleTorch();
                            if (mounted) {
                              setState(() => _torchOn = !_torchOn);
                            }
                          },
                        ),
                        const SizedBox(width: 12),
                        _CameraPillButton(
                          icon: Icons.cameraswitch_rounded,
                          label: AppLocalizations.tr('Flip'),
                          onTap: () => _scannerController.switchCamera(),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          // Manual Paste Pay Link / Wallet Address Fallback
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.border),
              boxShadow: AppShadows.claySurface,
            ),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _manualCtrl,
                    decoration: InputDecoration(
                      hintText: AppLocalizations.tr('Or paste https://safipay.net/pay?... or wallet'),
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      filled: false,
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () async {
                    final clip = await Clipboard.getData(Clipboard.kTextPlain);
                    final text = clip?.text?.trim() ?? '';
                    if (text.isNotEmpty) {
                      _manualCtrl.text = text;
                      _acceptPayload(text);
                    }
                  },
                  child: Text(AppLocalizations.tr('Paste')),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    minimumSize: Size.zero,
                  ),
                  onPressed: () => _acceptPayload(_manualCtrl.text),
                  child: Text(AppLocalizations.tr('Use')),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CameraPillButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _CameraPillButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.62),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: Colors.white, size: 17),
            const SizedBox(width: 6),
            Text(
              label,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
