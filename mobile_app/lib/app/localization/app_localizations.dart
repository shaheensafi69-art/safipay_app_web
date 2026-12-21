// ==============================================================================
// SAFIPAY LOCALIZATION SYSTEM (ENGLISH, DARI, PASHTO + RTL/LTR + SYSTEM MESSAGES)
// File: lib/app/localization/app_localizations.dart
// ==============================================================================

import 'package:flutter/material.dart';
import 'safi_translations.dart';
import 'safi_translations_extra.dart';

class SafiLang {
  final String fa;
  final String ps;
  const SafiLang({required this.fa, required this.ps});
}

class AppLocalizations {
  AppLocalizations._();

  static String currentLocale = 'en';

  static String normalizeCode(String code) {
    final c = code.trim().toLowerCase();
    if (c == 'fa' || c == 'fa_af' || c == 'dari' || c == 'fa-af') {
      return 'fa_af';
    }
    if (c == 'ps' || c == 'ps_af' || c == 'pashto' || c == 'ps-af') {
      return 'ps';
    }
    return 'en';
  }

  static bool isSupportedCode(String code) {
    final c = code.trim().toLowerCase();
    return c == 'en' ||
        c == 'fa' ||
        c == 'fa_af' ||
        c == 'fa-af' ||
        c == 'ps' ||
        c == 'ps_af' ||
        c == 'ps-af';
  }

  static void setLocale(String code) {
    currentLocale = normalizeCode(code);
  }

  static bool get isRtl => currentLocale == 'fa_af' || currentLocale == 'ps';
  static bool get isDari => currentLocale == 'fa_af';
  static bool get isPashto => currentLocale == 'ps';
  static bool get isEnglish => currentLocale == 'en';

  static TextDirection get textDirection =>
      isRtl ? TextDirection.rtl : TextDirection.ltr;

  static IconData chevronForward(BuildContext context) =>
      Directionality.of(context) == TextDirection.rtl
          ? Icons.chevron_left_rounded
          : Icons.chevron_right_rounded;

  static Locale get flutterLocale {
    switch (currentLocale) {
      case 'fa_af':
        return const Locale('fa', 'AF');
      case 'ps':
        return const Locale('ps', 'AF');
      default:
        return const Locale('en', 'US');
    }
  }

  static String get languageDisplayName {
    switch (currentLocale) {
      case 'fa_af':
        return 'دری (افغانستان)';
      case 'ps':
        return 'پښتو (افغانستان)';
      default:
        return 'English (US)';
    }
  }

  /// Translate by key with optional {placeholder} substitutions
  static String t(String key, [Map<String, String>? args]) {
    final entry = _keyed[key];
    String value;
    if (entry != null) {
      value = switch (currentLocale) {
        'fa_af' => entry.fa,
        'ps' => entry.ps,
        _ => en[key] ?? key,
      };
    } else {
      value = tr(en[key] ?? key);
    }
    if (args != null) {
      args.forEach((k, v) {
        value = value.replaceAll('{$k}', v);
      });
    }
    return value;
  }

  /// Translate any English UI phrase, status, or system message into the active locale.
  static String tr(String englishText) {
    if (currentLocale == 'en' || englishText.trim().isEmpty) {
      return englishText;
    }
    final trimmed = englishText.trim();
    final merged = safiPhraseTranslations[trimmed] ??
        safiExtendedTranslations[trimmed] ??
        _mergedLower[trimmed.toLowerCase()];
    if (merged != null) {
      return currentLocale == 'fa_af' ? merged.fa : merged.ps;
    }
    final exact = _phrases[trimmed];
    if (exact != null) {
      return currentLocale == 'fa_af' ? exact.fa : exact.ps;
    }
    final lowerMatch = _phrasesLower[trimmed.toLowerCase()];
    if (lowerMatch != null) {
      return currentLocale == 'fa_af' ? lowerMatch.fa : lowerMatch.ps;
    }
    return localizeSystemMessage(trimmed);
  }

  static final Map<String, SafiLangEntry> _mergedLower = {
    for (final e in safiPhraseTranslations.entries)
      e.key.toLowerCase(): e.value,
    for (final e in safiExtendedTranslations.entries)
      e.key.toLowerCase(): e.value,
  };

