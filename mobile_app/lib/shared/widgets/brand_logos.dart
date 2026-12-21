// ==============================================================================
// SAFIPAY OFFICIAL PAYMENT & CRYPTO BRAND VECTOR LOGOS
// File: lib/shared/widgets/brand_logos.dart
// ==============================================================================

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../../app/theme/app_theme.dart';

class BrandLogos {
  BrandLogos._();

  static const String _googleGSvg = '''
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24">
  <path fill="#4285F4" d="M23.745 12.27c0-.7-.06-1.4-.19-2.07H12v4.51h6.6c-.29 1.52-1.14 2.82-2.4 3.68v3.05h3.88c2.27-2.09 3.665-5.17 3.665-9.17Z"/>
  <path fill="#34A853" d="M12 24c3.3 0 6.08-1.09 8.1-2.96l-3.88-3.05c-1.1.74-2.51 1.18-4.22 1.18-3.24 0-5.99-2.19-6.97-5.13H1.03v3.14C3.05 21.2 7.21 24 12 24Z"/>
  <path fill="#FBBC05" d="M5.03 14.04c-.25-.74-.39-1.54-.39-2.36 0-.82.14-1.62.39-2.36V6.18H1.03C.37 7.49 0 8.96 0 10.68s.37 3.19 1.03 4.5l4-1.14Z"/>
  <path fill="#EA4335" d="M12 4.75c1.8 0 3.41.62 4.68 1.84l3.51-3.51C18.07 1.19 15.3 0 12 0 7.21 0 3.05 2.8 1.03 6.18l4 3.14C6.01 6.94 8.76 4.75 12 4.75Z"/>
</svg>
''';

  static const String _paypalSvg = '''
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24">
  <path fill="#003087" d="M7.076 21.337H2.47a.641.641 0 0 1-.633-.74L4.944.901C5.026.382 5.474 0 5.998 0h7.46c2.57 0 4.578.543 5.69 1.81 1.01 1.15 1.304 2.42 1.012 4.287-.023.143-.047.288-.077.437-.983 5.05-4.349 6.797-8.647 6.797h-2.19c-.524 0-.968.382-1.05.9l-1.12 7.106Z"/>
  <path fill="#0079C1" d="M20.056 6.535c-.02.126-.044.254-.072.385-.984 5.05-4.35 6.797-8.648 6.797H9.147c-.524 0-.968.382-1.05.9l-1.268 8.037a.555.555 0 0 0 .548.641h3.84c.458 0 .847-.334.918-.787l.038-.196.729-4.619.047-.255a.927.927 0 0 1 .917-.787h.578c3.743 0 6.674-1.52 7.53-5.918.358-1.838.172-3.37-.774-4.448a3.694 3.694 0 0 0-1.174-.753Z"/>
</svg>
''';

  static const String _usdtSvg = '''
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 32 32">
  <circle cx="16" cy="16" r="16" fill="#26A17B"/>
  <path fill="#FFFFFF" d="M17.922 17.383v-.002c-.11.008-.677.042-1.942.042-1.01 0-1.721-.03-1.971-.042v.003c-3.888-.171-6.79-.848-6.79-1.658 0-.809 2.902-1.486 6.79-1.66v2.644c.254.018.982.061 1.988.061 1.207 0 1.812-.05 1.925-.06v-2.643c3.88.173 6.775.85 6.775 1.658 0 .81-2.895 1.485-6.775 1.657m0-3.59v-2.366h5.414V7.819H8.595v3.608h5.414v2.365c-4.4.202-7.709 1.074-7.709 2.118 0 1.044 3.309 1.915 7.709 2.118v7.582h3.913v-7.584c4.393-.202 7.694-1.073 7.694-2.116 0-1.043-3.301-1.914-7.694-2.117"/>
</svg>
''';

  static const String _usdcSvg = '''
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 32 32">
  <circle cx="16" cy="16" r="16" fill="#2775CA"/>
  <path fill="#FFFFFF" d="M20.022 18.124c0-2.124-1.28-2.852-3.84-3.156-1.828-.243-2.193-.728-2.193-1.578 0-.85.61-1.396 1.828-1.396 1.097 0 1.707.364 2.011 1.275a.458.458 0 0 0 .427.303h.975a.416.416 0 0 0 .427-.425v-.06a3.04 3.04 0 0 0-2.743-2.489V9.142c0-.243-.183-.425-.487-.486h-.915c-.243 0-.426.182-.487.486v1.396c-1.829.242-2.986 1.456-2.986 2.974 0 2.002 1.218 2.791 3.778 3.095 1.707.303 2.255.668 2.255 1.639 0 .97-.853 1.638-2.011 1.638-1.585 0-2.133-.667-2.316-1.578-.06-.242-.244-.364-.427-.364h-1.036a.416.416 0 0 0-.426.425v.06c.243 1.518 1.219 2.61 3.23 2.914v1.457c0 .242.183.425.487.485h.915c.243 0 .426-.182.487-.485v-1.457c1.828-.303 3.047-1.578 3.047-3.217Z"/>
  <path fill="#FFFFFF" d="M12.646 24.436c-4.754-1.7-7.192-6.919-5.485-11.653.914-2.55 2.925-4.491 5.485-5.402.244-.121.366-.303.366-.607v-.85c0-.242-.122-.424-.366-.485h-.183C6.856 7.14 3.626 13.087 5.394 18.67a9.984 9.984 0 0 0 7.069 7.041c.244.06.487-.06.548-.303v-.85c0-.183-.122-.425-.365-.486Zm6.887-19.017c-.244-.06-.488.061-.549.304v.85c0 .242.183.424.366.546 4.754 1.7 7.192 6.919 5.485 11.653-.914 2.55-2.925 4.491-5.485 5.402-.244.121-.366.303-.366.607v.85c0 .242.122.424.366.485h.183c5.607-1.76 8.837-7.707 7.069-13.29a9.984 9.984 0 0 0-7.069-7.042Z"/>
</svg>
''';

