// ==============================================================================
// SCREEN 28: HOME DASHBOARD (LIGHT EMERALD MINIMALIST BANKING)
// File: lib/features/home/presentation/home_screen.dart
// ==============================================================================

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/models/models.dart';
import '../../../shared/services/app_providers.dart';
import '../../../shared/widgets/desktop_app_shell.dart';
import '../../../shared/widgets/safipay_components.dart';
import '../../../shared/widgets/safipay_illustrations.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profileAsync = ref.watch(userProfileProvider);
    final walletAsync = ref.watch(walletSummaryProvider);
    final cardsAsync = ref.watch(virtualCardsProvider);
    final txAsync = ref.watch(transactionsProvider);
    final notifAsync = ref.watch(notificationsProvider);
    final balanceVisible = ref.watch(balanceVisibleProvider);

    final profile = profileAsync.valueOrNull;
    final wallet = walletAsync.valueOrNull ?? const WalletSummary();
    final cards = cardsAsync.valueOrNull ?? [];
    final transactions = txAsync.valueOrNull ?? [];
    final unreadNotifs = (notifAsync.valueOrNull ?? [])
        .where((n) => !n.isRead)
        .length;

    final firstName = profile?.firstName?.isNotEmpty == true
        ? profile!.firstName!
        : (profile?.fullName.isNotEmpty == true
            ? profile!.fullName.split(' ').first
            : 'Member');
    final displayName = (profile?.fullName.trim().isNotEmpty == true)
        ? profile!.fullName.trim()
        : firstName;
    final displayTag = (profile?.safipayTag.trim().isNotEmpty == true)
        ? '@${profile!.safipayTag.trim()}'
        : (profile?.email ?? 'Tap to complete profile');
    final kycStatus = profile?.kycStatus ?? 'UNVERIFIED';
    final isDesktop = isDesktopAppViewport(context);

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
                const Row(
                  children: [
                    SafiPayBrandMark(
                      size: 18,
                      showContainer: false,
                    ),
                    SizedBox(width: 8),
                    Text(
                      'Total Balance (USD)',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
                GestureDetector(
                  onTap: () {
                    ref.read(balanceVisibleProvider.notifier).state =
                        !balanceVisible;
                  },
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppColors.secondarySurface,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      balanceVisible
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                      size: 18,
                      color: AppColors.primaryDark,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              child: Text(
                balanceVisible
                    ? AppFormatters.usd(wallet.totalUsdValue)
                    : '••••••',
                key: ValueKey(
                  '$balanceVisible-${wallet.totalUsdValue}',
                ),
                style: const TextStyle(
                  fontSize: 36,
                  fontWeight: FontWeight.w800,
                  color: AppColors.primaryDark,
                  letterSpacing: -1.1,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _AssetMiniPill(
                    symbol: 'USD',
                    amount: balanceVisible
                        ? AppFormatters.usd(wallet.usdAvailable)
                        : '••••',
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _AssetMiniPill(
                    symbol: 'USDT',
                    amount: balanceVisible
                        ? wallet.usdtAvailable.toStringAsFixed(2)
                        : '••••',
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _AssetMiniPill(
                    symbol: 'USDC',
                    amount: balanceVisible
                        ? wallet.usdcAvailable.toStringAsFixed(2)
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
            label: 'Add Funds',
            highlighted: true,
            onTap: () => context.push('/funding'),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _QuickActionTile(
            icon: Icons.north_east_rounded,
            label: 'Send',
            onTap: () => context.push('/transfers'),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _QuickActionTile(
            icon: Icons.south_west_rounded,
            label: 'Receive',
            onTap: () => context.push('/receive'),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _QuickActionTile(
            icon: Icons.credit_card_rounded,
            label: 'Cards',
            onTap: () => context.go('/cards'),
          ),
        ),
      ],
    );

    final cardShowcase = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'Virtual Visa Card',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
              ),
            ),
            TextButton(
              onPressed: () => context.go('/cards'),
              child: Text(
                cards.isEmpty ? 'Issue Card' : 'View Card',
                style: const TextStyle(
                  color: AppColors.primary,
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
                    gradient: const LinearGradient(
                      colors: [Color(0xFF2EA08A), Color(0xFF1F7565)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: AppShadows.clayPrimaryButton,
                  ),
                  child: const Icon(
                    Icons.add_card_rounded,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(width: 14),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Get Your Virtual Visa Card',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      SizedBox(height: 3),
                      Text(
                        'Instant online payments • \$8.00 issuance fee',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right_rounded, color: AppColors.textMuted),
              ],
            ),
          ),
      ],
    );

    final activityFeed = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'Recent Activity',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
              ),
            ),
            TextButton(
              onPressed: () => context.go('/activity'),
              child: const Text(
                'See All',
                style: TextStyle(
                  color: AppColors.primary,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (txAsync.isLoading)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator(color: AppColors.primary)),
          )
        else if (transactions.isEmpty)
          SafiClayContainer(
            radius: 26,
            padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 20),
            child: const Column(
              children: [
                SafiIllustration(
                  type: SafiIllustrationType.emptyTransactions,
                  size: 96,
                ),
                SizedBox(height: 12),
                Text(
                  'No Transactions Yet',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                ),
                SizedBox(height: 4),
                Text(
                  'Fund your wallet or issue a virtual card to start transacting.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                ),
              ],
            ),
          )
        else
          SafiClayContainer(
            radius: 24,
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (var i = 0; i < transactions.take(5).length; i++) ...[
                  if (i > 0) const Divider(),
                  _ActivityRow(tx: transactions[i]),
                ],
              ],
            ),
          ),
      ],
    );

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          color: AppColors.primary,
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
                                    if (profileAsync.isLoading && profile == null)
                                      const Text(
                                        'Loading profile...',
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.textSecondary,
                                        ),
                                      )
                                    else
                                      Text(
                                        displayName,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w800,
                                          color: AppColors.textPrimary,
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
                                            style: const TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w700,
                                              color: AppColors.primary,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        SafiStatusBadge.fromStatus(kycStatus),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              const Icon(
                                Icons.chevron_right_rounded,
                                size: 18,
                                color: AppColors.textMuted,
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
                            child: const Icon(
                              Icons.notifications_none_rounded,
                              color: AppColors.primaryDark,
                              size: 22,
                            ),
                          ),
                          if (unreadNotifs > 0)
                            Positioned(
                              right: 10,
                              top: 10,
                              child: Container(
                                width: 10,
                                height: 10,
                                decoration: BoxDecoration(
                                  color: AppColors.error,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: Colors.white,
                                    width: 1.5,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                if (profileAsync.hasError && profile == null) ...[
                  const SizedBox(height: 10),
                  SafiClayContainer(
                    radius: 18,
                    color: AppColors.warningSoft,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    onTap: () => ref.invalidate(userProfileProvider),
                    child: const Row(
                      children: [
                        Icon(Icons.refresh_rounded,
                            size: 18, color: AppColors.warning),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Could not sync profile from server. Tap to retry.',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textPrimary,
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
                        ? AppColors.errorSoft
                        : AppColors.softBlueSurface,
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
                          color: kycStatus == 'REJECTED'
                              ? AppColors.error
                              : AppColors.info,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                kycStatus == 'PENDING'
                                    ? 'Verification Under Review'
                                    : (kycStatus == 'REJECTED'
                                        ? 'Verification Action Required'
                                        : 'Verify Your Identity'),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              Text(
                                kycStatus == 'PENDING'
                                    ? 'Tap to view your submission status.'
                                    : 'Complete KYC to unlock virtual Visa cards & transfers.',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Icon(Icons.chevron_right_rounded, color: AppColors.textMuted),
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
                                  color: AppColors.secondarySurface,
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: const Icon(
                                  Icons.account_balance_wallet_rounded,
                                  color: AppColors.primary,
                                ),
                              ),
                              const SizedBox(width: 14),
                              const Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Dedicated Tatum Vault',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 14,
                                        color: AppColors.textPrimary,
                                      ),
                                    ),
                                    SizedBox(height: 2),
                                    Text(
                                      'USDT (TRON) & USDC (Polygon) permanent addresses',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const Icon(
                                Icons.chevron_right_rounded,
                                color: AppColors.textMuted,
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
        gradient: const LinearGradient(
          colors: [Color(0xFF2EA08A), Color(0xFF1F7565)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 2),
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
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                      fontSize: 16,
                    ),
                  ),
                ),
              )
            : Center(
                child: Text(
                  initials,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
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
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            symbol,
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: AppColors.textMuted,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            amount,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
              fontFeatures: [FontFeature.tabularFigures()],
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
                ? const LinearGradient(
                    colors: [Color(0xFF2EA08A), Color(0xFF173C37)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  )
                : const LinearGradient(
                    colors: [Color(0xFFFFFFFF), Color(0xFFF0F5F3)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: widget.highlighted
                  ? Colors.white.withValues(alpha: 0.25)
                  : Colors.white.withValues(alpha: 0.95),
              width: 1.5,
            ),
            boxShadow: widget.highlighted
                ? AppShadows.clayPrimaryButton
                : AppShadows.claySurface,
          ),
          child: Column(
            children: [
              Icon(
                widget.icon,
                color: widget.highlighted
                    ? AppColors.limeHighlight
                    : AppColors.primary,
                size: 22,
              ),
              const SizedBox(height: 6),
              Text(
                widget.label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: widget.highlighted
                      ? AppColors.white
                      : AppColors.textPrimary,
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

  const _ActivityRow({required this.tx});

  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: () => context.push('/transactions', extra: tx),
      leading: Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          color: tx.isCredit ? AppColors.successSoft : AppColors.secondarySurface,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(
          tx.isCredit ? Icons.arrow_downward_rounded : Icons.shopping_bag_outlined,
          size: 20,
          color: tx.isCredit ? AppColors.success : AppColors.primaryDark,
        ),
      ),
      title: Text(
        tx.title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
      ),
      subtitle: Text(
        '${AppFormatters.dateOnly(tx.createdAt)} • ${tx.status}',
        style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
      ),
      trailing: Text(
        '${tx.isCredit ? '+' : '-'}${AppFormatters.usd(tx.amountUsd)}',
        style: TextStyle(
          fontWeight: FontWeight.w800,
          fontSize: 14,
          color: tx.isCredit ? AppColors.success : AppColors.textPrimary,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}