  /// Translates dynamic/backend system messages, errors, statuses, and notifications.
  static String localizeSystemMessage(String raw) {
    if (currentLocale == 'en' || raw.trim().isEmpty) return raw;
    final text = raw.trim();
    final lower = text.toLowerCase();

    // Direct phrase lookup first
    final merged = safiPhraseTranslations[text] ??
        safiExtendedTranslations[text] ??
        _mergedLower[lower];
    if (merged != null) {
      return currentLocale == 'fa_af' ? merged.fa : merged.ps;
    }
    final direct = _phrases[text] ?? _phrasesLower[lower];
    if (direct != null) {
      return currentLocale == 'fa_af' ? direct.fa : direct.ps;
    }

    // Dynamic patterns
    if (lower.startsWith('language set to ')) {
      return currentLocale == 'fa_af'
          ? 'زبان برنامه با موفقیت تغییر یافت.'
          : 'د اپلیکیشن ژبه په بریالیتوب سره بدله شوه.';
    }
    if (lower.contains('invalid login credentials') ||
        lower.contains('invalid email or password')) {
      return currentLocale == 'fa_af'
          ? 'ایمیل یا رمز عبور اشتباه است.'
          : 'بریښنالیک یا پټنوم ناسم دی.';
    }
    if (lower.contains('email not confirmed')) {
      return currentLocale == 'fa_af'
          ? 'ایمیل شما هنوز تأیید نشده است. لطفاً صندوق ورودی خود را بررسی کنید.'
          : 'ستاسو بریښنالیک لا نه دی تایید شوی. مهرباني وکړئ خپل انباکس وګورئ.';
    }
    if (lower.contains('user already registered') ||
        lower.contains('already exists')) {
      return currentLocale == 'fa_af'
          ? 'این حساب کاربری از قبل ثبت شده است.'
          : 'دا حساب مخکې ثبت شوی دی.';
    }
    if (lower.contains('insufficient balance') ||
        lower.contains('insufficient funds')) {
      return currentLocale == 'fa_af'
          ? 'موجودی حساب کافی نیست.'
          : 'د حساب بیلانس کافي نه دی.';
    }
    if (lower.contains('network') ||
        lower.contains('socketexception') ||
        lower.contains('failed host lookup') ||
        lower.contains('connection')) {
      return currentLocale == 'fa_af'
          ? 'اتصال به اینترنت برقرار نیست. لطفاً شبکه خود را بررسی کنید.'
          : 'انټرنیټ پیوستون نشته. مهرباني وکړئ خپله شبکه وګورئ.';
    }
    if (lower.contains('timeout') || lower.contains('timed out')) {
      return currentLocale == 'fa_af'
          ? 'زمان درخواست به پایان رسید. لطفاً دوباره تلاش کنید.'
          : 'د غوښتنې وخت پای ته ورسېد. مهرباني وکړئ بیا هڅه وکړئ.';
    }
    if (lower.contains('unauthorized') || lower.contains('jwt expired')) {
      return currentLocale == 'fa_af'
          ? 'نشست شما منقضی شده است. لطفاً دوباره وارد شوید.'
          : 'ستاسو ناسته پای ته رسېدلې ده. مهرباني وکړئ بیا ننوځئ.';
    }
    if (lower.contains('too many requests') || lower.contains('rate limit')) {
      return currentLocale == 'fa_af'
          ? 'تعداد درخواست‌ها بیش از حد مجاز است. لطفاً چند لحظه بعد تلاش کنید.'
          : 'ډیرې غوښتنې شوي دي. مهرباني وکړئ لږ وروسته بیا هڅه وکړئ.';
    }
    if (lower.contains('enter an amount of at least')) {
      final match = RegExp(r'\$?([0-9]+(?:\.[0-9]+)?)').firstMatch(text);
      final amt = match?.group(1) ?? '0.01';
      return currentLocale == 'fa_af'
          ? 'حداقل مبلغ مجاز $amt دالر است.'
          : 'لږ تر لږه اجازه ورکړل شوې اندازه $amt ډالر ده.';
    }
    if (lower.endsWith(' is required')) {
      final field = text.substring(0, text.length - ' is required'.length);
      final localField = tr(field);
      return currentLocale == 'fa_af'
          ? '$localField الزامی است.'
          : '$localField اړین دی.';
    }
    if (lower.contains('press back again to exit')) {
      return currentLocale == 'fa_af'
          ? 'برای خروج از برنامه دوباره دکمه بازگشت را فشار دهید.'
          : 'د اپلیکیشن څخه د وتلو لپاره بیا د شا تڼۍ کېکاږئ.';
    }
    if (lower.contains('kyc') && lower.contains('approved')) {
      return currentLocale == 'fa_af'
          ? 'احراز هویت شما تأیید شد.'
          : 'ستاسو د هویت تایید ومنل شو.';
    }
    if (lower.contains('kyc') && lower.contains('rejected')) {
      return currentLocale == 'fa_af'
          ? 'احراز هویت شما رد شد. لطفاً مدارک را دوباره بررسی کنید.'
          : 'ستاسو د هویت تایید رد شو. مهرباني وکړئ اسناد بیا وګورئ.';
    }
    if (lower.contains('card') && lower.contains('frozen')) {
      return currentLocale == 'fa_af'
          ? 'کارت مجازی شما مسدود شد.'
          : 'ستاسو مجازي کارت کنګل شو.';
    }
    if (lower.contains('card') && lower.contains('unfrozen')) {
      return currentLocale == 'fa_af'
          ? 'کارت مجازی شما فعال شد.'
          : 'ستاسو مجازي کارت فعال شو.';
    }
    if (lower.contains('deposit') && lower.contains('credited')) {
      return currentLocale == 'fa_af'
          ? 'واریز شما با موفقیت به حساب افزوده شد.'
          : 'ستاسو زیرمه په بریالیتوب سره حساب ته اضافه شوه.';
    }
    if (lower.contains('transfer') && lower.contains('completed')) {
      return currentLocale == 'fa_af'
          ? 'انتقال وجه با موفقیت انجام شد.'
          : 'د پیسو لیږد په بریالیتوب سره ترسره شو.';
    }
    if (lower.contains('3ds') || lower.contains('3-d secure')) {
      return currentLocale == 'fa_af'
          ? 'تأیید امنیتی خرید کارت (3DS)'
          : 'د کارت پیرود امنیتي تایید (3DS)';
    }
    final stepMatch = RegExp(r'^Step (\d+) of (\d+) • (.+)$').firstMatch(text);
    if (stepMatch != null) {
      final s = stepMatch.group(1)!;
      final total = stepMatch.group(2)!;
      final label = tr(stepMatch.group(3)!);
      return currentLocale == 'fa_af'
          ? 'مرحله $s از $total • $label'
          : '$s له $total پړاو • $label';
    }
    if (text.startsWith('Wallet: ')) {
      final amt = text.substring('Wallet: '.length);
      return currentLocale == 'fa_af' ? 'کیف پول: $amt' : 'بټوه: $amt';
    }
    if (text.startsWith('Max: ')) {
      final amt = text.substring('Max: '.length);
      return currentLocale == 'fa_af' ? 'حداکثر: $amt' : 'اعظمي: $amt';
    }
    if (text.startsWith('Expires in ')) {
      final t = text.substring('Expires in '.length);
      return currentLocale == 'fa_af' ? 'انقضا در $t' : 'په $t کې پای ته رسیږي';
    }
    if (text.startsWith('Auto-mask ')) {
      final t = text.substring('Auto-mask '.length);
      return currentLocale == 'fa_af' ? 'پنهان‌سازی خودکار $t' : 'په اوتومات ډول پټول $t';
    }
    final savedRecMatch = RegExp(r'^Saved Recipients \((\d+)\)$').firstMatch(text);
    if (savedRecMatch != null) {
      final count = savedRecMatch.group(1)!;
      return currentLocale == 'fa_af'
          ? 'گیرندگان ذخیره‌شده ($count)'
          : 'خوندي شوي ترلاسه کوونکي ($count)';
    }
    final txWithMatch = RegExp(r'^Transactions with (.+) \((\d+)\)$').firstMatch(text);
    if (txWithMatch != null) {
      return currentLocale == 'fa_af'
          ? 'تراکنش‌ها با ${txWithMatch.group(1)} (${txWithMatch.group(2)})'
          : 'له ${txWithMatch.group(1)} سره راکړې ورکړې (${txWithMatch.group(2)})';
    }
    if (text.startsWith('No transactions yet with ')) {
      final name = text.substring('No transactions yet with '.length);
      return currentLocale == 'fa_af'
          ? 'هنوز تراکنشی با $name ثبت نشده است'
          : 'تر اوسه له $name سره کومه راکړه ورکړه نشته';
    }
    final closeCardMatch = RegExp(r'^Close Visa •••• (\d+) Permanently\?$').firstMatch(text);
    if (closeCardMatch != null) {
      final l4 = closeCardMatch.group(1)!;
      return currentLocale == 'fa_af'
          ? 'کارت ویزا •••• $l4 برای همیشه بسته شود؟'
          : 'ویزا کارت •••• $l4 د تل لپاره وتړل شي؟';
    }
    final directDepMatch = RegExp(r'^Direct Deposit to Visa •••• (\d+)$').firstMatch(text);
    if (directDepMatch != null) {
      final l4 = directDepMatch.group(1)!;
      return currentLocale == 'fa_af'
          ? 'واریز مستقیم به ویزا •••• $l4'
          : 'ویزا کارت •••• $l4 ته مستقیم زیرمه';
    }
    final sentToMatch = RegExp(r'^Sent (.+) to (.+)$').firstMatch(text);
    if (sentToMatch != null) {
      return currentLocale == 'fa_af'
          ? '${sentToMatch.group(1)} به ${sentToMatch.group(2)} ارسال شد'
          : '${sentToMatch.group(1)} ${sentToMatch.group(2)} ته واستول شول';
    }
    if (lower.startsWith('could not ') ||
        lower.startsWith('failed to ') ||
        lower.startsWith('unable to ') ||
        lower.startsWith('action failed') ||
        lower.startsWith('action unavailable') ||
        lower.startsWith('appeal failed') ||
        lower.startsWith('request failed') ||
        lower.startsWith('photo upload failed')) {
      return currentLocale == 'fa_af'
          ? 'عملیات انجام نشد. لطفاً دوباره تلاش کنید.'
          : 'عملیات ترسره نشو. مهرباني وکړئ بیا هڅه وکړئ.';
    }
    if (lower.contains('added to family & friends')) {
      final name = text.split(' added to ').first;
      return currentLocale == 'fa_af'
          ? '$name به خانواده و دوستان اضافه شد!'
          : '$name د کورنۍ او ملګرو لیست ته اضافه شو!';
    }
    if (lower.contains('removed from contacts')) {
      final name = text.split(' removed from ').first;
      return currentLocale == 'fa_af'
          ? '$name از مخاطبین حذف شد.'
          : '$name له اړیکو څخه لرې شو.';
    }
    if (lower.contains('saved to contacts')) {
      final name = text.split(' saved to ').first;
      return currentLocale == 'fa_af'
          ? '$name در مخاطبین ذخیره شد.'
          : '$name په اړیکو کې خوندي شو.';
    }
    if (lower.startsWith('no safipay user found for ')) {
      return currentLocale == 'fa_af'
          ? 'هیچ کاربر صافی‌پی با این مشخصات یافت نشد.'
          : 'په دې معلوماتو کوم صافي پې کارونکی ونه موندل شو.';
    }
    if (lower.startsWith('payment request for ')) {
      return currentLocale == 'fa_af'
          ? 'درخواست پرداخت با موفقیت ارسال شد.'
          : 'د تادیې غوښتنه په بریالیتوب سره واستول شوه.';
    }
    if (lower.startsWith('payment request marked as ')) {
      return currentLocale == 'fa_af'
          ? 'وضعیت درخواست پرداخت به‌روزرسانی شد.'
          : 'د تادیې غوښتنې حالت تازه شو.';
    }
    if (text.contains(' copied: ')) {
      final parts = text.split(' copied: ');
      return currentLocale == 'fa_af'
          ? '${tr(parts.first)} کپی شد: ${parts.last}'
          : '${tr(parts.first)} کاپي شو: ${parts.last}';
    }
    final ipMatch = RegExp(r'^Auto-selected from your IP location \((.+)\) — tap above to change\.$').firstMatch(text);
    if (ipMatch != null) {
      final loc = ipMatch.group(1)!;
      return currentLocale == 'fa_af'
          ? 'بر اساس موقعیت IP شما ($loc) به‌صورت خودکار انتخاب شد — برای تغییر بالا را لمس کنید.'
          : 'ستاسو د IP موقعیت ($loc) پر بنسټ په اوتومات ډول وټاکل شو — د بدلولو لپاره پورته کلیک وکړئ.';
    }
    final cryptoFeeMatch = RegExp(r'^Fund via TRC20, BEP20, or ERC20 • (.+)% fee$').firstMatch(text);
    if (cryptoFeeMatch != null) {
      final pct = cryptoFeeMatch.group(1)!;
      return currentLocale == 'fa_af'
          ? 'واریز از طریق TRC20، BEP20 یا ERC20 • کارمزد $pct٪'
          : 'د TRC20، BEP20 یا ERC20 له لارې زیرمه • $pct٪ فیس';
    }
    final vdFeeMatch = RegExp(r'^Receive push-to-card settlements • (.+)% fee$').firstMatch(text);
    if (vdFeeMatch != null) {
      final pct = vdFeeMatch.group(1)!;
      return currentLocale == 'fa_af'
          ? 'دریافت تسویه مستقیم روی کارت • کارمزد $pct٪'
          : 'مستقیم کارت ته پیسې ترلاسه کړئ • $pct٪ فیس';
    }
    final vdFeePctMatch = RegExp(r'^Visa Direct Fee \((.+)%\)$').firstMatch(text);
    if (vdFeePctMatch != null) {
      final pct = vdFeePctMatch.group(1)!;
      return currentLocale == 'fa_af'
          ? 'کارمزد ویزا دایرکت ($pct٪)'
          : 'د ویزا ډایرکټ فیس ($pct٪)';
    }
    final vdPerDepositMatch = RegExp(r'^(.+)% per settled deposit$').firstMatch(text);
    if (vdPerDepositMatch != null) {
      final pct = vdPerDepositMatch.group(1)!;
      return currentLocale == 'fa_af'
          ? '$pct٪ برای هر واریز تسویه‌شده'
          : 'په هر تصفیه شوي زیرمه $pct٪';
    }
    final finalityMatch = RegExp(r'^2\. Finality \((\d+) Blocks\)$').firstMatch(text);
    if (finalityMatch != null) {
      final n = finalityMatch.group(1)!;
      return currentLocale == 'fa_af'
          ? '۲. نهایی‌شدن ($n بلاک)'
          : '۲. وروستی تایید ($n بلاکونه)';
    }
    final sendUsdcMatch = RegExp(r'^Send ONLY Circle Native USDC on Polygon PoS \(min \$?([^,]+), (\d+) confirmations\)\. Bridged USDC\.e and other networks will not be credited\.$').firstMatch(text);
    if (sendUsdcMatch != null) {
      return currentLocale == 'fa_af'
          ? 'فقط Circle Native USDC را در شبکه Polygon PoS بفرستید (حداقل ${sendUsdcMatch.group(1)} دالر، ${sendUsdcMatch.group(2)} تأییدیه). USDC.e یا شبکه‌های دیگر اضافه نمی‌شوند.'
          : 'یوازې پر Polygon PoS شبکه Circle Native USDC واستوئ (لږ تر لږه ${sendUsdcMatch.group(1)} ډالر، ${sendUsdcMatch.group(2)} تاییدي). نورې شبکې نه منل کیږي.';
    }
    final sendUsdtMatch = RegExp(r'^Send ONLY USDT on TRON \(([^,]+), min \$?([^,]+), (\d+) confirmations\)\. Sending other tokens or networks may result in permanent loss\.$').firstMatch(text);
    if (sendUsdtMatch != null) {
      return currentLocale == 'fa_af'
          ? 'فقط تتر (USDT) را در شبکه TRON (${sendUsdtMatch.group(1)}، حداقل ${sendUsdtMatch.group(2)} دالر، ${sendUsdtMatch.group(3)} تأییدیه) بفرستید. ارسال سایر توکن‌ها یا شبکه‌ها باعث از دست رفتن دائمی دارایی می‌شود.'
          : 'یوازې پر TRON شبکه USDT (${sendUsdtMatch.group(1)}، لږ تر لږه ${sendUsdtMatch.group(2)} ډالر، ${sendUsdtMatch.group(3)} تاییدي) واستوئ. نور توکنونه د تل لپاره له لاسه وتلای شي.';
    }
    final cardTermsMatch = RegExp(r'Under the card program terms, every virtual Visa card must record at least ([^\s]+) in cumulative qualifying transactions over every (\d+) consecutive days\.').firstMatch(text);
    if (cardTermsMatch != null) {
      final minAmt = cardTermsMatch.group(1)!;
      final days = cardTermsMatch.group(2)!;
      return currentLocale == 'fa_af'
          ? 'طبق قوانین برنامه کارت، هر کارت مجازی ویزا باید در هر $days روز متوالی حداقل $minAmt تراکنش واجد شرایط ثبت کند.\n\nکارت‌هایی که پس از $days روز کمتر از $minAmt فعالیت داشته باشند، در روز ۴۵ و ۵۵ هشدار دریافت کرده و ممکن است در روز $days به‌صورت خودکار بسته شوند.'
          : 'د کارت پروګرام د قوانینو له مخې، هر مجازي ویزا کارت باید په هرو $days پرله‌پسې ورځو کې لږ تر لږه $minAmt معتبرو معاملو حجم ولري.\n\nکه تر $days ورځو وروسته حجم له $minAmt کم وي، په ۴۵ او ۵۵ ورځ خبرداری لیږل کیږي او په $days ورځ کارت تړل کیدای شي.';
    }
    final acceptTermsMatch = RegExp(r'^I understand and accept the (\d+)-day / ([^\s]+) qualifying activity requirement\.$').firstMatch(text);
    if (acceptTermsMatch != null) {
      final days = acceptTermsMatch.group(1)!;
      final amt = acceptTermsMatch.group(2)!;
      return currentLocale == 'fa_af'
          ? 'الزام حداقل $amt فعالیت واجد شرایط در هر $days روز را می‌پذیرم.'
          : 'زه په هرو $days ورځو کې د $amt معتبرو معاملو شرط منم.';
    }
    final visaReadyMatch = RegExp(r'^Your SafiPay Virtual Visa ending in •••• (\d+) is ready for immediate use\.$').firstMatch(text);
    if (visaReadyMatch != null) {
      final l4 = visaReadyMatch.group(1)!;
      return currentLocale == 'fa_af'
          ? 'کارت مجازی ویزا صافی‌پی شما با شماره پایانی •••• $l4 آماده استفاده فوری است.'
          : 'ستاسو د صافي پې مجازي ویزا کارت چې په •••• $l4 پای ته رسیږي سملاسي د کارولو لپاره چمتو دی.';
    }
    final cryptoPinMatch = RegExp(r'^Enter your 6-digit SafiPay PIN to send ([^\s]+) on (.+)\.$').firstMatch(text);
    if (cryptoPinMatch != null) {
      final asset = cryptoPinMatch.group(1)!;
      final net = cryptoPinMatch.group(2)!;
      return currentLocale == 'fa_af'
          ? 'برای ارسال $asset در شبکه $net، پین امنیتی ۶ رقمی خود را وارد کنید.'
          : 'پر $net شبکه د $asset استولو لپاره خپل ۶ عددي امنیتي پین دننه کړئ.';
    }
    final supportClosedMatch = RegExp(r'^This support chat was marked ([^.]+)\. Open a new conversation to contact support again\.$').firstMatch(text);
    if (supportClosedMatch != null) {
      final st = localizeStatus(supportClosedMatch.group(1)!);
      return currentLocale == 'fa_af'
          ? 'این گفت‌وگوی پشتیبانی به‌عنوان «$st» علامت‌گذاری شد. برای تماس دوباره، گفت‌وگوی جدیدی باز کنید.'
          : 'دا د ملاتړ خبرې د «$st» په توګه نښه شوې. د بیا اړیکې لپاره نوې خبرې پیل کړئ.';
    }
    final directCardDepMatch = RegExp(r'^Direct Crypto Deposit \(([^•]+) • ([^)]+)\)$').firstMatch(text);
    if (directCardDepMatch != null) {
      final token = directCardDepMatch.group(1)!.trim();
      final net = directCardDepMatch.group(2)!.trim();
      return currentLocale == 'fa_af'
          ? 'واریز مستقیم به کارت ($token • $net)'
          : 'کارت ته مستقیم زیرمه ($token • $net)';
    }
    final sendOnlyCardMatch = RegExp(r'^Important: Send only (.+) on ([^,]+), and at least \$?([^\s.]+)\. Other tokens or networks cannot be credited or recovered\.$').firstMatch(text);
    if (sendOnlyCardMatch != null) {
      final assets = sendOnlyCardMatch.group(1)!;
      final net = sendOnlyCardMatch.group(2)!;
      final minDep = sendOnlyCardMatch.group(3)!;
      return currentLocale == 'fa_af'
          ? 'مهم: فقط $assets را در شبکه $net و حداقل $minDep دالر ارسال کنید. سایر توکن‌ها یا شبکه‌ها قابل بازیابی نیستند.'
          : 'مهم: یوازې $assets پر $net شبکه او لږ تر لږه $minDep ډالر واستوئ. نور توکنونه یا شبکې نه بیرته راګرځي او نه اضافه کیږي.';
    }
    return text;
  }