  static const String _visaSvg = '''
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 48 16">
  <path fill="#1A1F71" d="M18.6 1.2L15.4 14.8h-3.8L14.8 1.2h3.8zm15.8 8.8l2-5.4 1.1 5.4h-3.1zm4.2 4.8h3.5L39 1.2h-3.2c-.7 0-1.3.4-1.6 1l-5.7 12.6h4l.8-2.2h4.9l.4 2.2zm-10.1-4.4c0-3.6-5-3.8-5-5.4 0-.5.5-1 1.5-1.1.5-.1 1.9-.1 3.5.6l.6-2.9C28.2 1.2 26.9 1 25.4 1c-3.8 0-6.5 2-6.5 4.9 0 2.1 1.9 3.3 3.4 4 1.5.7 2 1.2 2 1.9 0 1-1.2 1.5-2.4 1.5-2 0-3.1-.5-4-1l-.7 3c.9.4 2.6.8 4.3.8 4 0 6.8-2 6.8-5.1zM13.3 1.2L7 14.8H3L.1 3.4C-.1 2.7-.2 2.4-.8 2.1c-.9-.5-2.4-.9-3.7-1.2l.1-.5h6.1c.8 0 1.5.5 1.7 1.4l1.5 8 3.7-9.4h4.7z"/>
</svg>
''';

  static Widget googlePayBadge({double size = 48}) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border.withValues(alpha: 0.65)),
      ),
      padding: EdgeInsets.all(size * 0.22),
      child: SvgPicture.string(_googleGSvg),
    );
  }

  static Widget applePayBadge({double size = 48}) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: const Color(0xFF0A0A0D),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
      ),
      child: const Center(
        child: Icon(Icons.apple, color: Colors.white, size: 26),
      ),
    );
  }

  static Widget paypalBadge({double size = 48}) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border.withValues(alpha: 0.65)),
      ),
      padding: EdgeInsets.all(size * 0.22),
      child: SvgPicture.string(_paypalSvg),
    );
  }

  static Widget bankCardDualBadge({double size = 48}) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF14213D), Color(0xFF0D1528)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned(
            top: 9,
            child: Text(
              'VISA',
              style: TextStyle(
                color: Colors.white,
                fontSize: size * 0.19,
                fontWeight: FontWeight.w900,
                fontStyle: FontStyle.italic,
                letterSpacing: 0.5,
              ),
            ),
          ),
          Positioned(
            bottom: 8,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 11,
                  height: 11,
                  decoration: const BoxDecoration(
                    color: Color(0xFFEB001B),
                    shape: BoxShape.circle,
                  ),
                ),
                Transform.translate(
                  offset: const Offset(-4, 0),
                  child: Container(
                    width: 11,
                    height: 11,
                    decoration: BoxDecoration(
                      color: const Color(0xFFF79E1B).withValues(alpha: 0.9),
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static Widget usdtBadge({double size = 48}) {
    return SizedBox(
      width: size,
      height: size,
      child: Padding(
        padding: EdgeInsets.all(size * 0.08),
        child: SvgPicture.string(_usdtSvg),
      ),
    );
  }

  static Widget usdcBadge({double size = 48}) {
    return SizedBox(
      width: size,
      height: size,
      child: Padding(
        padding: EdgeInsets.all(size * 0.08),
        child: SvgPicture.string(_usdcSvg),
      ),
    );
  }

  static Widget visaDirectBadge({double size = 48}) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border.withValues(alpha: 0.65)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 4),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SvgPicture.string(_visaSvg, height: 11),
            const SizedBox(height: 3),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
              decoration: BoxDecoration(
                color: const Color(0xFFF7B600),
                borderRadius: BorderRadius.circular(4),
              ),
              child: const Text(
                'DIRECT',
                style: TextStyle(
                  fontSize: 6.5,
                  fontWeight: FontWeight.w900,
                  color: Color(0xFF1A1F71),
                  letterSpacing: 0.3,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
