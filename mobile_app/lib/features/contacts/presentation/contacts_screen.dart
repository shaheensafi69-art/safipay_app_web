// ==============================================================================
// SAFIPAY CONTACTS / FAMILY & FRIENDS SCREEN (CLAYMORPHIC)
// File: lib/features/contacts/presentation/contacts_screen.dart
// ==============================================================================

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/models/country_data.dart';
import '../../../shared/models/models.dart';
import '../../../shared/services/app_providers.dart';
import '../../../shared/widgets/country_picker.dart';
import '../../../shared/widgets/desktop_app_shell.dart';
import '../../../shared/widgets/merchant_logo_avatar.dart';
import '../../../shared/widgets/safipay_components.dart';
import '../../../shared/widgets/payment_request_widgets.dart';
import '../../transactions/presentation/transaction_detail_screen.dart';

import '../../../app/localization/app_localizations.dart';
class ContactsScreen extends ConsumerStatefulWidget {
  const ContactsScreen({super.key});

  @override
  ConsumerState<ContactsScreen> createState() => _ContactsScreenState();
}

class _ContactsScreenState extends ConsumerState<ContactsScreen> {
  final _searchController = TextEditingController();
  String _selectedCategory = 'ALL';
  String _searchQuery = '';
  Timer? _searchDebounce;
  List<Map<String, dynamic>> _directoryMatches = const [];
  bool _searchingDirectory = false;

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged(String raw) {
    final q = raw.trim();
    setState(() => _searchQuery = q);
    _searchDebounce?.cancel();
    if (q.length < 2) {
      setState(() {
        _directoryMatches = const [];
        _searchingDirectory = false;
      });
      return;
    }
    _searchDebounce = Timer(const Duration(milliseconds: 300), () async {
      if (!mounted) return;
      setState(() => _searchingDirectory = true);
      final hits = await ref.read(supabaseServiceProvider).searchUsers(q);
      if (!mounted) return;
      setState(() {
        _directoryMatches = hits;
        _searchingDirectory = false;
      });
    });
  }

