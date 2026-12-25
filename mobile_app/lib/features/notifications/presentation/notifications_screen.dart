// ==============================================================================
// SECTION 13: NOTIFICATIONS CENTER
// File: lib/features/notifications/presentation/notifications_screen.dart
// ==============================================================================

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../app/localization/app_localizations.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/api/supabase_service.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/services/app_providers.dart';
import '../../../shared/models/models.dart';
import '../../../core/routing/notification_routes.dart';
import '../../../shared/widgets/merchant_logo_avatar.dart';
import '../../../shared/widgets/safipay_components.dart';
import '../../../shared/widgets/safipay_illustrations.dart';

import '../../../shared/widgets/app_back_navigation_scope.dart';

bool _isSystemNotice(NotificationItemModel n) {
  final cat = n.category.toUpperCase();
  if (cat == 'SECURITY' ||
      cat == 'VERIFICATION' ||
      cat == 'ACCOUNT' ||
      cat == 'IMPORTANT_NOTICES' ||
      cat == 'TRANSFERS' ||
      cat == 'DEPOSITS' ||
      cat == 'CRYPTO_DEPOSIT' ||
      cat == 'SYSTEM' ||
      cat == 'SUPPORT') {
    return true;
  }
  final text = '${n.title} ${n.description}'.toLowerCase();
  final domain = MerchantLogoAvatar.resolveDomain(text);
  if (domain != null &&
      !text.contains('safipay') &&
      !text.contains('stripe') &&
      !text.contains('tatum')) {
    return false;
  }
  return true;
}

