import 'package:flutter/material.dart';
import '../../app/theme/app_theme.dart';

/// Resolves a merchant/website name to a domain and renders its high-res logo
/// with a clean monogram fallback when offline or unknown.
class MerchantLogoAvatar extends StatelessWidget {
  final String merchantName;
  final double size;
  final double radius;
  final bool isSystem;

  const MerchantLogoAvatar({
    super.key,
    required this.merchantName,
    this.size = 64,
    this.radius = 20,
    this.isSystem = false,
  });

  static bool isSystemTransaction({
    required String title,
    String category = '',
  }) {
    final lowerTitle = title.toLowerCase();
    final lowerCat = category.toUpperCase();
    for (final brand in _brandDomains.keys) {
      if (brand != 'stripe' && lowerTitle.contains(brand)) {
        return false;
      }
    }
    if (lowerCat == 'CARD_PURCHASE' &&
        !lowerTitle.contains('safipay') &&
        !lowerTitle.contains('adjustment')) {
      return false;
    }
    return true;
  }

  static const Map<String, String> _brandDomains = {
    'paypal': 'paypal.com',
    'apple': 'apple.com',
    'itunes': 'apple.com',
    'app store': 'apple.com',
    'google': 'google.com',
    'youtube': 'youtube.com',
    'amazon': 'amazon.com',
    'amzn': 'amazon.com',
    'aws': 'aws.amazon.com',
    'netflix': 'netflix.com',
    'spotify': 'spotify.com',
    'uber': 'uber.com',
    'stripe': 'stripe.com',
    'meta': 'meta.com',
    'facebook': 'facebook.com',
    'fb': 'facebook.com',
    'instagram': 'instagram.com',
    'whatsapp': 'whatsapp.com',
    'openai': 'openai.com',
    'chatgpt': 'openai.com',
    'anthropic': 'anthropic.com',
    'claude': 'anthropic.com',
    'microsoft': 'microsoft.com',
    'xbox': 'xbox.com',
    'adobe': 'adobe.com',
    'airbnb': 'airbnb.com',
    'booking': 'booking.com',
    'expedia': 'expedia.com',
    'aliexpress': 'aliexpress.com',
    'alibaba': 'alibaba.com',
    'shein': 'shein.com',
    'temu': 'temu.com',
    'steam': 'steampowered.com',
    'playstation': 'playstation.com',
    'sony': 'sony.com',
    'cloudflare': 'cloudflare.com',
    'hostinger': 'hostinger.com',
    'namecheap': 'namecheap.com',
    'godaddy': 'godaddy.com',
    'wise': 'wise.com',
    'revolut': 'revolut.com',
    'binance': 'binance.com',
    'coinbase': 'coinbase.com',
    'wirex': 'wirexapp.com',
    'bolt': 'bolt.eu',
    'deliveroo': 'deliveroo.co.uk',
    'doordash': 'doordash.com',
    'shopify': 'shopify.com',
    'canva': 'canva.com',
    'figma': 'figma.com',
    'github': 'github.com',
    'vercel': 'vercel.com',
    'digitalocean': 'digitalocean.com',
    'zoom': 'zoom.us',
    'slack': 'slack.com',
    'notion': 'notion.so',
    'dropbox': 'dropbox.com',
    'ebay': 'ebay.com',
    'etsy': 'etsy.com',
    'walmart': 'walmart.com',
    'target': 'target.com',
    'starbucks': 'starbucks.com',
    'mcdonald': 'mcdonalds.com',
    'tiktok': 'tiktok.com',
    'twitter': 'x.com',
    'twitch': 'twitch.tv',
    'discord': 'discord.com',
    'telegram': 'telegram.org',
    'emirates': 'emirates.com',
    'turkish': 'turkishairlines.com',
    'ryanair': 'ryanair.com',
    'lufthansa': 'lufthansa.com',
    'coursera': 'coursera.org',
    'udemy': 'udemy.com',
    'linkedin': 'linkedin.com',
    'hetzner': 'hetzner.com',
    'ovh': 'ovhcloud.com',
  };