  /// Translate transaction/KYC/card status codes cleanly
  static String localizeStatus(String status) {
    if (currentLocale == 'en') return status;
    final key = status.trim().toUpperCase();
    final map = <String, SafiLang>{
      'COMPLETED': const SafiLang(fa: 'تکمیل شده', ps: 'بشپړ شوی'),
      'SUCCEEDED': const SafiLang(fa: 'موفق', ps: 'بریالی'),
      'SUCCESS': const SafiLang(fa: 'موفق', ps: 'بریالی'),
      'PENDING': const SafiLang(fa: 'در حال انتظار', ps: 'په تمه'),
      'PROCESSING': const SafiLang(fa: 'در حال پردازش', ps: 'په پروسس کې'),
      'FAILED': const SafiLang(fa: 'ناموفق', ps: 'ناکام'),
      'DECLINED': const SafiLang(fa: 'رد شده', ps: 'رد شوی'),
      'CANCELLED': const SafiLang(fa: 'لغو شده', ps: 'لغوه شوی'),
      'CANCELED': const SafiLang(fa: 'لغو شده', ps: 'لغوه شوی'),
      'SUBMITTED': const SafiLang(fa: 'ارسال شده', ps: 'سپارل شوی'),
      'NOT_SUBMITTED': const SafiLang(fa: 'ارسال نشده', ps: 'نه دی سپارل شوی'),
      'NOT SUBMITTED': const SafiLang(fa: 'ارسال نشده', ps: 'نه دی سپارل شوی'),
      'APPROVED': const SafiLang(fa: 'تأیید شده', ps: 'تایید شوی'),
      'VERIFIED': const SafiLang(fa: 'تأیید شده', ps: 'تایید شوی'),
      'UNVERIFIED': const SafiLang(fa: 'تأیید نشده', ps: 'نا تایید شوی'),
      'REJECTED': const SafiLang(fa: 'رد شده', ps: 'رد شوی'),
      'ACTIVE': const SafiLang(fa: 'فعال', ps: 'فعال'),
      'FROZEN': const SafiLang(fa: 'مسدود', ps: 'کنګل شوی'),
      'BLOCKED': const SafiLang(fa: 'مسدود شده', ps: 'بند شوی'),
      'UNDER REVIEW': const SafiLang(fa: 'در حال بررسی', ps: 'تر بیاکتنې لاندې'),
      'IN_REVIEW': const SafiLang(fa: 'در حال بررسی', ps: 'تر بیاکتنې لاندې'),
      'REQUESTED': const SafiLang(fa: 'درخواست شده', ps: 'غوښتل شوی'),
      'OPEN': const SafiLang(fa: 'باز', ps: 'خلاص'),
      'CLOSED': const SafiLang(fa: 'بسته', ps: 'تړل شوی'),
      'RESOLVED': const SafiLang(fa: 'حل شده', ps: 'حل شوی'),
      'ACCOUNT': const SafiLang(fa: 'حساب', ps: 'حساب'),
      'SECURITY': const SafiLang(fa: 'امنیت', ps: 'امنیت'),
      'VERIFICATION': const SafiLang(fa: 'احراز هویت', ps: 'د هویت تایید'),
      'DEPOSIT': const SafiLang(fa: 'واریز', ps: 'زیرمه'),
      'DEPOSITS': const SafiLang(fa: 'واریزها', ps: 'زیرمې'),
      'CRYPTO DEPOSIT': const SafiLang(fa: 'واریز رمزارز', ps: 'د کریپټو زیرمه'),
      'TRANSFER': const SafiLang(fa: 'انتقال', ps: 'لیږد'),
      'TRANSFERS': const SafiLang(fa: 'انتقال‌ها', ps: 'لیږدونه'),
      'CARD PURCHASE': const SafiLang(fa: 'خرید با کارت', ps: 'د کارت پیرود'),
      'CARD DEPOSIT': const SafiLang(fa: 'واریز به کارت', ps: 'کارت ته زیرمه'),
      'CARDS': const SafiLang(fa: 'کارت‌ها', ps: 'کارتونه'),
      'VISA DIRECT': const SafiLang(fa: 'ویزا دایرکت', ps: 'ویزا ډایرکټ'),
      'FEE': const SafiLang(fa: 'کارمزد', ps: 'فیس'),
    };
    final found = map[key];
    if (found != null) {
      return currentLocale == 'fa_af' ? found.fa : found.ps;
    }
    return tr(status);
  }