class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  String _categoryLabel(String cat) {
    final cleaned = cat.replaceAll('_', ' ').trim();
    return AppLocalizations.localizeStatus(
        cleaned.isEmpty ? 'ACCOUNT' : cleaned.toUpperCase());
  }

  Color _categoryAccent(String cat, SafiColorPalette c) {
    switch (cat) {
      case 'SECURITY':
        return c.error;
      case 'VERIFICATION':
        return c.info;
      case 'DEPOSITS':
      case 'CRYPTO_DEPOSIT':
        return c.success;
      default:
        return c.primaryContrast;
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.safiColors;
    ref.watch(localeProvider);
    final notifAsync = ref.watch(notificationsProvider);
    final items = notifAsync.valueOrNull ?? [];
    final unreadCount = items.where((n) => !n.isRead).length;

    return Scaffold(
      backgroundColor: c.background,
      appBar: AppBar(leading: const SafiBackButton(), 
        backgroundColor: c.background,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        title: Text(
          context.tr('Notifications'),
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
        centerTitle: true,
        actions: [
          if (unreadCount > 0)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 16),
              child: Center(
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: c.primary.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '$unreadCount',
                    style: TextStyle(
                      color: c.primaryContrast,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: notifAsync.hasError
            ? Center(
                child: TextButton(
                    onPressed: () => ref.invalidate(notificationsProvider),
                    child: Text(
                        context.tr('Could not load notifications. Retry'))))
            : notifAsync.isLoading
                ? Center(child: CircularProgressIndicator(color: c.primary))
                : items.isEmpty
                    ? SafiEmptyState(
                        illustration: SafiIllustrationType.emptyTransactions,
                        title: AppLocalizations.tr('All Caught Up'),
                        subtitle:
                            AppLocalizations.tr('Account alerts, card activity, and verification updates will appear here.'),
                      )
                    : ListView.separated(
                        padding: EdgeInsets.fromLTRB(
                          18,
                          12,
                          18,
                          MediaQuery.viewPaddingOf(context).bottom + 24,
                        ),
                        itemCount: items.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 12),
                        itemBuilder: (_, i) {
                          final n = items[i];
                          final isSystem = _isSystemNotice(n);
                          final catAccent = _categoryAccent(n.category, c);
                          return SafiClayContainer(
                            radius: 22,
                            onTap: () async {
                              if (!n.isRead) {
                                unawaited(SupabaseService()
                                    .markNotificationRead(n.id)
                                    .then((_) {
                                  ref.invalidate(notificationsProvider);
                                }));
                              }
                              if (context.mounted) {
                                context.push(
                                    '/notifications/${Uri.encodeComponent(n.id)}',
                                    extra: n);
                              }
                            },
                            color: n.isRead ? c.surface : c.secondarySurface,
                            borderColor: n.isRead
                                ? null
                                : c.primary.withValues(alpha: 0.35),
                            padding: const EdgeInsets.all(16),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                MerchantLogoAvatar(
                                  merchantName: '${n.title} ${n.description}',
                                  size: 46,
                                  radius: 14,
                                  isSystem: isSystem,
                                ),
                                const SizedBox(width: 13),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 8, vertical: 3),
                                            decoration: BoxDecoration(
                                              color: catAccent.withValues(
                                                  alpha: 0.1),
                                              borderRadius:
                                                  BorderRadius.circular(999),
                                            ),
                                            child: Text(
                                              isSystem
                                                  ? '${context.t('appName')} · ${_categoryLabel(n.category)}'
                                                  : _categoryLabel(n.category),
                                              style: TextStyle(
                                                fontSize: 10,
                                                fontWeight: FontWeight.w800,
                                                color: catAccent,
                                              ),
                                            ),
                                          ),
                                          const Spacer(),
                                          if (!n.isRead)
                                            Container(
                                              width: 8,
                                              height: 8,
                                              decoration: BoxDecoration(
                                                color: c.primary,
                                                shape: BoxShape.circle,
                                              ),
                                            ),
                                        ],
                                      ),
                                      const SizedBox(height: 8),
                                      Text(
                                        AppLocalizations.localizeSystemMessage(
                                            n.title),
                                        style: TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 14.5,
                                          color: c.textPrimary,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        AppLocalizations.localizeSystemMessage(
                                            n.description),
                                        maxLines: 3,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          color: c.textSecondary,
                                          height: 1.4,
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      Text(
                                        AppFormatters.shortDate(n.createdAt),
                                        style: TextStyle(
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w600,
                                          color: c.textMuted,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
      ),
    );
  }
}

/// A full-page view keeps long notices readable and supports normal back navigation.
class NotificationDetailScreen extends StatefulWidget {
  final String id;
  final NotificationItemModel? initial;
  const NotificationDetailScreen({super.key, required this.id, this.initial});

  @override
  State<NotificationDetailScreen> createState() =>
      _NotificationDetailScreenState();
}

class _NotificationDetailScreenState extends State<NotificationDetailScreen> {
  late Future<NotificationItemModel?> _notice;

  @override
  void initState() {
    super.initState();
    _notice = widget.initial != null
        ? Future.value(widget.initial)
        : SupabaseService().getNotificationById(widget.id);
  }

  void _retry() {
    setState(() => _notice = SupabaseService().getNotificationById(widget.id));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(leading: const SafiBackButton(), title: Text(AppLocalizations.tr('Notification'))),
      body: SafeArea(
        child: FutureBuilder<NotificationItemModel?>(
          future: _notice,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            final notice = snapshot.data;
            if (snapshot.hasError || notice == null) {
              return Center(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.notifications_off_outlined, size: 40),
                const SizedBox(height: 12),
                Text(AppLocalizations.tr('This notification is unavailable.')),
                TextButton(onPressed: _retry, child: Text(AppLocalizations.tr('Retry'))),
              ]));
            }
            final destination = NotificationRoutes.destination(notice.route,
                title: notice.title);
            final restricted = destination == '/account/appeal';
            final isSystem = _isSystemNotice(notice);
            final heroColors = restricted
                ? [Color(0xFF7F1D1D), AppColors.error]
                : [AppColors.primaryDark, AppColors.primary];
            return Column(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    padding: EdgeInsets.fromLTRB(
                      18,
                      12,
                      18,
                      MediaQuery.viewPaddingOf(context).bottom + 24,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(22),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: heroColors,
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            borderRadius: BorderRadius.circular(26),
                            boxShadow: AppShadows.claySurface,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  MerchantLogoAvatar(
                                    merchantName:
                                        '${notice.title} ${notice.description}',
                                    size: 54,
                                    radius: 16,
                                    isSystem: isSystem,
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 10, vertical: 4),
                                          decoration: BoxDecoration(
                                            color: Colors.white
                                                .withValues(alpha: 0.16),
                                            borderRadius:
                                                BorderRadius.circular(999),
                                          ),
                                          child: Text(
                                            isSystem
                                                ? 'SafiPay inc · ${notice.category.replaceAll('_', ' ').toUpperCase()}'
                                                : notice.category
                                                    .replaceAll('_', ' ')
                                                    .toUpperCase(),
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 10.5,
                                              letterSpacing: 1.0,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: 6),
                                        Text(
                                          AppFormatters.shortDate(
                                              notice.createdAt),
                                          style: const TextStyle(
                                            color: Colors.white70,
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 18),
                              Text(
                                AppLocalizations.localizeSystemMessage(
                                    notice.title),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 22,
                                  height: 1.22,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                        SafiClayContainer(
                          radius: 24,
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    Icons.mark_email_read_outlined,
                                    size: 18,
                                    color: AppColors.primaryDark,
                                  ),
                                  SizedBox(width: 8),
                                  Text(
                                    AppLocalizations.tr('Message'),
                                    style: TextStyle(
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              SelectableText(
                                AppLocalizations.localizeSystemMessage(
                                    notice.description),
                                style: TextStyle(
                                  fontSize: 15,
                                  height: 1.6,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (destination != null &&
                            destination != '/notifications') ...[
                          const SizedBox(height: 18),
                          SizedBox(
                            height: 52,
                            child: FilledButton.icon(
                              style: FilledButton.styleFrom(
                                backgroundColor: restricted
                                    ? AppColors.error
                                    : AppColors.primary,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16),
                                ),
                              ),
                              onPressed: () => context.go(destination),
                              icon: const Icon(Icons.arrow_forward_rounded),
                              label: Text(
                                AppLocalizations.tr(restricted
                                    ? 'Review restriction & appeal'
                                    : 'View related page'),
                                style: const TextStyle(
                                    fontWeight: FontWeight.w800),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
