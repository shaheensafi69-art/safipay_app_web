// ==============================================================================
// SCREEN 28: HOME DASHBOARD (LIGHT EMERALD MINIMALIST BANKING)
// File: lib/features/home/presentation/home_screen.dart
// ==============================================================================

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../app/localization/app_localizations.dart';
import '../../../app/theme/app_theme.dart';
import '../../account_notices/account_notices.dart' show HomeAccountNotice;
import '../../../core/notifications/push_notification_service.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/models/models.dart';
import '../../../shared/services/app_providers.dart';
import '../../../shared/widgets/desktop_app_shell.dart';
import '../../../shared/widgets/merchant_logo_avatar.dart';
import '../../../shared/widgets/safipay_components.dart';
import '../../../shared/widgets/safipay_illustrations.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  bool _showCryptoBalance = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(PushNotificationService.instance.ensureRegistered());
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.safiColors;
    ref.watch(localeProvider);
    final profileAsync = ref.watch(userProfileProvider);
    final walletAsync = ref.watch(walletSummaryProvider);
    final stablecoinAsync = ref.watch(stablecoinWalletProvider);
    final cardsAsync = ref.watch(virtualCardsProvider);
    final txAsync = ref.watch(transactionsProvider);
    final flaggedKeys =
        ref.watch(restrictionTransactionKeysProvider).valueOrNull ?? <String>{};
    final notifAsync = ref.watch(notificationsProvider);
    final balanceVisible = ref.watch(balanceVisibleProvider);

    final profile = profileAsync.valueOrNull;
    final wallet = walletAsync.valueOrNull ?? const WalletSummary();
    final stablecoin = stablecoinAsync.valueOrNull;
    final cards = cardsAsync.valueOrNull ?? [];
    final transactions = txAsync.valueOrNull ?? [];
    final unreadNotifs =
        (notifAsync.valueOrNull ?? []).where((n) => !n.isRead).length;

    final firstName = profile?.firstName?.isNotEmpty == true
        ? profile!.firstName!
        : (profile?.fullName.isNotEmpty == true
            ? profile!.fullName.split(' ').first
            : context.tr('Member'));
    final displayName = (profile?.fullName.trim().isNotEmpty == true)
        ? profile!.fullName.trim()
        : firstName;
    final displayTag = (profile?.safipayTag.trim().isNotEmpty == true)
        ? '@${profile!.safipayTag.trim()}'
        : (profile?.email ?? context.tr('Tap to complete profile'));
    final kycStatus = profile?.kycStatus ?? 'UNVERIFIED';
    final isDesktop = isDesktopAppViewport(context);

    final ktapBalanceUsd = cards
        .where((card) => !card.isClosed)
        .fold<double>(0.0, (sum, card) => sum + card.cardBalanceUsd);
    final stableUsdt = double.tryParse(stablecoin?.usdt.availableBalance ?? '');
    final stableUsdc = double.tryParse(stablecoin?.usdc.availableBalance ?? '');
    final usdtBalance = (stableUsdt != null && stableUsdt > 0)
        ? stableUsdt
        : wallet.usdtAvailable;
    final usdcBalance = (stableUsdc != null && stableUsdc > 0)
        ? stableUsdc
        : wallet.usdcAvailable;
    final tatumCryptoTotal = usdtBalance + usdcBalance;
    final heroAmount = _showCryptoBalance
        ? tatumCryptoTotal
        : (cards.isNotEmpty ? ktapBalanceUsd : wallet.totalUsdValue);

    final heroBalanceCard = TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.96, end: 1.0),
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeOutBack,
      builder: (context, scale, child) => Transform.scale(
        scale: scale,
        child: child,
      ),
      child: SafiClayContainer(
        onTap: () => context.push('/wallet'),
        radius: 28,
        padding: const EdgeInsets.all(22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Row(
                    children: [
                      const SafiPayBrandMark(
                        size: 18,
                        showContainer: false,
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          _showCryptoBalance
                              ? context.tr('Crypto Vault (Tatum)')
                              : context.tr('USD Balance (KTAP)'),
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: c.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    color: c.secondarySurface,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _BalanceModePill(
                        label: context.tr('USD'),
                        selected: !_showCryptoBalance,
                        onTap: () =>
                            setState(() => _showCryptoBalance = false),
                      ),
                      _BalanceModePill(
                        label: context.tr('Crypto'),
                        selected: _showCryptoBalance,
                        onTap: () => setState(() => _showCryptoBalance = true),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: () {
                    ref.read(balanceVisibleProvider.notifier).state =
                        !balanceVisible;
                  },
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: c.secondarySurface,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      balanceVisible
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                      size: 18,
                      color: c.primaryContrast,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              child: Text(
                balanceVisible ? AppFormatters.usd(heroAmount) : '••••••',
                key: ValueKey(
                  '$balanceVisible-$_showCryptoBalance-$heroAmount',
                ),
                style: TextStyle(
                  fontSize: 36,
                  fontWeight: FontWeight.w800,
                  color: c.primaryContrast,
                  letterSpacing: -1.1,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
            const SizedBox(height: 16),
            if (!_showCryptoBalance)
              Row(
                children: [
                  Expanded(
                    child: _AssetMiniPill(
                      symbol: context.tr('KTAP Card Balance'),
                      amount: balanceVisible
                          ? AppFormatters.usd(ktapBalanceUsd)
                          : '••••',
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _AssetMiniPill(
                      symbol: context.tr('Crypto Vault (Tatum)'),
                      amount: balanceVisible
                          ? AppFormatters.usd(tatumCryptoTotal)
                          : '••••',
                    ),
                  ),
                ],
              )
            else
              Row(
                children: [
                  Expanded(
                    child: _AssetMiniPill(
                      symbol: context.tr('USDT (TRON)'),
                      amount: balanceVisible
                          ? usdtBalance.toStringAsFixed(2)
                          : '••••',
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _AssetMiniPill(
                      symbol: context.tr('USDC (Polygon)'),
                      amount: balanceVisible
                          ? usdcBalance.toStringAsFixed(2)
                          : '••••',
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );

    final quickActionsRow = Row(
      children: [
        Expanded(
          child: _QuickActionTile(
            icon: Icons.add_rounded,
            label: context.t('addFunds'),
            highlighted: true,
            onTap: () => context.push('/funding'),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _QuickActionTile(
            icon: Icons.north_east_rounded,
            label: context.t('send'),
            onTap: () => context.push('/transfers'),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _QuickActionTile(
            icon: Icons.south_west_rounded,
            label: context.t('receive'),
            onTap: () => context.push('/receive'),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _QuickActionTile(
            icon: Icons.credit_card_rounded,
            label: context.t('cards'),
            onTap: () => context.go('/cards'),
          ),
        ),
      ],
    );

    final cardShowcase = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          alignment: WrapAlignment.spaceBetween,
          children: [
            Text(
              context.tr('Virtual Visa Card'),
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: c.textPrimary,
              ),
            ),
            TextButton(
              onPressed: () => context.go('/cards'),
              child: Text(
                cards.isEmpty
                    ? context.tr('Issue New Card')
                    : context.tr('Manage Cards'),
                style: TextStyle(
                  color: c.primary,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (cards.isNotEmpty)
          SafiFloatingMotion(
            distance: 4,
            child: SafiVisaCardWidget(
              card: cards.first,
              cardholderName: displayName,
              onTap: () => context.go('/cards'),
            ),
          )
        else
          SafiClayContainer(
            radius: 24,
            onTap: () => context.push('/cards/order'),
            padding: const EdgeInsets.all(18),
            child: Row(
              children: [
                Container(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: c.isDark
                          ? const [Color(0xFF34E0BE), Color(0xFF1CC8A4)]
                          : [AppColors.primary, AppColors.primary],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: c.isDark
                        ? AppShadows.darkPrimaryButton
                        : AppShadows.clayPrimaryButton,
                  ),
                  child: Icon(
                    Icons.add_card_rounded,
                    color: c.onPrimary,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        context.tr('Virtual Visa Card'),
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                          color: c.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        context.tr('Issue New Card'),
                        style: TextStyle(
                          fontSize: 12,
                          color: c.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(AppLocalizations.chevronForward(context), color: c.textMuted),
              ],
            ),
          ),
      ],
    );

    final activityFeed = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          alignment: WrapAlignment.spaceBetween,
          children: [
            Text(
              context.t('recentActivity'),
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: c.textPrimary,
              ),
            ),
            TextButton(
              onPressed: () => context.go('/activity'),
              child: Text(
                context.t('seeAll'),
                style: TextStyle(
                  color: c.primary,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (txAsync.isLoading)
          Padding(
            padding: const EdgeInsets.all(24),
            child: Center(
                child: CircularProgressIndicator(color: c.primary)),
          )
        else if (transactions.isEmpty)
          SafiClayContainer(
            radius: 26,
            padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 20),
            child: Column(
              children: [
                const SafiIllustration(
                  type: SafiIllustrationType.emptyTransactions,
                  size: 96,
                ),
                const SizedBox(height: 12),
                Text(
                  context.tr('No Transactions Yet'),
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                    color: c.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  context.tr(
                      'Fund your wallet or issue a virtual card to start transacting.'),
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, color: c.textSecondary),
                ),
              ],
            ),
          )
        else
          SafiClayContainer(
            radius: 24,
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: [
                for (var i = 0; i < transactions.take(5).length; i++) ...[
                  if (i > 0)
                    Divider(
                      height: 1,
                      thickness: 1,
                      indent: 72,
                      endIndent: 16,
                      color: c.divider,
                    ),
                  _ActivityRow(
                    tx: transactions[i],
                    flagged: flaggedKeys.contains(transactions[i].reviewKey),
                  ),
                ],
              ],
            ),
          ),
      ],
    );

    return Scaffold(
      backgroundColor: c.background,
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          color: c.primary,
          onRefresh: () async => refreshAllFinancialData(ref),
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(
              isDesktop ? 28 : 20,
              isDesktop ? 22 : 14,
              isDesktop ? 28 : 20,
              isDesktop ? 36 : 120,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // --------------------------------------------------------------
                // TOP BAR: Claymorphic User Profile Card + Notifications
                // --------------------------------------------------------------
                if (!isDesktop)
                  Row(
                    children: [
                      Expanded(
                        child: SafiClayContainer(
                          radius: 24,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          onTap: () => context.go('/profile'),
                          child: Row(
                            children: [
                              _HomeProfileAvatar(
                                imageUrl: profile?.imageUrl,
                                initials: displayName.isNotEmpty
                                    ? displayName[0].toUpperCase()
                                    : 'S',
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    if (profileAsync.isLoading &&
                                        profile == null)
                                      Text(
                                        context.tr('Loading profile...'),
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w700,
                                          color: c.textSecondary,
                                        ),
                                      )
                                    else
                                      Text(
                                        displayName,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w800,
                                          color: c.textPrimary,
                                        ),
                                      ),
                                    const SizedBox(height: 3),
                                    Row(
                                      children: [
                                        Flexible(
                                          child: Text(
                                            displayTag,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w700,
                                              color: c.primary,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        Flexible(
                                            child: FittedBox(
                                                fit: BoxFit.scaleDown,
                                                child: SafiStatusBadge.fromStatus(
                                                    kycStatus))),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              Icon(
                                Icons.chevron_right_rounded,
                                size: 18,
                                color: c.textMuted,
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Stack(
                        children: [
                          SafiClayContainer(
                            radius: 20,
                            padding: const EdgeInsets.all(14),
                            onTap: () => context.push('/notifications'),
                            child: Icon(
                              Icons.notifications_none_rounded,
                              color: c.primaryContrast,
                              size: 22,
                            ),
                          ),
                          if (unreadNotifs > 0)
                            PositionedDirectional(
                              end: 10,
                              top: 10,
                              child: Container(
                                width: 10,
                                height: 10,
                                decoration: BoxDecoration(
                                  color: c.error,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: c.surface,
                                    width: 1.5,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                const HomeAccountNotice(),
                if (profileAsync.hasError && profile == null) ...[
                  const SizedBox(height: 10),
                  SafiClayContainer(
                    radius: 18,
                    color: c.warningSoft,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    onTap: () => ref.invalidate(userProfileProvider),
                    child: Row(
                      children: [
                        Icon(Icons.refresh_rounded,
                            size: 18, color: c.warning),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            context.tr(
                                'Could not sync profile from server. Tap to retry.'),
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: c.textPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                if (!isDesktop) const SizedBox(height: 18),

                // --------------------------------------------------------------
                // KYC VERIFICATION BANNER (IF NOT YET APPROVED)
                // --------------------------------------------------------------
                if (kycStatus != 'APPROVED') ...[
                  SafiClayContainer(
                    onTap: () {
                      if (kycStatus == 'PENDING') {
                        context.push('/kyc/pending');
                      } else if (kycStatus == 'REJECTED') {
                        context.push('/kyc/rejected');
                      } else {
                        context.push('/kyc/introduction');
                      }
                    },
                    color: kycStatus == 'REJECTED'
                        ? c.errorSoft
                        : c.softBlueSurface,
                    radius: 22,
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        Icon(
                          kycStatus == 'PENDING'
                              ? Icons.hourglass_top_rounded
                              : (kycStatus == 'REJECTED'
                                  ? Icons.error_outline_rounded
                                  : Icons.verified_user_outlined),
                          color: kycStatus == 'REJECTED' ? c.error : c.info,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                kycStatus == 'PENDING'
                                    ? context.tr('Verification Under Review')
                                    : (kycStatus == 'REJECTED'
                                        ? context.tr(
                                            'Verification Action Required')
                                        : context.t('verifyIdentity')),
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                  color: c.textPrimary,
                                ),
                              ),
                              Text(
                                kycStatus == 'PENDING'
                                    ? context.tr(
                                        'Tap to view your submission status.')
                                    : context.tr(
                                        'Complete KYC to unlock virtual Visa cards & transfers.'),
                                style: TextStyle(
                                  fontSize: 12,
                                  color: c.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Icon(AppLocalizations.chevronForward(context), color: c.textMuted),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                ],

                if (isDesktop)
                  DesktopResponsiveColumns(
                    primaryFlex: 7,
                    secondaryFlex: 5,
                    columnGap: 24,
                    primary: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        heroBalanceCard,
                        const SizedBox(height: 18),
                        quickActionsRow,
                        const SizedBox(height: 24),
                        activityFeed,
                      ],
                    ),
                    secondary: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        cardShowcase,
                        const SizedBox(height: 20),
                        SafiClayContainer(
                          radius: 24,
                          padding: const EdgeInsets.all(18),
                          onTap: () => context.push('/wallet'),
                          child: Row(
                            children: [
                              Container(
                                width: 44,
                                height: 44,
                                decoration: BoxDecoration(
                                  color: c.secondarySurface,
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Icon(
                                  Icons.account_balance_wallet_rounded,
                                  color: c.primary,
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      context.tr('Dedicated Tatum Vault'),
                                      style: TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 14,
                                        color: c.textPrimary,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '${context.tr('USDT (TRON)')} & ${context.tr('USDC (Polygon)')}',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: c.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Icon(
                                Icons.chevron_right_rounded,
                                color: c.textMuted,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  )
                else ...[
                  heroBalanceCard,
                  const SizedBox(height: 18),
                  quickActionsRow,
                  const SizedBox(height: 24),
                  cardShowcase,
                  const SizedBox(height: 22),
                  _DigitalServicesPosterBanner(
                    isDark: c.isDark,
                    onOpenTopUp: () => context.push('/topup'),
                    onOpenEsim: () => context.push('/esim'),
                    onOpenGiftCards: () => context.push('/gift-cards'),
                  ),
                  const SizedBox(height: 24),
                  activityFeed,
                ],
                const SizedBox(height: 16),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DigitalServicesPosterBanner extends StatefulWidget {
  final bool isDark;
  final VoidCallback onOpenTopUp;
  final VoidCallback onOpenEsim;
  final VoidCallback onOpenGiftCards;

  const _DigitalServicesPosterBanner({
    required this.isDark,
    required this.onOpenTopUp,
    required this.onOpenEsim,
    required this.onOpenGiftCards,
  });

  @override
  State<_DigitalServicesPosterBanner> createState() =>
      _DigitalServicesPosterBannerState();
}

class _DigitalServicesPosterBannerState
    extends State<_DigitalServicesPosterBanner> {
  static const _slides = <String>[
    'assets/images/1.webp',
    'assets/images/2.webp',
    'assets/images/3.webp',
    'assets/images/4.webp',
  ];

  late final PageController _pageController;
  Timer? _autoPlayTimer;
  int _currentIndex = 0;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
    _autoPlayTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (!mounted || !_pageController.hasClients) return;
      final next = (_currentIndex + 1) % _slides.length;
      _pageController.animateToPage(
        next,
        duration: const Duration(milliseconds: 550),
        curve: Curves.easeInOutCubic,
      );
    });
  }

  @override
  void dispose() {
    _autoPlayTimer?.cancel();
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.safiColors;
    final isDark = widget.isDark;
    final accent = isDark ? const Color(0xFFE8C168) : c.primary;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Box 1: Standalone 3:1 Image Carousel Box (1.webp -> 4.webp every 5s, zero text/buttons over image)
        Container(
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: isDark
                  ? const Color(0xFFE8C168).withValues(alpha: 0.28)
                  : c.border.withValues(alpha: 0.75),
              width: 1.1,
            ),
            boxShadow: [
              BoxShadow(
                color:
                    (isDark ? const Color(0xFFE8C168) : const Color(0xFF173C37))
                        .withValues(alpha: 0.14),
                blurRadius: 20,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(22),
            child: AspectRatio(
              aspectRatio: 3 / 1,
              child: PageView.builder(
                controller: _pageController,
                itemCount: _slides.length,
                onPageChanged: (idx) {
                  if (mounted) setState(() => _currentIndex = idx);
                },
                itemBuilder: (_, idx) => Image.asset(
                  _slides[idx],
                  fit: BoxFit.cover,
                  width: double.infinity,
                  errorBuilder: (_, __, ___) => Container(
                    color: c.secondarySurface,
                    alignment: Alignment.center,
                    child: Icon(Icons.image_outlined, color: c.textMuted),
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(_slides.length, (idx) {
            final active = idx == _currentIndex;
            return AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              margin: const EdgeInsets.symmetric(horizontal: 3),
              width: active ? 18 : 6,
              height: 5,
              decoration: BoxDecoration(
                color: active ? accent : c.textMuted.withValues(alpha: 0.3),
                borderRadius: BorderRadius.circular(999),
              ),
            );
          }),
        ),
        const SizedBox(height: 10),
        // Box 2: Separate Standalone Service Buttons (Top-Up, eSIM, Gift Cards)
        Row(
          children: [
            Expanded(
              child: _PosterServiceTile(
                icon: Icons.phone_android_rounded,
                label: context.tr('Top-Up'),
                accent: accent,
                onTap: widget.onOpenTopUp,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _PosterServiceTile(
                icon: Icons.sim_card_rounded,
                label: context.tr('eSIM'),
                accent: accent,
                onTap: widget.onOpenEsim,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _PosterServiceTile(
                icon: Icons.card_giftcard_rounded,
                label: context.tr('Gift Cards'),
                accent: accent,
                onTap: widget.onOpenGiftCards,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _PosterServiceTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color accent;
  final VoidCallback onTap;

  const _PosterServiceTile({
    required this.icon,
    required this.label,
    required this.accent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.safiColors;
    return SafiClayContainer(
      radius: 18,
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: c.isDark ? 0.16 : 0.10),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: accent, size: 20),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: c.textPrimary,
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class _HomeProfileAvatar extends StatelessWidget {
  final String? imageUrl;
  final String initials;

  const _HomeProfileAvatar({required this.imageUrl, required this.initials});

  @override
  Widget build(BuildContext context) {
    final hasImage = imageUrl != null && imageUrl!.trim().isNotEmpty;
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        gradient: AppColors.primaryGradient,
        shape: BoxShape.circle,
        border: Border.all(
          color: AppColors.isDark
              ? AppColors.darkAccentBright.withValues(alpha: 0.55)
              : Colors.white,
          width: 2,
        ),
        boxShadow: AppShadows.clayPrimaryButton,
      ),
      child: ClipOval(
        child: hasImage
            ? Image.network(
                imageUrl!,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Center(
                  child: Text(
                    initials,
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: AppColors.onPrimary,
                      fontSize: 16,
                    ),
                  ),
                ),
              )
            : Center(
                child: Text(
                  initials,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: AppColors.onPrimary,
                    fontSize: 16,
                  ),
                ),
              ),
      ),
    );
  }
}

class _AssetMiniPill extends StatelessWidget {
  final String symbol;
  final String amount;

  const _AssetMiniPill({required this.symbol, required this.amount});

  @override
  Widget build(BuildContext context) {
    final c = context.safiColors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: c.secondarySurface.withValues(alpha: c.isDark ? 0.65 : 0.8),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            symbol,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: c.textMuted,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            amount,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: c.textPrimary,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickActionTile extends StatefulWidget {
  final IconData icon;
  final String label;
  final bool highlighted;
  final VoidCallback onTap;

  const _QuickActionTile({
    required this.icon,
    required this.label,
    this.highlighted = false,
    required this.onTap,
  });

  @override
  State<_QuickActionTile> createState() => _QuickActionTileState();
}

class _QuickActionTileState extends State<_QuickActionTile> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final c = context.safiColors;
    return GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) {
        setState(() => _pressed = false);
        widget.onTap();
      },
      onTapCancel: () => setState(() => _pressed = false),
      child: AnimatedScale(
        scale: _pressed ? 0.94 : 1.0,
        duration: const Duration(milliseconds: 110),
        curve: Curves.easeOut,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(
            gradient: widget.highlighted
                ? LinearGradient(
                    colors: c.isDark
                        ? const [Color(0xFF34E0BE), Color(0xFF1CC8A4)]
                        : [AppColors.primary, AppColors.primaryDark],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  )
                : LinearGradient(
                    colors: c.isDark
                        ? const [Color(0xFF17202B), Color(0xFF10161E)]
                        : [Color(0xFFFFFFFF), AppColors.secondarySurface],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: widget.highlighted
                  ? (c.isDark
                      ? AppColors.darkAccentBright.withValues(alpha: 0.45)
                      : Colors.white.withValues(alpha: 0.25))
                  : (c.isDark
                      ? c.border
                      : Colors.white.withValues(alpha: 0.95)),
              width: 1.2,
            ),
            boxShadow: widget.highlighted
                ? (c.isDark
                    ? AppShadows.darkPrimaryButton
                    : AppShadows.clayPrimaryButton)
                : (c.isDark
                    ? AppShadows.darkClaySurface
                    : AppShadows.claySurface),
          ),
          child: Column(
            children: [
              Icon(
                widget.icon,
                color: widget.highlighted
                    ? (c.isDark
                        ? AppColors.darkTextOnAccent
                        : AppColors.limeHighlight)
                    : c.primary,
                size: 22,
              ),
              const SizedBox(height: 6),
              Text(
                widget.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: widget.highlighted ? c.onPrimary : c.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ActivityRow extends StatelessWidget {
  final TransactionModel tx;
  final bool flagged;

  const _ActivityRow({required this.tx, required this.flagged});

  @override
  Widget build(BuildContext context) {
    final c = context.safiColors;
    final isSystem = MerchantLogoAvatar.isSystemTransaction(
      title: tx.title,
      category: tx.category,
    );
    final upperStatus = tx.status.toUpperCase();
    final isDeclined = upperStatus == 'DECLINED' || upperStatus == 'FAILED';
    final statusLabel = flagged
        ? context.tr('Under review')
        : AppLocalizations.localizeStatus(tx.status);

    return Material(
      color: flagged ? c.errorSoft.withValues(alpha: 0.65) : Colors.transparent,
      child: InkWell(
        onTap: () => context.go('/activity', extra: tx),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
          child: Row(
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  MerchantLogoAvatar(
                    merchantName: tx.title,
                    size: 44,
                    radius: 13,
                    isSystem: isSystem,
                  ),
                  PositionedDirectional(
                    bottom: -2,
                    end: -2,
                    child: Container(
                      width: 17,
                      height: 17,
                      decoration: BoxDecoration(
                        color: isDeclined
                            ? c.error
                            : tx.isCredit
                                ? c.success
                                : c.secondarySurface,
                        shape: BoxShape.circle,
                        border: Border.all(color: c.surface, width: 1.6),
                      ),
                      child: Icon(
                        isDeclined
                            ? Icons.close_rounded
                            : tx.isCredit
                                ? Icons.south_west_rounded
                                : Icons.north_east_rounded,
                        size: 9.5,
                        color: isDeclined || tx.isCredit
                            ? Colors.white
                            : c.primaryContrast,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppLocalizations.localizeSystemMessage(tx.title),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                        color: c.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            AppFormatters.dateOnly(tx.createdAt),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11.5,
                              color: c.textSecondary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: flagged
                                ? c.errorSoft
                                : c.secondarySurface,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            statusLabel,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: flagged ? c.error : c.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Text(
                '${tx.isCredit ? '+' : '-'}${AppFormatters.usd(tx.amountUsd)}',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 14,
                  color: isDeclined
                      ? c.error
                      : tx.isCredit
                          ? c.success
                          : c.textPrimary,
                  decoration: isDeclined ? TextDecoration.lineThrough : null,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(width: 4),
              Icon(
                AppLocalizations.chevronForward(context),
                size: 16,
                color: c.textMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BalanceModePill extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _BalanceModePill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.safiColors;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
        decoration: BoxDecoration(
          color: selected ? c.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(11),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w800,
            color: selected ? c.onPrimary : c.textSecondary,
          ),
        ),
      ),
    );
  }
}