  static const Map<String, String> en = {
    'appName': 'SafiPay',
    'tagline': 'Your Money. Your World.',
    'welcomeSubtitle':
        'A simpler way to manage your digital payments and virtual Visa cards.',
    'getStarted': 'Get Started',
    'alreadyHaveAccount': 'I Already Have an Account',
    'home': 'Home',
    'cards': 'Cards',
    'contacts': 'Contacts',
    'activity': 'Activity',
    'profile': 'Profile',
    'totalBalance': 'Total Balance',
    'addFunds': 'Add Funds',
    'send': 'Send',
    'receive': 'Receive',
    'recentActivity': 'Recent Activity',
    'seeAll': 'See All',
    'verifyIdentity': 'Verify Your Identity',
    'mandatoryNotice': '60-Day Minimum Activity Policy',
    'appearance': 'Appearance',
    'themeLight': 'Light (Emerald)',
    'themeDark': 'Dark (Midnight Obsidian)',
    'themeSystem': 'System Default',
    'language': 'Language',
    'view': 'View',
  };

  static const Map<String, SafiLang> _keyed = {
    'appName': SafiLang(fa: 'صافی‌پی', ps: 'صافي پې'),
    'tagline': SafiLang(
      fa: 'پول شما. دنیای شما.',
      ps: 'ستاسو پیسې. ستاسو نړۍ.',
    ),
    'welcomeSubtitle': SafiLang(
      fa: 'روشی ساده‌تر و امن‌تر برای مدیریت پرداخت‌های دیجیتال و کارت‌های مجازی ویزا.',
      ps: 'د ډیجیټل تادیاتو او مجازي ویزا کارتونو د مدیریت لپاره اسانه او خوندي لار.',
    ),
    'getStarted': SafiLang(fa: 'شروع کنید', ps: 'پیل وکړئ'),
    'alreadyHaveAccount': SafiLang(
      fa: 'از قبل حساب کاربری دارم',
      ps: 'زه مخکې حساب لرم',
    ),
    'home': SafiLang(fa: 'خانه', ps: 'کور'),
    'cards': SafiLang(fa: 'کارت‌ها', ps: 'کارتونه'),
    'contacts': SafiLang(fa: 'مخاطبین', ps: 'اړیکې'),
    'activity': SafiLang(fa: 'فعالیت‌ها', ps: 'فعالیتونه'),
    'profile': SafiLang(fa: 'پروفایل', ps: 'پروفایل'),
    'totalBalance': SafiLang(fa: 'موجودی کل', ps: 'ټول بیلانس'),
    'addFunds': SafiLang(fa: 'افزایش موجودی', ps: 'پیسې اضافه کړئ'),
    'send': SafiLang(fa: 'ارسال', ps: 'استول'),
    'receive': SafiLang(fa: 'دریافت', ps: 'ترلاسه کول'),
    'recentActivity': SafiLang(fa: 'فعالیت‌های اخیر', ps: 'وروستي فعالیتونه'),
    'seeAll': SafiLang(fa: 'مشاهده همه', ps: 'ټول وګورئ'),
    'verifyIdentity': SafiLang(fa: 'تأیید هویت', ps: 'خپل هویت تایید کړئ'),
    'mandatoryNotice': SafiLang(
      fa: 'سیاست حداقل فعالیت ۶۰ روزه',
      ps: 'د ۶۰ ورځو لږ تر لږه فعالیت تګلاره',
    ),
    'appearance': SafiLang(fa: 'ظاهر برنامه', ps: 'د اپلیکیشن بڼه'),
    'themeLight': SafiLang(fa: 'حالت روشن (زمردی)', ps: 'روښانه بڼه (زمردي)'),
    'themeDark': SafiLang(
      fa: 'حالت تاریک (شب زمردی)',
      ps: 'تیاره بڼه (د شپې زمردي)',
    ),
    'themeSystem': SafiLang(fa: 'هماهنگ با سیستم', ps: 'د سیسټم مطابق'),
    'language': SafiLang(fa: 'زبان برنامه', ps: 'د اپلیکیشن ژبه'),
    'view': SafiLang(fa: 'مشاهده', ps: 'وګورئ'),
  };

