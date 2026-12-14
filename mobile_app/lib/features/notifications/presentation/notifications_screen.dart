// ==============================================================================
// SECTION 13: NOTIFICATIONS CENTER
// File: lib/features/notifications/presentation/notifications_screen.dart
// ==============================================================================

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/api/supabase_service.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/services/app_providers.dart';
import '../../../shared/widgets/safipay_components.dart';
import '../../../shared/widgets/safipay_illustrations.dart';

class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  IconData _iconForCategory(String cat) {
    switch (cat) {
      case 'VERIFICATION':
        return Icons.verified_user_outlined;
      case 'DEPOSITS':
        return Icons.arrow_downward_rounded;
      case 'TRANSFERS':
        return Icons.send_rounded;
      case 'CARD_ACTIVITY':
        return Icons.credit_card_rounded;
      case 'SECURITY':
        return Icons.shield_outlined;
      default:
        return Icons.notifications_none_rounded;
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifAsync = ref.watch(notificationsProvider);
    final items = notifAsync.valueOrNull ?? [];

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Notifications')),
      body: SafeArea(
        child: notifAsync.isLoading
            ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
            : items.isEmpty
                ? const SafiEmptyState(
                    illustration: SafiIllustrationType.emptyTransactions,
                    title: 'All Caught Up',
                    subtitle: 'Account alerts, card activity, and verification updates will appear here.',
                  )
                : ListView.separated(
                    padding: const EdgeInsets.all(20),
                    itemCount: items.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (_, i) {
                      final n = items[i];
                      return SafiCardContainer(
                        onTap: () async {
                          if (!n.isRead) {
                            await SupabaseService().markNotificationRead(n.id);
                            ref.invalidate(notificationsProvider);
                          }
                          if (context.mounted && n.route != null && n.route!.isNotEmpty) {
                            context.push(n.route!);
                          }
                        },
                        color: n.isRead ? AppColors.surface : AppColors.secondarySurface,
                        padding: const EdgeInsets.all(16),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 42,
                              height: 42,
                              decoration: BoxDecoration(
                                color: AppColors.surface,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: AppColors.border),
                              ),
                              child: Icon(
                                _iconForCategory(n.category),
                                color: AppColors.primary,
                                size: 20,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Expanded(
                                        child: Text(
                                          n.title,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w800,
                                            fontSize: 14,
                                          ),
                                        ),
                                      ),
                                      if (!n.isRead)
                                        Container(
                                          width: 8,
                                          height: 8,
                                          decoration: const BoxDecoration(
                                            color: AppColors.primary,
                                            shape: BoxShape.circle,
                                          ),
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    n.description,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: AppColors.textSecondary,
                                      height: 1.4,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    AppFormatters.shortDate(n.createdAt),
                                    style: const TextStyle(
                                      fontSize: 10,
                                      color: AppColors.textMuted,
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