  static String? resolveDomain(String raw) {
    final trimmed = raw.trim().toLowerCase();
    if (trimmed.isEmpty) return null;

    // 1. Direct domain match inside merchant descriptor (e.g. "NETFLIX.COM", "help.uber.com")
    final domainMatch = RegExp(
      r'([a-z0-9-]+\.(?:com|net|org|io|co|ai|app|dev|eu|uk|de|fr|us|so|tv|gg|me))',
    ).firstMatch(trimmed);
    if (domainMatch != null) {
      return domainMatch.group(1);
    }

    // 2. Known brand keyword match (e.g. "PAYPAL *MERCHANT", "WIREX0219")
    for (final entry in _brandDomains.entries) {
      if (trimmed.contains(entry.key)) {
        return entry.value;
      }
    }

    // 3. Fallback: clean first word + .com (e.g. "BESTBUY #102" -> "bestbuy.com")
    final normalized = trimmed
        .replaceAll(RegExp(r'[*#_\-\d]+'), ' ')
        .trim()
        .split(RegExp(r'\s+'))
        .firstWhere((w) => w.length >= 3, orElse: () => '');
    if (normalized.isEmpty || !RegExp(r'^[a-z]+$').hasMatch(normalized)) {
      return null;
    }
    return '$normalized.com';
  }

  static String _initials(String raw) {
    final words = raw
        .trim()
        .replaceAll(RegExp(r'[*#_\-\d]+'), ' ')
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .toList();
    if (words.isEmpty) return 'SP';
    if (words.length == 1) {
      return words.first.substring(0, words.first.length >= 2 ? 2 : 1).toUpperCase();
    }
    return '${words[0][0]}${words[1][0]}'.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    if (isSystem) {
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: AppColors.isDark
                ? const [Color(0xFF102226), Color(0xFF0A1217)]
                : const [Color(0xFF103C36), Color(0xFF1F7565)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(radius),
          border: Border.all(
            color: AppColors.isDark
                ? AppColors.darkAccentPrimary.withValues(alpha: 0.34)
                : Colors.white.withValues(alpha: 0.18),
            width: 1,
          ),
          boxShadow: AppShadows.softCard,
        ),
        clipBehavior: Clip.antiAlias,
        padding: EdgeInsets.all(size * 0.14),
        child: Image.asset(
          'assets/images/icon.png',
          fit: BoxFit.contain,
          errorBuilder: (_, __, ___) => _FallbackMonogram(
            initials: 'SP',
            size: size,
          ),
        ),
      );
    }

    final domain = resolveDomain(merchantName);
    final clearbitUrl =
        domain != null ? 'https://logo.clearbit.com/$domain' : null;
    final faviconUrl = domain != null
        ? 'https://www.google.com/s2/favicons?domain=$domain&sz=128'
        : null;

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: AppColors.border, width: 1),
        boxShadow: AppShadows.softCard,
      ),
      clipBehavior: Clip.antiAlias,
      child: clearbitUrl == null
          ? _FallbackMonogram(initials: _initials(merchantName), size: size)
          : Image.network(
              clearbitUrl,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => Padding(
                padding: EdgeInsets.all(size * 0.18),
                child: Image.network(
                  faviconUrl!,
                  fit: BoxFit.contain,
                  errorBuilder: (_, __, ___) => _FallbackMonogram(
                    initials: _initials(merchantName),
                    size: size,
                  ),
                ),
              ),
            ),
    );
  }
}

class _FallbackMonogram extends StatelessWidget {
  final String initials;
  final double size;

  const _FallbackMonogram({required this.initials, required this.size});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: AppColors.primaryGradient,
        borderRadius: BorderRadius.circular(size * 0.24),
      ),
      alignment: Alignment.center,
      child: Text(
        initials,
        style: TextStyle(
          color: AppColors.onPrimary,
          fontSize: size * 0.34,
          fontWeight: FontWeight.w900,
          letterSpacing: 0.5,
        ),
      ),
    );
  }
}