  static final Map<String, SafiLang> _phrasesLower = {
    for (final e in _phrases.entries) e.key.toLowerCase(): e.value,
  };

  static const Map<String, SafiLang> _phrases = {
    // Brand & Navigation
    'SafiPay': SafiLang(fa: 'صافی‌پی', ps: 'صافي پې'),
    'Home': SafiLang(fa: 'خانه', ps: 'کور'),
    'Cards': SafiLang(fa: 'کارت‌ها', ps: 'کارتونه'),
    'Contacts': SafiLang(fa: 'مخاطبین', ps: 'اړیکې'),
    'Activity': SafiLang(fa: 'فعالیت‌ها', ps: 'فعالیتونه'),
    'Profile': SafiLang(fa: 'پروفایل', ps: 'پروفایل'),
    'Wallet Vault': SafiLang(fa: 'کیف پول', ps: 'بټوه'),
    'Add Funds': SafiLang(fa: 'افزایش موجودی', ps: 'پیسې اضافه کړئ'),
    'Send & Pay': SafiLang(fa: 'ارسال و پرداخت', ps: 'لیږل او تادیه'),
    'Receive & QR': SafiLang(fa: 'دریافت و کیوآر', ps: 'ترلاسه کول او QR'),
    'KYC Verification': SafiLang(fa: 'احراز هویت', ps: 'د هویت تایید'),
    'Support Desk': SafiLang(fa: 'پشتیبانی', ps: 'ملاتړ'),
    'Banking Modules': SafiLang(fa: 'خدمات بانکی', ps: 'بانکي خدمات'),
    'Workspace': SafiLang(fa: 'فضای کار', ps: 'کاري چاپېریال'),
    'Sign Out': SafiLang(fa: 'خروج از حساب', ps: 'وتل'),

    // Home Dashboard
    'USD Wallet Balance': SafiLang(fa: 'موجودی کیف پول دالری', ps: 'د ډالر بټوې بیلانس'),
    'Crypto Vault (Tatum)': SafiLang(fa: 'خزانه رمزارز', ps: 'د کریپټو خزانه'),
    'USD': SafiLang(fa: 'دالر', ps: 'ډالر'),
    'Crypto': SafiLang(fa: 'رمزارز', ps: 'کریپټو'),
    'Crypto Vault': SafiLang(fa: 'خزانه رمزارز', ps: 'د کریپټو خزانه'),
    'Dedicated Tatum Vault': SafiLang(fa: 'خزانه اختصاصی تیتوم', ps: 'د تیتوم ځانګړې خزانه'),
    'USDT (TRON)': SafiLang(fa: 'تتر (ترون)', ps: 'ټیتر (ټرون)'),
    'USDC (Polygon)': SafiLang(fa: 'یواس‌دی‌سی (پولیگان)', ps: 'یو ایس ډي سي (پولیګان)'),
    'Send': SafiLang(fa: 'ارسال', ps: 'استول'),
    'Receive': SafiLang(fa: 'دریافت', ps: 'ترلاسه کول'),
    'Recent Activity': SafiLang(fa: 'فعالیت‌های اخیر', ps: 'وروستي فعالیتونه'),
    'See All': SafiLang(fa: 'مشاهده همه', ps: 'ټول وګورئ'),
    'No Transactions Yet': SafiLang(fa: 'هنوز تراکنشی ثبت نشده است', ps: 'تر اوسه کومه راکړه ورکړه نشته'),
    'Fund your wallet or issue a virtual card to start transacting.': SafiLang(
      fa: 'برای شروع تراکنش‌ها، حساب خود را شارژ کنید یا یک کارت مجازی صادر نمایید.',
      ps: 'د راکړې ورکړې پیل کولو لپاره خپله بټوه ډکه کړئ یا مجازي کارت جوړ کړئ.',
    ),
    'Under review': SafiLang(fa: 'در حال بررسی', ps: 'تر بیاکتنې لاندې'),
    'Member': SafiLang(fa: 'کاربر گرامی', ps: 'دروند غړی'),
    'Tap to complete profile': SafiLang(fa: 'برای تکمیل پروفایل لمس کنید', ps: 'د پروفایل بشپړولو لپاره کلیک وکړئ'),
    'My Virtual Visa Cards': SafiLang(fa: 'کارت‌های مجازی ویزا', ps: 'زما مجازي ویزا کارتونه'),
    'Manage Cards': SafiLang(fa: 'مدیریت کارت‌ها', ps: 'د کارتونو مدیریت'),
    'Issue New Card': SafiLang(fa: 'صدور کارت جدید', ps: 'نوی کارت صادر کړئ'),
    'Verify Identity to Unlock Full Limits': SafiLang(
      fa: 'برای باز شدن تمام سقف‌ها هویت خود را تأیید کنید',
      ps: 'د بشپړ حد خلاصولو لپاره خپل هویت تایید کړئ',
    ),
    'Complete KYC': SafiLang(fa: 'تکمیل احراز هویت', ps: 'د هویت تایید بشپړ کړئ'),
    'Quick Actions': SafiLang(fa: 'دسترسی سریع', ps: 'چټک عملیات'),
    'Visa Direct': SafiLang(fa: 'ویزا دایرکت', ps: 'ویزا ډایرکټ'),
    'Withdraw': SafiLang(fa: 'برداشت', ps: 'ویستل'),
    'Scan QR': SafiLang(fa: 'اسکن کیوآر', ps: 'QR سکن کړئ'),
    'Good morning': SafiLang(fa: 'صبح بخیر', ps: 'سهار مو پخیر'),
    'Good afternoon': SafiLang(fa: 'عصر بخیر', ps: 'ماسپښین مو پخیر'),
    'Good evening': SafiLang(fa: 'شب بخیر', ps: 'ماښام مو پخیر'),

    // Transactions & Activity
    'All': SafiLang(fa: 'همه', ps: 'ټول'),
    'Deposits': SafiLang(fa: 'واریزها', ps: 'زیرمې'),
    'Transfers': SafiLang(fa: 'انتقال‌ها', ps: 'لیږدونه'),
    'Fees': SafiLang(fa: 'کارمزدها', ps: 'فیسونه'),
    'Search transactions...': SafiLang(fa: 'جستجوی تراکنش‌ها...', ps: 'راکړې ورکړې ولټوئ...'),
    'Transaction Details': SafiLang(fa: 'جزئیات تراکنش', ps: 'د راکړې ورکړې جزییات'),
    'Transaction Receipt': SafiLang(fa: 'رسید تراکنش', ps: 'د راکړې ورکړې رسید'),
    'Amount': SafiLang(fa: 'مبلغ', ps: 'اندازه'),
    'Status': SafiLang(fa: 'وضعیت', ps: 'حالت'),
    'Date & Time': SafiLang(fa: 'تاریخ و زمان', ps: 'نېټه او وخت'),
    'Reference ID': SafiLang(fa: 'شناسه مرجع', ps: 'د مرجع شمیره'),
    'Category': SafiLang(fa: 'دسته‌بندی', ps: 'کټګوري'),
    'Description': SafiLang(fa: 'توضیحات', ps: 'تشریح'),
    'Just now': SafiLang(fa: 'هم‌اکنون', ps: 'همدا اوس'),

    // Notifications
    'Notifications': SafiLang(fa: 'اعلان‌ها', ps: 'خبرتیاوې'),
    'All Caught Up': SafiLang(fa: 'همه اعلان‌ها خوانده شده‌اند', ps: 'ټولې خبرتیاوې لوستل شوي'),
    'Account alerts, card activity, and verification updates will appear here.': SafiLang(
      fa: 'هشدارهای حساب، فعالیت کارت‌ها و وضعیت احراز هویت در اینجا نمایش داده می‌شوند.',
      ps: 'د حساب خبرتیاوې، د کارت فعالیتونه او د هویت تایید معلومات دلته ښودل کیږي.',
    ),
    'Could not load notifications. Retry': SafiLang(
      fa: 'بارگذاری اعلان‌ها ناموفق بود. تلاش مجدد',
      ps: 'خبرتیاوې پورته نشوې. بیا هڅه وکړئ',
    ),
    'View': SafiLang(fa: 'مشاهده', ps: 'وګورئ'),
    'Mark as Read': SafiLang(fa: 'علامت به عنوان خوانده شده', ps: 'د لوستل شوي په توګه نښه کړئ'),

    // Profile, Appearance & Language Settings
    'ACCOUNT & SECURITY': SafiLang(fa: 'حساب و امنیت', ps: 'حساب او امنیت'),
    'PREFERENCES': SafiLang(fa: 'تنظیمات', ps: 'غوره توبونه'),
    'SUPPORT & COMPLIANCE': SafiLang(fa: 'پشتیبانی و قوانین', ps: 'ملاتړ او مقررات'),
    'Appearance & Theme': SafiLang(fa: 'ظاهر و تم برنامه', ps: 'بڼه او رنګ'),
    'Light (Emerald)': SafiLang(fa: 'روشن (زمردی)', ps: 'روښانه (زمردي)'),
    'Dark (Midnight Obsidian)': SafiLang(fa: 'حالت تاریک (شب زمردی)', ps: 'تیاره بڼه (د شپې زمردي)'),
    'Dark (Black & Gold)': SafiLang(fa: 'حالت تاریک (شب زمردی)', ps: 'تیاره بڼه (د شپې زمردي)'),
    'System Default': SafiLang(fa: 'هماهنگ با سیستم', ps: 'د سیسټم مطابق'),
    'Choose your preferred visual theme across SafiPay.': SafiLang(
      fa: 'تم مورد نظر خود را برای تمام بخش‌های صافی‌پی انتخاب کنید.',
      ps: 'د صافي پې لپاره خپله خوښه بڼه وټاکئ.',
    ),
    'Security Center': SafiLang(fa: 'مرکز امنیت', ps: 'د امنیت مرکز'),
    'PIN, Biometrics, Password & Email': SafiLang(
      fa: 'رمز عبور، بیومتریک، پین و ایمیل',
      ps: 'پین، بایومیټریک، پټنوم او بریښنالیک',
    ),
    'Language': SafiLang(fa: 'زبان برنامه', ps: 'د اپلیکیشن ژبه'),
    'Notification Settings': SafiLang(fa: 'تنظیمات اعلان‌ها', ps: 'د خبرتیاوو تنظیمات'),
    'Privacy Settings': SafiLang(fa: 'تنظیمات حریم خصوصی', ps: 'د محرمیت تنظیمات'),
    'Help Center & Support Tickets': SafiLang(fa: 'مرکز راهنما و تیکت‌های پشتیبانی', ps: 'د مرستې مرکز او ملاتړ ټکټونه'),
    'Legal Center & Fees': SafiLang(fa: 'مرکز حقوقی و کارمزدها', ps: 'قانوني مرکز او فیسونه'),
    'Terms, Privacy, Cardholder Terms & Risk': SafiLang(
      fa: 'شرایط استفاده، حریم خصوصی و قوانین کارت',
      ps: 'د کارونې شرایط، محرمیت او د کارت قوانین',
    ),
    'English (United States)': SafiLang(fa: 'انگلیسی (ایالات متحده)', ps: 'انګلیسي (متحده ایالات)'),
    'Dari (دری)': SafiLang(fa: 'دری (افغانستان)', ps: 'دري (افغانستان)'),
    'Pashto (پښتو)': SafiLang(fa: 'پشتو (افغانستان)', ps: 'پښتو (افغانستان)'),
    'Active application interface language': SafiLang(
      fa: 'زبان فعال رابط کاربری برنامه',
      ps: 'د اپلیکیشن فعاله ژبه',
    ),
    'Full RTL Dari interface across all screens': SafiLang(
      fa: 'رابط کاربری کامل دری (راست‌به‌چپ) در تمام صفحات',
      ps: 'په ټولو پاڼو کې بشپړه دري ژبه',
    ),
    'Full RTL Pashto interface across all screens': SafiLang(
      fa: 'رابط کاربری کامل پشتو (راست‌به‌چپ) در تمام صفحات',
      ps: 'په ټولو پاڼو کې بشپړه پښتو ژبه',
    ),

    // Auth & Onboarding
    'Get Started': SafiLang(fa: 'شروع کنید', ps: 'پیل وکړئ'),
    'I Already Have an Account': SafiLang(fa: 'از قبل حساب کاربری دارم', ps: 'زه مخکې حساب لرم'),
    'Welcome Back': SafiLang(fa: 'خوش آمدید', ps: 'بیا ښه راغلاست'),
    'Sign In': SafiLang(fa: 'ورود', ps: 'ننوتل'),
    'Create Account': SafiLang(fa: 'ایجاد حساب', ps: 'حساب جوړ کړئ'),
    'Email Address': SafiLang(fa: 'نشانی ایمیل', ps: 'بریښنالیک پته'),
    'Password': SafiLang(fa: 'رمز عبور', ps: 'پټنوم'),
    'Forgot Password?': SafiLang(fa: 'رمز عبور را فراموش کرده‌اید؟', ps: 'پټنوم مو هیر شوی؟'),
    'Continue': SafiLang(fa: 'ادامه', ps: 'دوام ورکړئ'),
    'Cancel': SafiLang(fa: 'لغو', ps: 'لغوه کول'),
    'Confirm': SafiLang(fa: 'تأیید', ps: 'تایید کول'),
    'Save': SafiLang(fa: 'ذخیره', ps: 'خوندي کول'),
    'Done': SafiLang(fa: 'انجام شد', ps: 'بشپړ شو'),
    'Close': SafiLang(fa: 'بستن', ps: 'تړل'),
    'Retry': SafiLang(fa: 'تلاش مجدد', ps: 'بیا هڅه وکړئ'),
    'Back': SafiLang(fa: 'بازگشت', ps: 'شاته'),
    'Next': SafiLang(fa: 'بعدی', ps: 'بل'),
    'Submit': SafiLang(fa: 'ارسال', ps: 'سپارل'),

    // Validation & Errors
    'Email address is required': SafiLang(fa: 'نشانی ایمیل الزامی است', ps: 'بریښنالیک پته اړینه ده'),
    'Enter a valid email address': SafiLang(fa: 'یک ایمیل معتبر وارد کنید', ps: 'یو معتبر بریښنالیک ولیکئ'),
    'Password is required': SafiLang(fa: 'رمز عبور الزامی است', ps: 'پټنوم اړین دی'),
    'Password must be at least 8 characters': SafiLang(
      fa: 'رمز عبور باید حداقل ۸ کاراکتر باشد',
      ps: 'پټنوم باید لږ تر لږه ۸ توري ولري',
    ),
    'Include at least one lowercase letter': SafiLang(
      fa: 'حداقل یک حرف کوچک انگلیسی وارد کنید',
      ps: 'لږ تر لږه یو کوچنی انګلیسي توری شامل کړئ',
    ),
    'Include at least one uppercase letter': SafiLang(
      fa: 'حداقل یک حرف بزرگ انگلیسی وارد کنید',
      ps: 'لږ تر لږه یو لوی انګلیسي توری شامل کړئ',
    ),
    'Include at least one digit': SafiLang(
      fa: 'حداقل یک عدد وارد کنید',
      ps: 'لږ تر لږه یوه شمیره شامل کړئ',
    ),
    'Include at least one special symbol (e.g. !@#\$%)': SafiLang(
      fa: 'حداقل یک علامت ویژه (مانند !@#\$%) وارد کنید',
      ps: 'لږ تر لږه یو ځانګړی سمبول (لکه !@#\$%) شامل کړئ',
    ),
    'Phone number is required': SafiLang(fa: 'شماره تماس الزامی است', ps: 'د تلیفون شمیره اړینه ده'),
    'Enter a valid phone number': SafiLang(fa: 'شماره تماس معتبر وارد کنید', ps: 'یوه معتبره د تلیفون شمیره ولیکئ'),
    'Enter a valid 16-digit Visa card number': SafiLang(
      fa: 'شماره ۱۶ رقمی کارت ویزای معتبر وارد کنید',
      ps: 'معتبره ۱۶ عددي ویزا کارت شمیره ولیکئ',
    ),

    // Cards
    'Virtual Visa Card': SafiLang(fa: 'کارت مجازی ویزا', ps: 'مجازي ویزا کارت'),
    'Freeze Card': SafiLang(fa: 'مسدود کردن کارت', ps: 'کارت کنګل کړئ'),
    'Unfreeze Card': SafiLang(fa: 'فعال‌سازی کارت', ps: 'کارت فعال کړئ'),
    'Card Details': SafiLang(fa: 'مشخصات کارت', ps: 'د کارت جزییات'),
    'Top Up Card': SafiLang(fa: 'شارژ کارت', ps: 'کارت ډک کړئ'),
    'Card Transactions': SafiLang(fa: 'تراکنش‌های کارت', ps: 'د کارت راکړې ورکړې'),
    'Show Details': SafiLang(fa: 'نمایش اطلاعات', ps: 'معلومات وښایاست'),
    'Hide Details': SafiLang(fa: 'پنهان کردن اطلاعات', ps: 'معلومات پټ کړئ'),

    // Exit Dialog
    'Exit SafiPay?': SafiLang(fa: 'خروج از صافی‌پی؟', ps: 'له صافي پې څخه وځئ؟'),
    'Are you sure you want to close the app?': SafiLang(
      fa: 'آیا مطمئن هستید که می‌خواهید برنامه را ببندید؟',
      ps: 'ایا ډاډه یاست چې غواړئ اپلیکیشن وتړئ؟',
    ),
    'Stay': SafiLang(fa: 'ماندن', ps: 'پاتې شئ'),
    'Exit': SafiLang(fa: 'خروج', ps: 'وتل'),
  };
}

extension SafiL10nContext on BuildContext {
  String t(String key, [Map<String, String>? args]) =>
      AppLocalizations.t(key, args);

  String tr(String englishText) => AppLocalizations.tr(englishText);

  bool get isRtl => AppLocalizations.isRtl;
}