  Future<void> _quickSaveDirectoryUser(Map<String, dynamic> u) async {
    try {
      await ref.read(supabaseServiceProvider).addRecipient(
            name: u['full_name']?.toString() ?? 'SafiPay User',
            type: 'FRIEND',
            safiTag: u['safipay_tag']?.toString(),
            email: u['email']?.toString(),
            phone: u['phone']?.toString(),
            country: u['country_code']?.toString() ?? 'AF',
            isFavorite: false,
          );
      ref.invalidate(recipientsProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.success,
          content: Text(AppLocalizations.localizeSystemMessage(
              '${u['full_name']} added to Family & Friends!')),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(AppLocalizations.localizeSystemMessage(
                'Could not save contact: ${AppException.readable(e)}'))),
      );
    }
  }

  List<RecipientModel> _applyFilters(List<RecipientModel> items) {
    return items.where((item) {
      if (_selectedCategory == 'FAVORITES' && !item.isFavorite) {
        return false;
      } else if (_selectedCategory != 'ALL' &&
          _selectedCategory != 'FAVORITES' &&
          item.type.toUpperCase() != _selectedCategory) {
        return false;
      }

      if (_searchQuery.isEmpty) return true;
      final q = _searchQuery.toLowerCase();
      return item.name.toLowerCase().contains(q) ||
          (item.safiTag?.toLowerCase().contains(q) ?? false) ||
          (item.email?.toLowerCase().contains(q) ?? false) ||
          (item.phone?.toLowerCase().contains(q) ?? false);
    }).toList();
  }

  Future<void> _toggleFavorite(RecipientModel contact) async {
    try {
      await ref
          .read(supabaseServiceProvider)
          .toggleFavoriteRecipient(contact.id, !contact.isFavorite);
      ref.invalidate(recipientsProvider);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(AppLocalizations.localizeSystemMessage(
                'Could not update favorite: $e'))),
      );
    }
  }

  Future<void> _deleteContact(RecipientModel contact) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text(AppLocalizations.tr('Remove Contact')),
        content: Text(
          '${AppLocalizations.tr('Remove')} ${contact.name} ${AppLocalizations.tr('from your saved Family & Friends list?')}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(AppLocalizations.tr('Cancel')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            child: Text(AppLocalizations.tr('Remove')),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    try {
      await ref.read(supabaseServiceProvider).deleteRecipient(contact.id);
      ref.invalidate(recipientsProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(AppLocalizations.localizeSystemMessage(
                '${contact.name} removed from contacts.'))),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(AppLocalizations.localizeSystemMessage(
                'Failed to remove contact: $e'))),
      );
    }
  }

  String _bestIdentifier(RecipientModel c) {
    if (c.safiTag != null && c.safiTag!.trim().isNotEmpty) {
      return c.safiTag!.trim();
    }
    if (c.email != null && c.email!.trim().isNotEmpty) {
      return c.email!.trim();
    }
    if (c.phone != null && c.phone!.trim().isNotEmpty) {
      return c.phone!.trim();
    }
    return c.name;
  }

  void _openAddContactSheet() {
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _AddContactSheet(
        onSaved: () {
          ref.invalidate(recipientsProvider);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final recipientsAsync = ref.watch(recipientsProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          color: AppColors.primary,
          onRefresh: () async {
            ref.invalidate(recipientsProvider);
            await ref.read(recipientsProvider.future);
          },
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverPadding(
                padding: EdgeInsets.fromLTRB(
                  isDesktopAppViewport(context) ? 28 : 20,
                  isDesktopAppViewport(context) ? 22 : 14,
                  isDesktopAppViewport(context) ? 28 : 20,
                  0,
                ),
                sliver: SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Header
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  AppLocalizations.tr('Family & Friends'),
                                  style: Theme.of(context)
                                      .textTheme
                                      .headlineMedium
                                      ?.copyWith(fontWeight: FontWeight.w800),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  AppLocalizations.tr('Save trusted recipients for 1-tap transfers & requests'),
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          SafiClayContainer(
                            radius: 18,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 11,
                            ),
                            color: AppColors.secondarySurface,
                            onTap: _openAddContactSheet,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.person_add_alt_1_rounded,
                                  size: 18,
                                  color: AppColors.primaryDark,
                                ),
                                SizedBox(width: 6),
                                Text(
                                  AppLocalizations.tr('Add'),
                                  style: TextStyle(
                                    color: AppColors.primaryDark,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),

                      // Search Bar
                      SafiClayContainer(
                        radius: 20,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 4,
                        ),
                        child: TextField(
                          controller: _searchController,
                          onChanged: _onSearchChanged,
                          decoration: InputDecoration(
                            hintText: AppLocalizations.tr('Search name, @SafiTag, email or phone'),
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            fillColor: Colors.transparent,
                            filled: false,
                            contentPadding:
                                const EdgeInsets.symmetric(vertical: 12),
                            prefixIcon: Icon(
                              Icons.search_rounded,
                              color: AppColors.primary,
                            ),
                            suffixIcon: _searchQuery.isNotEmpty
                                ? IconButton(
                                    icon: const Icon(Icons.close_rounded,
                                        size: 18),
                                    onPressed: () {
                                      _searchController.clear();
                                      _onSearchChanged('');
                                    },
                                  )
                                : null,
                          ),
                        ),
                      ),
                      if (_searchQuery.length >= 2 &&
                          (_searchingDirectory ||
                              _directoryMatches.isNotEmpty)) ...[
                        const SizedBox(height: 12),
                        SafiClayContainer(
                          radius: 22,
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    Icons.travel_explore_rounded,
                                    size: 16,
                                    color: AppColors.primary,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    _searchingDirectory
                                        ? 'Searching SafiPay directory...'
                                        : 'SafiPay Accounts (${_directoryMatches.length})',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.primaryDark,
                                    ),
                                  ),
                                ],
                              ),
                              if (_directoryMatches.isNotEmpty) ...[
                                const SizedBox(height: 10),
                                ..._directoryMatches.map((u) {
                                  final tag =
                                      u['safipay_tag']?.toString() ?? '';
                                  return _DirectoryUserRow(
                                    user: u,
                                    onSave: () => _quickSaveDirectoryUser(u),
                                    onSend: () => context.push(
                                      '/transfers?tag=${Uri.encodeComponent(tag)}',
                                    ),
                                  );
                                }),
                              ],
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 14),

                      // Category Filter Chips
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            _CategoryChip(
                              label: AppLocalizations.tr('All'),
                              value: 'ALL',
                              selected: _selectedCategory == 'ALL',
                              icon: Icons.people_alt_outlined,
                              onTap: () =>
                                  setState(() => _selectedCategory = 'ALL'),
                            ),
                            const SizedBox(width: 8),
                            _CategoryChip(
                              label: AppLocalizations.tr('Favorites'),
                              value: 'FAVORITES',
                              selected: _selectedCategory == 'FAVORITES',
                              icon: Icons.star_rounded,
                              onTap: () => setState(
                                  () => _selectedCategory = 'FAVORITES'),
                            ),
                            const SizedBox(width: 8),
                            _CategoryChip(
                              label: AppLocalizations.tr('Family'),
                              value: 'FAMILY',
                              selected: _selectedCategory == 'FAMILY',
                              icon: Icons.favorite_outline_rounded,
                              onTap: () =>
                                  setState(() => _selectedCategory = 'FAMILY'),
                            ),
                            const SizedBox(width: 8),
                            _CategoryChip(
                              label: AppLocalizations.tr('Friends'),
                              value: 'FRIEND',
                              selected: _selectedCategory == 'FRIEND',
                              icon: Icons.emoji_emotions_outlined,
                              onTap: () =>
                                  setState(() => _selectedCategory = 'FRIEND'),
                            ),
                            const SizedBox(width: 8),
                            _CategoryChip(
                              label: AppLocalizations.tr('Business'),
                              value: 'BUSINESS',
                              selected: _selectedCategory == 'BUSINESS',
                              icon: Icons.business_center_outlined,
                              onTap: () => setState(
                                  () => _selectedCategory = 'BUSINESS'),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),
                    ],
                  ),
                ),
              ),

              // Body List
              recipientsAsync.when(
                loading: () => SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: CircularProgressIndicator(color: AppColors.primary),
                  ),
                ),
                error: (err, _) => SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 120),
                    child: SafiClayContainer(
                      child: Column(
                        children: [
                          Icon(
                            Icons.cloud_off_rounded,
                            size: 42,
                            color: AppColors.textMuted,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            AppLocalizations.tr('Unable to load contacts'),
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            err.toString(),
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          const SizedBox(height: 16),
                          SafiClayButton(
                            label: AppLocalizations.tr('Retry'),
                            onPressed: () => ref.invalidate(recipientsProvider),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                data: (allRecipients) {
                  final favorites =
                      allRecipients.where((c) => c.isFavorite).toList();
                  final filtered = _applyFilters(allRecipients);

                  if (allRecipients.isEmpty) {
                    return SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 12, 20, 124),
                        child: SafiClayContainer(
                          padding: const EdgeInsets.all(28),
                          child: Column(
                            children: [
                              Container(
                                width: 72,
                                height: 72,
                                decoration: BoxDecoration(
                                  color: AppColors.secondarySurface,
                                  shape: BoxShape.circle,
                                  boxShadow: AppShadows.claySurface,
                                ),
                                child: Icon(
                                  Icons.diversity_1_rounded,
                                  size: 34,
                                  color: AppColors.primary,
                                ),
                              ),
                              const SizedBox(height: 18),
                              Text(
                                AppLocalizations.tr('No Saved Contacts Yet'),
                                style: Theme.of(context)
                                    .textTheme
                                    .titleLarge
                                    ?.copyWith(fontWeight: FontWeight.w700),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                AppLocalizations.tr('Add family members, friends, or business partners with their @SafiTag so you never have to re-type details for future transfers.'),
                                textAlign: TextAlign.center,
                                style: Theme.of(context)
                                    .textTheme
                                    .bodySmall
                                    ?.copyWith(height: 1.5),
                              ),
                              const SizedBox(height: 22),
                              SafiClayButton(
                                label: AppLocalizations.tr('Add First Contact'),
                                icon: Icons.person_add_alt_1_rounded,
                                onPressed: _openAddContactSheet,
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }

                  return SliverPadding(
                    padding: EdgeInsets.fromLTRB(
                      isDesktopAppViewport(context) ? 28 : 20,
                      0,
                      isDesktopAppViewport(context) ? 28 : 20,
                      isDesktopAppViewport(context) ? 36 : 122,
                    ),
                    sliver: SliverList(
                      delegate: SliverChildListDelegate([
                        if (_selectedCategory == 'ALL' &&
                            _searchQuery.isEmpty &&
                            favorites.isNotEmpty) ...[
                          Text(
                            AppLocalizations.tr('Quick Favorites'),
                            style: Theme.of(context)
                                .textTheme
                                .titleMedium
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 12),
                          SizedBox(
                            height: 118,
                            child: ListView.separated(
                              scrollDirection: Axis.horizontal,
                              itemCount: favorites.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(width: 12),
                              itemBuilder: (ctx, idx) {
                                final fav = favorites[idx];
                                final target = _bestIdentifier(fav);
                                return _FavoriteQuickTile(
                                  contact: fav,
                                  onSend: () => context.push(
                                    '/transfers?tag=${Uri.encodeComponent(target)}',
                                  ),
                                );
                              },
                            ),
                          ),
                          const SizedBox(height: 20),
                        ],
                        const PaymentRequestsSection(compactHomeMode: false),
                        const SizedBox(height: 12),
                        Wrap(
                          crossAxisAlignment: WrapCrossAlignment.center,
                          alignment: WrapAlignment.spaceBetween,
                          children: [
                            Text(
                              AppLocalizations.localizeSystemMessage(
                                  'Saved Recipients (${filtered.length})'),
                              style: Theme.of(context)
                                  .textTheme
                                  .titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                            if (_selectedCategory != 'ALL' ||
                                _searchQuery.isNotEmpty)
                              TextButton(
                                onPressed: () {
                                  _searchController.clear();
                                  setState(() {
                                    _selectedCategory = 'ALL';
                                    _searchQuery = '';
                                  });
                                },
                                child: Text(AppLocalizations.tr('Clear Filter')),
                              ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        if (filtered.isEmpty)
                          SafiClayContainer(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              children: [
                                Icon(
                                  Icons.search_off_rounded,
                                  size: 36,
                                  color: AppColors.textMuted,
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  'No contacts match "$_searchQuery"',
                                  style: Theme.of(context).textTheme.bodyMedium,
                                ),
                              ],
                            ),
                          )
                        else
                          DesktopResponsiveGrid(
                            columns: 2,
                            gap: 16,
                            children: filtered
                                .map(
                                  (contact) => _ContactClayCard(
                                    contact: contact,
                                    onToggleFavorite: () =>
                                        _toggleFavorite(contact),
                                    onDelete: () => _deleteContact(contact),
                                    onSend: () {
                                      final target = _bestIdentifier(contact);
                                      context.push(
                                        '/transfers?tag=${Uri.encodeComponent(target)}',
                                      );
                                    },
                                    onRequest: () {
                                      final target = _bestIdentifier(contact);
                                      context.push(
                                        '/receive?tag=${Uri.encodeComponent(target)}',
                                      );
                                    },
                                    onDetails: () {
                                      final target = _bestIdentifier(contact);
                                      Navigator.of(context, rootNavigator: true)
                                          .push(
                                        MaterialPageRoute<void>(
                                          builder: (_) =>
                                              _ContactTransactionsPage(
                                            contact: contact,
                                            onSend: () => context.push(
                                              '/transfers?tag=${Uri.encodeComponent(target)}',
                                            ),
                                            onRequest: () => context.push(
                                              '/receive?tag=${Uri.encodeComponent(target)}',
                                            ),
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                )
                                .toList(),
                          ),
                      ]),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CategoryChip extends StatelessWidget {
  final String label;
  final String value;
  final bool selected;
  final IconData icon;
  final VoidCallback onTap;

  const _CategoryChip({
    required this.label,
    required this.value,
    required this.selected,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          gradient: selected
              ? AppColors.primaryGradient
              : null,
          color: selected ? null : AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected
                ? AppColors.primary.withValues(alpha: 0.45)
                : AppColors.border,
            width: 1.4,
          ),
          boxShadow:
              selected ? AppShadows.clayPrimaryButton : AppShadows.claySurface,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 16,
              color: selected ? AppColors.onPrimary : AppColors.primaryDark,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                color: selected ? AppColors.onPrimary : AppColors.textPrimary,
                fontWeight: FontWeight.w700,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FavoriteQuickTile extends StatelessWidget {
  final RecipientModel contact;
  final VoidCallback onSend;

  const _FavoriteQuickTile({
    required this.contact,
    required this.onSend,
  });

  String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return 'SP';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 96,
      child: SafiClayContainer(
        radius: 22,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
        onTap: onSend,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                CircleAvatar(
                  radius: 22,
                  backgroundColor: AppColors.secondarySurface,
                  child: contact.avatarUrl != null &&
                          contact.avatarUrl!.isNotEmpty
                      ? ClipOval(
                          child: Image.network(
                            contact.avatarUrl!,
                            width: 44,
                            height: 44,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => Text(
                              _initials(contact.name),
                              style: TextStyle(
                                color: AppColors.primaryDark,
                                fontWeight: FontWeight.w800,
                                fontSize: 14,
                              ),
                            ),
                          ),
                        )
                      : Text(
                          _initials(contact.name),
                          style: TextStyle(
                            color: AppColors.primaryDark,
                            fontWeight: FontWeight.w800,
                            fontSize: 14,
                          ),
                        ),
                ),
                PositionedDirectional(
                  end: -3,
                  bottom: -2,
                  child: CircularCountryFlag(
                    isoCode: contact.country,
                    size: 18,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              contact.name.split(' ').first,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 12,
                color: AppColors.textPrimary,
              ),
            ),
            Text(
              contact.safiTag != null ? '@${contact.safiTag}' : contact.type,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10,
                color: AppColors.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ContactClayCard extends StatelessWidget {
  final RecipientModel contact;
  final VoidCallback onToggleFavorite;
  final VoidCallback onDelete;
  final VoidCallback onSend;
  final VoidCallback onRequest;
  final VoidCallback onDetails;

  const _ContactClayCard({
    required this.contact,
    required this.onToggleFavorite,
    required this.onDelete,
    required this.onSend,
    required this.onRequest,
    required this.onDetails,
  });

  String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return 'SP';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  Color _typeBadgeBg(String type) {
    switch (type.toUpperCase()) {
      case 'FAMILY':
        return AppColors.successSoft;
      case 'BUSINESS':
        return AppColors.infoSoft;
      default:
        return AppColors.secondarySurface;
    }
  }

  Color _typeBadgeFg(String type) {
    switch (type.toUpperCase()) {
      case 'FAMILY':
        return AppColors.success;
      case 'BUSINESS':
        return AppColors.info;
      default:
        return AppColors.primaryDark;
    }
  }

  @override
  Widget build(BuildContext context) {
    final subtitle = contact.safiTag != null && contact.safiTag!.isNotEmpty
        ? '@${contact.safiTag}'
        : (contact.email ?? contact.phone ?? 'SafiPay Contact');

    return SafiClayContainer(
      radius: 24,
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          Row(
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    width: 50,
                    height: 50,
                    decoration: BoxDecoration(
                      color: AppColors.secondarySurface,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.9),
                        width: 1.5,
                      ),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: contact.avatarUrl != null &&
                            contact.avatarUrl!.isNotEmpty
                        ? Image.network(
                            contact.avatarUrl!,
                            width: 50,
                            height: 50,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => Center(
                              child: Text(
                                _initials(contact.name),
                                style: TextStyle(
                                  color: AppColors.primaryDark,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 16,
                                ),
                              ),
                            ),
                          )
                        : Center(
                            child: Text(
                              _initials(contact.name),
                              style: TextStyle(
                                color: AppColors.primaryDark,
                                fontWeight: FontWeight.w800,
                                fontSize: 16,
                              ),
                            ),
                          ),
                  ),
                  PositionedDirectional(
                    end: -2,
                    bottom: -2,
                    child: CircularCountryFlag(
                      isoCode: contact.country,
                      size: 20,
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            contact.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Flexible(child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: _typeBadgeBg(contact.type),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            contact.type.toUpperCase(),
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: _typeBadgeFg(contact.type),
                            ),
                          ),
                        )),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        color: AppColors.textSecondary,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: onToggleFavorite,
                tooltip: AppLocalizations.tr(contact.isFavorite
                    ? 'Remove from favorites'
                    : 'Add to favorites'),
                icon: Icon(
                  contact.isFavorite
                      ? Icons.star_rounded
                      : Icons.star_outline_rounded,
                  color: contact.isFavorite
                      ? AppColors.warning
                      : AppColors.textMuted,
                ),
              ),
              IconButton(
                onPressed: onDelete,
                tooltip: AppLocalizations.tr('Delete contact'),
                icon: Icon(
                  Icons.delete_outline_rounded,
                  size: 20,
                  color: AppColors.textMuted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Tooltip(
                message: AppLocalizations.tr('Send'),
                child: Material(
                  color: Colors.transparent,
                  shape: const CircleBorder(),
                  child: InkWell(
                    onTap: onSend,
                    customBorder: const CircleBorder(),
                    child: Ink(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: AppColors.primaryGradient,
                        boxShadow: AppShadows.clayPrimaryButton,
                      ),
                      child: Icon(
                        Icons.north_east_rounded,
                        size: 20,
                        color: AppColors.onPrimary,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Tooltip(
                message: AppLocalizations.tr('Receive'),
                child: Material(
                  color: Colors.transparent,
                  shape: const CircleBorder(),
                  child: InkWell(
                    onTap: onRequest,
                    customBorder: const CircleBorder(),
                    child: Ink(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppColors.secondarySurface,
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.9),
                          width: 1.2,
                        ),
                      ),
                      child: Icon(
                        Icons.south_west_rounded,
                        size: 20,
                        color: AppColors.primaryDark,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Material(
                  color: Colors.transparent,
                  borderRadius: BorderRadius.circular(16),
                  child: InkWell(
                    onTap: onDetails,
                    borderRadius: BorderRadius.circular(16),
                    child: Ink(
                      height: 46,
                      decoration: BoxDecoration(
                        color: AppColors.secondarySurface,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: AppColors.primary.withValues(alpha: 0.25),
                          width: 1.2,
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.visibility_rounded,
                            size: 19,
                            color: AppColors.primaryDark,
                          ),
                          SizedBox(width: 8),
                          Text(
                            AppLocalizations.tr('Details'),
                            style: TextStyle(
                              color: AppColors.primaryDark,
                              fontWeight: FontWeight.w800,
                              fontSize: 13.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AddContactSheet extends ConsumerStatefulWidget {
  final VoidCallback onSaved;

  const _AddContactSheet({required this.onSaved});

  @override
  ConsumerState<_AddContactSheet> createState() => _AddContactSheetState();
}

class _AddContactSheetState extends ConsumerState<_AddContactSheet> {
  final _formKey = GlobalKey<FormState>();
  final _lookupController = TextEditingController();
  final _nameController = TextEditingController();
  final _tagController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();

  String _type = 'FAMILY';
  CountryInfo _selectedCountry = WorldCountries.byIso2('AF');
  bool _isFavorite = true;
  bool _lookingUp = false;
  bool _saving = false;
  String? _lookupMessage;
  Timer? _lookupDebounce;
  List<Map<String, dynamic>> _suggestions = const [];

  @override
  void dispose() {
    _lookupDebounce?.cancel();
    _lookupController.dispose();
    _nameController.dispose();
    _tagController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  void _onLookupChanged(String raw) {
    final q = raw.trim();
    _lookupDebounce?.cancel();
    if (q.length < 2) {
      setState(() {
        _suggestions = const [];
        _lookingUp = false;
      });
      return;
    }
    _lookupDebounce = Timer(const Duration(milliseconds: 280), () async {
      if (!mounted) return;
      setState(() {
        _lookingUp = true;
        _lookupMessage = null;
      });
      final matches = await ref.read(supabaseServiceProvider).searchUsers(q);
      if (!mounted) return;
      setState(() {
        _suggestions = matches;
        _lookingUp = false;
      });
    });
  }

  void _selectMatchedUser(Map<String, dynamic> result) {
    final rawPhone = result['phone']?.toString() ?? '';
    final selectedCountry = WorldCountries.byPhoneNumber(rawPhone) ??
        WorldCountries.byIso2(result['country_code']?.toString() ?? 'AF');
    final dialDigits = selectedCountry.dialCode.replaceAll(RegExp(r'\D'), '');
    final phoneDigits = rawPhone.replaceAll(RegExp(r'\D'), '');
    final localPhone = phoneDigits.startsWith(dialDigits)
        ? phoneDigits.substring(dialDigits.length)
        : phoneDigits;
    setState(() {
      _nameController.text = result['full_name']?.toString() ?? '';
      _tagController.text = result['safipay_tag']?.toString() ?? '';
      _emailController.text = result['email']?.toString() ?? '';
      _phoneController.text = localPhone;
      _selectedCountry = selectedCountry;
      _suggestions = const [];
      _lookupMessage = 'Selected SafiPay profile: @${result['safipay_tag']}';
    });
  }

  Future<void> _lookupUser() async {
    final query = _lookupController.text.trim();
    if (query.isEmpty) return;

    setState(() {
      _lookingUp = true;
      _lookupMessage = null;
    });

    try {
      final result =
          await ref.read(supabaseServiceProvider).lookupRecipient(query);
      if (!mounted) return;
      if (result == null) {
        final list = await ref.read(supabaseServiceProvider).searchUsers(query);
        if (!mounted) return;
        setState(() {
          _suggestions = list;
          _lookupMessage = list.isEmpty
              ? 'No registered SafiPay user found — you can still save details manually.'
              : 'Tap any matching SafiPay account below:';
        });
      } else {
        _selectMatchedUser(result);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _lookupMessage = 'Lookup failed: $e');
      }
    } finally {
      if (mounted) setState(() => _lookingUp = false);
    }
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() => _saving = true);
    try {
      var localPhone =
          _phoneController.text.trim().replaceAll(RegExp(r'\D'), '');
      final dialDigits =
          _selectedCountry.dialCode.replaceAll(RegExp(r'\D'), '');
      final phone = localPhone.isEmpty ? '' : '+$dialDigits$localPhone';
      await ref.read(supabaseServiceProvider).addRecipient(
            name: _nameController.text,
            type: _type,
            safiTag: _tagController.text,
            email: _emailController.text,
            phone: phone,
            country: _selectedCountry.iso2,
            isFavorite: _isFavorite,
          );
      widget.onSaved();
      if (!mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.success,
          content: Text(AppLocalizations.localizeSystemMessage(
              '${_nameController.text.trim()} saved to contacts.')),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(AppLocalizations.localizeSystemMessage(
                'Could not save contact: ${AppException.readable(e)}'))),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final maxSheetHeight = MediaQuery.of(context).size.height * 0.90;

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxSheetHeight),
      child: Container(
        padding: EdgeInsets.fromLTRB(
          20,
          14,
          20,
          28 + MediaQuery.of(context).padding.bottom + bottomInset,
        ),
        decoration: BoxDecoration(
          color: AppColors.background,
          borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
        ),
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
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
                const SizedBox(height: 16),
                Text(
                  AppLocalizations.tr('Add Family or Friend'),
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                const SizedBox(height: 4),
                Text(
                  AppLocalizations.tr('Quickly find a SafiPay user by @SafiTag or email, or enter contact details manually.'),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 16),

                // Auto-Lookup Box with Live Profile Autocomplete List
                SafiClayContainer(
                  radius: 22,
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _lookupController,
                              onChanged: _onLookupChanged,
                              decoration: InputDecoration(
                                hintText: AppLocalizations.tr('Type name, @safi_tag or email...'),
                                prefixIcon:
                                    Icon(Icons.search_rounded, size: 19),
                                isDense: true,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          SizedBox(
                            height: 48,
                            child: ElevatedButton(
                              onPressed: _lookingUp ? null : _lookupUser,
                              style: ElevatedButton.styleFrom(
                                minimumSize: const Size(82, 48),
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 14),
                              ),
                              child: _lookingUp
                                  ? SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: AppColors.onPrimary,
                                      ),
                                    )
                                  : Text(AppLocalizations.tr('Find')),
                            ),
                          ),
                        ],
                      ),
                      if (_suggestions.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Container(
                          constraints: const BoxConstraints(maxHeight: 190),
                          decoration: BoxDecoration(
                            color: AppColors.secondarySurface,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: ListView.separated(
                            shrinkWrap: true,
                            itemCount: _suggestions.length,
                            separatorBuilder: (_, __) =>
                                const Divider(height: 1),
                            itemBuilder: (_, idx) {
                              final u = _suggestions[idx];
                              final name = u['full_name']?.toString() ??
                                  AppLocalizations.tr('User');
                              final tag = u['safipay_tag']?.toString() ?? '';
                              final iso = u['country_code']?.toString() ?? 'AF';
                              final img = u['image_url']?.toString();
                              return ListTile(
                                dense: true,
                                onTap: () => _selectMatchedUser(u),
                                leading: Stack(
                                  clipBehavior: Clip.none,
                                  children: [
                                    CircleAvatar(
                                      radius: 18,
                                      backgroundColor: AppColors.primary,
                                      backgroundImage:
                                          (img != null && img.isNotEmpty)
                                              ? NetworkImage(img)
                                              : null,
                                      child: (img == null || img.isEmpty)
                                          ? Text(
                                              name.isNotEmpty
                                                  ? name[0].toUpperCase()
                                                  : 'S',
                                              style: TextStyle(
                                                color: AppColors.onPrimary,
                                                fontWeight: FontWeight.w800,
                                                fontSize: 13,
                                              ),
                                            )
                                          : null,
                                    ),
                                    PositionedDirectional(
                                      end: -3,
                                      bottom: -2,
                                      child: CircularCountryFlag(
                                        isoCode: iso,
                                        size: 14,
                                      ),
                                    ),
                                  ],
                                ),
                                title: Text(
                                  name,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13,
                                  ),
                                ),
                                subtitle: Text(
                                  '@$tag${u['email'] != null ? ' • ${u['email']}' : ''}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 11),
                                ),
                                trailing: Icon(
                                  Icons.add_circle_outline_rounded,
                                  color: AppColors.primary,
                                  size: 20,
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                      if (_lookupMessage != null) ...[
                        const SizedBox(height: 8),
                        Text(
                          _lookupMessage!,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: _lookupMessage!.contains('Selected')
                                ? AppColors.success
                                : AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // Relationship Type (Claymorphic high-contrast pills)
                Text(
                  AppLocalizations.tr('Relationship'),
                  style: Theme.of(context)
                      .textTheme
                      .labelLarge
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: const [
                    ('FAMILY', 'Family', Icons.favorite_outline_rounded),
                    ('FRIEND', 'Friend', Icons.emoji_emotions_outlined),
                    ('BUSINESS', 'Business', Icons.business_center_outlined),
                    ('SAFIPAY', 'SafiPay User', Icons.verified_user_outlined),
                  ].map((item) {
                    final val = item.$1;
                    final label = item.$2;
                    final icon = item.$3;
                    final selected = _type == val;
                    return GestureDetector(
                      onTap: () => setState(() => _type = val),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 170),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          gradient: selected
                              ? AppColors.primaryGradient
                              : null,
                          color: selected ? null : AppColors.surface,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: selected
                                ? AppColors.primary.withValues(alpha: 0.45)
                                : AppColors.border,
                            width: 1.4,
                          ),
                          boxShadow: selected
                              ? AppShadows.clayPrimaryButton
                              : AppShadows.claySurface,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              icon,
                              size: 16,
                              color: selected
                                  ? AppColors.onPrimary
                                  : AppColors.primary,
                            ),
                            const SizedBox(width: 7),
                            Text(
                              label,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: selected
                                    ? AppColors.onPrimary
                                    : AppColors.textPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 14),

                TextFormField(
                  controller: _nameController,
                  decoration: InputDecoration(
                    labelText: AppLocalizations.tr('Full Name *'),
                    hintText: AppLocalizations.tr('e.g. Ahmad Safi'),
                  ),
                  validator: (v) => (v == null || v.trim().isEmpty)
                      ? AppLocalizations.tr('Please enter a contact name')
                      : null,
                ),
                const SizedBox(height: 12),

                TextFormField(
                  controller: _tagController,
                  decoration: InputDecoration(
                    labelText: AppLocalizations.tr('@SafiTag (Recommended)'),
                    hintText: 'ahmad_safi',
                    prefixText: '@',
                  ),
                ),
                const SizedBox(height: 12),

                TextFormField(
                  controller: _emailController,
                  keyboardType: TextInputType.emailAddress,
                  decoration: InputDecoration(
                    labelText: AppLocalizations.tr('Email Address'),
                    hintText: 'name@example.com',
                  ),
                ),
                const SizedBox(height: 12),

                // Country Selector (Shows SVG Flag + Full Country Name + Dial Code)
                GestureDetector(
                  onTap: () async {
                    final picked = await showCountryPickerSheet(
                      context: context,
                      title: AppLocalizations.tr('Select Country & Dial Code'),
                      selectedIso2: _selectedCountry.iso2,
                      showDialCode: true,
                    );
                    if (picked != null && mounted) {
                      setState(() => _selectedCountry = picked);
                    }
                  },
                  child: SafiClayContainer(
                    radius: 18,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    child: Row(
                      children: [
                        CircularCountryFlag(
                          isoCode: _selectedCountry.iso2,
                          size: 26,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            '${_selectedCountry.name} (${_selectedCountry.dialCode})',
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13.5,
                            ),
                          ),
                        ),
                        const Icon(Icons.expand_more_rounded, size: 20),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),

                Row(
                  children: [
                    SafiClayContainer(
                      radius: 16,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 14,
                      ),
                      color: AppColors.secondarySurface,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          CircularCountryFlag(
                            isoCode: _selectedCountry.iso2,
                            size: 20,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            _selectedCountry.dialCode,
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 13,
                              color: AppColors.primaryDark,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextFormField(
                        controller: _phoneController,
                        keyboardType: TextInputType.phone,
                        decoration: InputDecoration(
                          labelText: AppLocalizations.tr('Phone Number (Optional)'),
                          hintText: '700 000 000',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),

                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _isFavorite,
                  activeThumbColor: AppColors.primary,
                  title: Text(
                    AppLocalizations.tr('Pin to Quick Favorites'),
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                  ),
                  onChanged: (v) => setState(() => _isFavorite = v),
                ),
                const SizedBox(height: 14),

                SafiClayButton(
                  label: AppLocalizations.tr('Save Contact'),
                  icon: Icons.check_circle_outline_rounded,
                  isLoading: _saving,
                  onPressed: _save,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DirectoryUserRow extends StatelessWidget {
  final Map<String, dynamic> user;
  final VoidCallback onSave;
  final VoidCallback onSend;

  const _DirectoryUserRow({
    required this.user,
    required this.onSave,
    required this.onSend,
  });

  @override
  Widget build(BuildContext context) {
    final name =
        user['full_name']?.toString() ?? AppLocalizations.tr('SafiPay User');
    final tag = user['safipay_tag']?.toString() ?? '';
    final iso = user['country_code']?.toString() ?? 'AF';
    final img = user['image_url']?.toString();

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              CircleAvatar(
                radius: 19,
                backgroundColor: AppColors.primary,
                backgroundImage:
                    (img != null && img.isNotEmpty) ? NetworkImage(img) : null,
                child: (img == null || img.isEmpty)
                    ? Text(
                        name.isNotEmpty ? name[0].toUpperCase() : 'S',
                        style: TextStyle(
                          color: AppColors.onPrimary,
                          fontWeight: FontWeight.w800,
                        ),
                      )
                    : null,
              ),
              PositionedDirectional(
                end: -3,
                bottom: -2,
                child: CircularCountryFlag(isoCode: iso, size: 15),
              ),
            ],
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
                Text(
                  '@$tag',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: AppColors.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: onSave,
            child: Text(AppLocalizations.tr('Save')),
          ),
          GestureDetector(
            onTap: onSend,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: AppColors.primary,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                AppLocalizations.tr('Send'),
                style: TextStyle(
                  color: AppColors.onPrimary,
                  fontWeight: FontWeight.w700,
                  fontSize: 11.5,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ContactTransactionsPage extends ConsumerWidget {
  final RecipientModel contact;
  final VoidCallback onSend;
  final VoidCallback onRequest;

  const _ContactTransactionsPage({
    required this.contact,
    required this.onSend,
    required this.onRequest,
  });

  bool _matchesContact(TransactionModel tx) {
    final hay = [
      tx.title,
      tx.referenceId,
      tx.category,
    ].join(' ').toLowerCase();
    final needles = <String>[
      contact.name,
      if (contact.safiTag != null && contact.safiTag!.isNotEmpty)
        contact.safiTag!,
      if (contact.email != null && contact.email!.isNotEmpty) contact.email!,
      if (contact.phone != null && contact.phone!.isNotEmpty) contact.phone!,
    ];
    return needles.any((n) {
      final t = n.trim().toLowerCase();
      return t.length >= 2 && hay.contains(t);
    });
  }

  String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return 'SP';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final txAsync = ref.watch(transactionsProvider);
    final all = txAsync.valueOrNull ?? const <TransactionModel>[];
    final matched = all.where(_matchesContact).toList();
    final subtitle = contact.safiTag != null && contact.safiTag!.isNotEmpty
        ? '@${contact.safiTag}'
        : (contact.email ?? contact.phone ?? 'SafiPay Contact');

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          AppLocalizations.tr('Contact Details'),
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: EdgeInsets.fromLTRB(
            18,
            10,
            18,
            MediaQuery.viewPaddingOf(context).bottom + 24,
          ),
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: AppColors.primaryGradient,
                borderRadius: BorderRadius.circular(24),
                boxShadow: AppShadows.claySurface,
              ),
              child: Column(
                children: [
                  Container(
                    width: 68,
                    height: 68,
                    decoration: BoxDecoration(
                      color: AppColors.onPrimary.withValues(alpha: 0.16),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: AppColors.onPrimary.withValues(alpha: 0.35),
                        width: 2,
                      ),
                    ),
                    clipBehavior: Clip.antiAlias,
                    alignment: Alignment.center,
                    child: contact.avatarUrl != null &&
                            contact.avatarUrl!.isNotEmpty
                        ? ClipOval(
                            child: Image.network(
                              contact.avatarUrl!,
                              width: 68,
                              height: 68,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => Text(
                                _initials(contact.name),
                                style: TextStyle(
                                  color: AppColors.onPrimary,
                                  fontSize: 24,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                          )
                        : Text(
                            _initials(contact.name),
                            style: TextStyle(
                              color: AppColors.onPrimary,
                              fontSize: 24,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    contact.name,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppColors.onPrimary,
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: TextStyle(
                      color: AppColors.onPrimary.withValues(alpha: 0.78),
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (contact.email != null &&
                      contact.email!.isNotEmpty &&
                      subtitle != contact.email) ...[
                    const SizedBox(height: 4),
                    Text(
                      contact.email!,
                      style: TextStyle(
                        color: AppColors.onPrimary.withValues(alpha: 0.78),
                        fontSize: 12,
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.surface,
                            foregroundColor: AppColors.primaryDark,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                          ),
                          onPressed: () {
                            Navigator.of(context).pop();
                            onSend();
                          },
                          icon: const Icon(Icons.north_east_rounded, size: 18),
                          label: Text(
                            AppLocalizations.tr('Send'),
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.onPrimary,
                            side: BorderSide(
                              color: AppColors.onPrimary.withValues(alpha: 0.45),
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                          ),
                          onPressed: () {
                            Navigator.of(context).pop();
                            onRequest();
                          },
                          icon: const Icon(Icons.south_west_rounded, size: 18),
                          label: Text(
                            AppLocalizations.tr('Receive'),
                            style: TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Text(
              AppLocalizations.localizeSystemMessage(
                  'Transactions with ${contact.name} (${matched.length})'),
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 10),
            if (txAsync.isLoading)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (matched.isEmpty)
              SafiClayContainer(
                radius: 20,
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    Icon(
                      Icons.receipt_long_rounded,
                      size: 36,
                      color: AppColors.textMuted,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      AppLocalizations.localizeSystemMessage(
                          'No transactions yet with ${contact.name}'),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      AppLocalizations.tr('Transfers, payment requests, and activity with this contact will appear here.'),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              )
            else
              for (final tx in matched) ...[
                SafiClayContainer(
                  radius: 20,
                  padding: const EdgeInsets.all(14),
                  onTap: () => Navigator.of(context, rootNavigator: true).push(
                    MaterialPageRoute<void>(
                      builder: (_) => TransactionDetailScreen(tx: tx),
                    ),
                  ),
                  child: Row(
                    children: [
                      MerchantLogoAvatar(
                        merchantName: tx.title,
                        size: 44,
                        radius: 13,
                        isSystem: MerchantLogoAvatar.isSystemTransaction(
                          title: tx.title,
                          category: tx.category,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              tx.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 14,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              '${AppFormatters.shortDate(tx.createdAt)} • ${tx.status}',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '${tx.isCredit ? '+' : '-'}${AppFormatters.usd(tx.amountUsd)}',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                          color: tx.isCredit
                              ? AppColors.success
                              : AppColors.textPrimary,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
              ],
          ],
        ),
      ),
    );
  }
}
