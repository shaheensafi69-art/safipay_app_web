// ==============================================================================
// SCREENS 72, 73 & LIVE CHAT: CLAYMORPHIC SUPPORT HUB, TICKETS & REALTIME CHAT
// File: lib/features/support/presentation/support_screens.dart
// ==============================================================================

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../app/constants/app_config.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/api/supabase_service.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/validators/app_validators.dart';
import '../../../shared/models/models.dart';
import '../../../shared/services/app_providers.dart';
import '../../../shared/widgets/desktop_app_shell.dart';
import '../../../shared/widgets/safipay_components.dart';
import '../../../shared/widgets/safipay_illustrations.dart';

import '../../../app/localization/app_localizations.dart';
import '../../../shared/widgets/app_back_navigation_scope.dart';

/// Official SafiPay Contact Registry (synced with safipay.net)
class SafiContactChannels {
  SafiContactChannels._();

  static const String supportPhoneDisplay = '+44 7476 620282';
  static const String supportPhoneTel = '+447476620282';
  static const String supportEmail = 'contact@safipay.net';
  static const String complianceEmail = 'compliance@safipay.net';
  static const String infoEmail = 'info@safipay.net';
  static const String hqAddress =
      '71-75 Shelton Street, Covent Garden, London, WC2H 9JQ, UK';
}

/// Screen 72: Claymorphic Help Center & Official Support Hub
class HelpCenterScreen extends ConsumerWidget {
  const HelpCenterScreen({super.key});

  Future<void> _launchUri(BuildContext context, Uri uri) async {
    try {
      final launched =
          await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!launched && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text(AppLocalizations.localizeSystemMessage(
                  'Could not open ${uri.toString()}'))),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text(AppLocalizations.localizeSystemMessage(
                  'Action unavailable: $e'))),
        );
      }
    }
  }

  void _copy(BuildContext context, String label, String value) {
    Clipboard.setData(ClipboardData(text: value));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
          content: Text(
              AppLocalizations.localizeSystemMessage('$label copied: $value'))),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ticketsAsync = ref.watch(supportTicketsProvider);
    final tickets = ticketsAsync.valueOrNull ?? [];
    final chatThreadsAsync = ref.watch(supportChatThreadsProvider);
    final chatThreads = chatThreadsAsync.valueOrNull ?? [];

    final isDesktop = isDesktopAppViewport(context);

    final heroAndChannels = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SafiClayContainer(
          radius: 28,
          padding: const EdgeInsets.all(22),
          child: Column(
            children: [
              const SafiFloatingMotion(
                distance: 4,
                child: SafiIllustration(
                  type: SafiIllustrationType.supportHelp,
                  size: 108,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                AppLocalizations.tr('How Can We Help You?'),
                style: TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                AppLocalizations.tr('Chat in real time with a SafiPay support specialist, call our direct support line, or open a priority ticket.'),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  color: AppColors.textSecondary,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 18),
              SafiClayButton(
                label: AppLocalizations.tr('Start Live Support Chat'),
                icon: Icons.chat_bubble_outline_rounded,
                onPressed: () => context.push('/support/chat'),
              ),
              const SizedBox(height: 10),
              SafiClayButton(
                label: AppLocalizations.tr('Submit a Support Ticket'),
                icon: Icons.confirmation_number_outlined,
                isSecondary: true,
                onPressed: () => context.push('/support/ticket'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),

        Text(
          AppLocalizations.tr('Direct Contact Channels'),
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 10),
        SafiClayContainer(
          radius: 24,
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            children: [
              ListTile(
                onTap: () => _launchUri(
                  context,
                  Uri.parse('tel:${SafiContactChannels.supportPhoneTel}'),
                ),
                onLongPress: () => _copy(
                  context,
                  'Support Phone',
                  SafiContactChannels.supportPhoneDisplay,
                ),
                leading: Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: AppColors.successSoft,
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Icon(
                    Icons.call_rounded,
                    color: AppColors.success,
                  ),
                ),
                title: Text(
                  AppLocalizations.tr('Direct Support Hotline'),
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                ),
                subtitle: Text(
                  SafiContactChannels.supportPhoneDisplay,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primaryDark,
                  ),
                ),
                trailing: IconButton(
                  icon: const Icon(Icons.copy_rounded, size: 18),
                  onPressed: () => _copy(
                    context,
                    'Support Phone',
                    SafiContactChannels.supportPhoneDisplay,
                  ),
                ),
              ),
              const Divider(height: 1),
              ListTile(
                onTap: () => _launchUri(
                  context,
                  Uri.parse(
                      'mailto:${SafiContactChannels.supportEmail}?subject=SafiPay%20Account%20Support'),
                ),
                leading: Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: AppColors.secondarySurface,
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Icon(
                    Icons.email_outlined,
                    color: AppColors.primaryDark,
                  ),
                ),
                title: Text(
                  AppLocalizations.tr('Official Support Email'),
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                ),
                subtitle: Text(
                  SafiContactChannels.supportEmail,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primary,
                  ),
                ),
                trailing: IconButton(
                  icon: const Icon(Icons.copy_rounded, size: 18),
                  onPressed: () => _copy(
                    context,
                    'Support Email',
                    SafiContactChannels.supportEmail,
                  ),
                ),
              ),
              const Divider(height: 1),
              ListTile(
                onTap: () => _launchUri(
                  context,
                  Uri.parse(
                      'mailto:${SafiContactChannels.complianceEmail}?subject=KYC%20%26%20Compliance%20Inquiry'),
                ),
                leading: Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: AppColors.infoSoft,
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Icon(
                    Icons.verified_user_outlined,
                    color: AppColors.info,
                  ),
                ),
                title: Text(
                  AppLocalizations.tr('KYC & Compliance Desk'),
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                ),
                subtitle: Text(
                  SafiContactChannels.complianceEmail,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textSecondary,
                  ),
                ),
                trailing: Icon(AppLocalizations.chevronForward(context)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        SafiClayContainer(
          radius: 22,
          color: AppColors.secondarySurface.withValues(alpha: 0.7),
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Icon(Icons.apartment_rounded,
                  color: AppColors.primaryDark, size: 20),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'SAFI INTERNATIONAL CAPITAL LTD\n${SafiContactChannels.hqAddress}',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w600,
                    height: 1.4,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );

    final faqAndHistory = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          AppLocalizations.tr('Frequently Asked Questions'),
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 10),
        SafiClayContainer(
          radius: 24,
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              ExpansionTile(
                title: Text(
                  AppLocalizations.tr('How do Address Change Appeals work?'),
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                ),
                children: [
                  Padding(
                    padding: EdgeInsets.fromLTRB(16, 0, 16, 16),
                    child: Text(
                      AppLocalizations.tr('Verified residential addresses are locked for compliance. You can submit an Address Change Appeal inside Profile -> Personal Information along with a utility bill or lease uploaded securely to Cloudflare R2.'),
                      style: TextStyle(
                          fontSize: 13,
                          color: AppColors.textSecondary,
                          height: 1.45),
                    ),
                  ),
                ],
              ),
              Divider(height: 1),
              ExpansionTile(
                title: Text(
                  'What is the 60-day / \$200 card activity policy?',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                ),
                children: [
                  Padding(
                    padding: EdgeInsets.fromLTRB(16, 0, 16, 16),
                    child: Text(
                      'Cards with under \$200 in qualifying activity across 60 consecutive days receive reminders on Day 45 and Day 55 and close automatically on Day 60 after unloading any remaining balance back to your wallet.',
                      style: TextStyle(
                          fontSize: 13,
                          color: AppColors.textSecondary,
                          height: 1.45),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),

        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          alignment: WrapAlignment.spaceBetween,
          children: [
            Text(
              AppLocalizations.tr('Support Chat History'),
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
            if (chatThreads.isNotEmpty)
              Text(
                '${chatThreads.length} chats',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textSecondary,
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),
        if (chatThreads.isEmpty)
          SafiClayContainer(
            radius: 22,
            child: Text(
              AppLocalizations.tr('Your previous and active live support conversations will appear here.'),
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
            ),
          )
        else
          ...chatThreads.map(
            (chat) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: GestureDetector(
                onTap: () => context.push('/support/chat', extra: chat),
                child: SafiClayContainer(
                  radius: 22,
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: chat.status == 'RESOLVED' ||
                                  chat.status == 'CLOSED'
                              ? AppColors.successSoft
                              : AppColors.secondarySurface,
                          borderRadius: BorderRadius.circular(13),
                        ),
                        child: Icon(
                          chat.status == 'RESOLVED' ||
                                  chat.status == 'CLOSED'
                              ? Icons.history_rounded
                              : Icons.support_agent_rounded,
                          color: chat.status == 'RESOLVED' ||
                                  chat.status == 'CLOSED'
                              ? AppColors.success
                              : AppColors.primaryDark,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              chat.subject,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              chat.lastMessagePreview?.trim().isNotEmpty == true
                                  ? chat.lastMessagePreview!.trim()
                                  : (chat.assignedAdminName != null
                                      ? 'Specialist: ${chat.assignedAdminName}'
                                      : 'Tap to view conversation'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              AppFormatters.shortDate(chat.updatedAt),
                              style: TextStyle(
                                fontSize: 11,
                                color: AppColors.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      SafiStatusBadge.fromStatus(chat.status),
                    ],
                  ),
                ),
              ),
            ),
          ),
        const SizedBox(height: 22),

        Text(
          AppLocalizations.tr('Your Support Tickets'),
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 10),
        if (tickets.isEmpty)
          SafiClayContainer(
            radius: 22,
            child: Text(
              AppLocalizations.tr('You have no open support tickets. Use Live Support Chat above for instant help.'),
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
            ),
          )
        else
          ...tickets.map(
            (t) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: SafiClayContainer(
                radius: 22,
                padding: const EdgeInsets.all(14),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(t.subject,
                              style:
                                  const TextStyle(fontWeight: FontWeight.w700)),
                          Text(
                            '${t.ticketRef} • ${AppFormatters.dateOnly(t.createdAt)}',
                            style: TextStyle(
                                fontSize: 11, color: AppColors.textSecondary),
                          ),
                        ],
                      ),
                    ),
                    SafiStatusBadge.fromStatus(t.status),
                  ],
                ),
              ),
            ),
          ),
      ],
    );

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(leading: const SafiBackButton(), title: Text(AppLocalizations.tr('Help & Support'))),
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          color: AppColors.primary,
          onRefresh: () async {
            ref.invalidate(supportTicketsProvider);
            ref.invalidate(supportChatThreadsProvider);
          },
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(
              isDesktop ? 28 : 20,
              isDesktop ? 22 : 14,
              isDesktop ? 28 : 20,
              isDesktop ? 36 : 120,
            ),
            child: DesktopResponsiveColumns(
              primaryFlex: 6,
              secondaryFlex: 6,
              columnGap: 24,
              mobileGap: 22,
              primary: heroAndChannels,
              secondary: faqAndHistory,
            ),
          ),
        ),
      ),
    );
  }
}

/// Real-Time Live Concierge Support Chat (Supabase Realtime + Telegram Multi-Admin Alerts)
class LiveSupportChatScreen extends ConsumerStatefulWidget {
  final SupportChatThreadModel? initialThreadOverride;
  final SupportChatThreadModel? selectedThread;

  const LiveSupportChatScreen({
    super.key,
    this.initialThreadOverride,
    this.selectedThread,
  });

  @override
  ConsumerState<LiveSupportChatScreen> createState() =>
      _LiveSupportChatScreenState();
}

class _LiveSupportChatScreenState extends ConsumerState<LiveSupportChatScreen> {
  final _msgCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();
  final _picker = ImagePicker();

  SupportChatThreadModel? _thread;
  File? _pendingAttachment;
  bool _loadingThread = true;
  bool _sending = false;
  String? _loadError;
  int _lastMessageCount = 0;
  bool _didInitialScroll = false;
  bool _forceScrollOnNextBuild = false;
  bool _aiThinking = false;
  bool _aiDisabled = false;
  List<Map<String, dynamic>> _aiQuickReplies = const [];
  String? _aiNavRoute;

  void _sendQuickMessage(String prompt) {
    if (_sending || _aiThinking) return;
    _msgCtrl.text = prompt;
    _send();
  }

  bool get _isNearBottom {
    if (!_scrollCtrl.hasClients) return true;
    final pos = _scrollCtrl.position;
    return (pos.maxScrollExtent - pos.pixels) <= 140;
  }

  void _scrollToBottom({bool jump = false}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollCtrl.hasClients) return;
      final target = _scrollCtrl.position.maxScrollExtent;
      if (jump) {
        _scrollCtrl.jumpTo(target);
      } else {
        _scrollCtrl.animateTo(
          target,
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeOutCubic,
        );
      }
    });
  }

  @override
  void initState() {
    super.initState();
    if (widget.initialThreadOverride != null) {
      _thread = widget.initialThreadOverride;
      _loadingThread = false;
    } else if (widget.selectedThread != null) {
      _thread = widget.selectedThread;
      _loadingThread = false;
    } else {
      _initThread();
    }
  }

  Future<void> _initThread({bool forceNew = false}) async {
    setState(() {
      _loadingThread = true;
      _loadError = null;
      _pendingAttachment = null;
    });
    try {
      final thread = await SupabaseService().getOrCreateSupportThread(
        forceNew: forceNew,
      );
      if (mounted) {
        setState(() {
          _thread = thread;
          _loadingThread = false;
        });
        ref.invalidate(supportChatThreadsProvider);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _loadError = AppException.readable(e);
          _loadingThread = false;
        });
      }
    }
  }

  Future<void> _openChatHistorySheet() async {
    await showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(ctx).size.height * 0.78,
        ),
        padding: EdgeInsets.fromLTRB(
          20,
          14,
          20,
          24 + MediaQuery.of(ctx).padding.bottom,
        ),
        decoration: BoxDecoration(
          color: AppColors.background,
          borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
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
            const SizedBox(height: 16),
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              alignment: WrapAlignment.spaceBetween,
              children: [
                Text(
                  AppLocalizations.tr('Chat History'),
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                TextButton.icon(
                  onPressed: () {
                    Navigator.pop(ctx);
                    _initThread(forceNew: true);
                  },
                  icon: const Icon(Icons.add_comment_rounded, size: 18),
                  label: Text(AppLocalizations.tr('New Chat')),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              AppLocalizations.tr('Revisit your previous resolved conversations or resume an open chat.'),
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 14),
            Flexible(
              child: FutureBuilder<List<SupportChatThreadModel>>(
                future: widget.initialThreadOverride != null
                    ? Future.value([widget.initialThreadOverride!])
                    : SupabaseService().getSupportChatThreads(),
                builder: (_, snap) {
                  if (snap.connectionState == ConnectionState.waiting) {
                    return Padding(
                      padding: EdgeInsets.all(28),
                      child: Center(
                        child: CircularProgressIndicator(
                          color: AppColors.primary,
                        ),
                      ),
                    );
                  }
                  final threads = snap.data ?? [];
                  if (threads.isEmpty) {
                    return Padding(
                      padding: EdgeInsets.all(24),
                      child: Text(
                        AppLocalizations.tr('No past conversations yet.'),
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppColors.textSecondary),
                      ),
                    );
                  }
                  return ListView.separated(
                    shrinkWrap: true,
                    itemCount: threads.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (_, idx) {
                      final item = threads[idx];
                      final isCurrent = _thread?.id == item.id;
                      return GestureDetector(
                        onTap: () {
                          Navigator.pop(ctx);
                          setState(() {
                            _thread = item;
                            _pendingAttachment = null;
                            _loadError = null;
                          });
                        },
                        child: SafiClayContainer(
                          radius: 20,
                          padding: const EdgeInsets.all(14),
                          color: isCurrent
                              ? AppColors.secondarySurface
                              : AppColors.surface,
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      item.subject,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 13.5,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      item.lastMessagePreview
                                                  ?.trim()
                                                  .isNotEmpty ==
                                              true
                                          ? item.lastMessagePreview!.trim()
                                          : 'Tap to open messages',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      AppFormatters.shortDate(item.updatedAt),
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: AppColors.textMuted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              SafiStatusBadge.fromStatus(item.status),
                            ],
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickAttachment() async {
    try {
      final picked = await _picker.pickMedia(imageQuality: 85);
      if (picked != null && mounted) {
        setState(() => _pendingAttachment = File(picked.path));
      }
    } catch (_) {
      final img = await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
      );
      if (img != null && mounted) {
        setState(() => _pendingAttachment = File(img.path));
      }
    }
  }

  Future<void> _send() async {
    final text = _msgCtrl.text.trim();
    final attachment = _pendingAttachment;
    final thread = _thread;
    if ((text.isEmpty && attachment == null) || thread == null || _sending) {
      return;
    }

    final profile = ref.read(userProfileProvider).valueOrNull;
    final senderName = profile?.fullName.trim().isNotEmpty == true
        ? profile!.fullName.trim()
        : (profile?.email ?? 'SafiPay User');

    setState(() {
      _sending = true;
      _forceScrollOnNextBuild = true;
      _aiQuickReplies = const [];
      _aiNavRoute = null;
    });
    _msgCtrl.clear();
    _pendingAttachment = null;

    try {
      await SupabaseService().sendSupportChatMessage(
        threadId: thread.id,
        senderName: senderName,
        message: text,
        subject: thread.subject,
        attachmentFile: attachment,
      );
      _scrollToBottom();

      final humanOwned = _aiDisabled ||
          thread.status != 'OPEN' ||
          (thread.assignedAdminName?.trim().isNotEmpty ?? false);

      if (!humanOwned && text.isNotEmpty) {
        if (mounted) setState(() => _aiThinking = true);
        try {
          final token =
              SupabaseService().client.auth.currentSession?.accessToken;
          if (token != null && token.isNotEmpty) {
            final aiUrl = Uri.parse(AppConfig.backendApiBaseUrl)
                .resolve('/api/support/ai');
            final aiRes = await http
                .post(
                  aiUrl,
                  headers: {
                    'Authorization': 'Bearer $token',
                    'Content-Type': 'application/json',
                  },
                  body: jsonEncode({
                    'threadId': thread.id,
                    'message': text,
                  }),
                )
                .timeout(const Duration(seconds: 22));
            if (aiRes.statusCode == 200 && mounted) {
              final json = jsonDecode(aiRes.body) as Map<String, dynamic>;
              final aiActive = json['aiActive'] != false;
              final replies = (json['quickReplies'] as List?)
                      ?.whereType<Map<String, dynamic>>()
                      .toList() ??
                  const [];
              final nav = json['navigationRoute']?.toString();
              setState(() {
                _aiDisabled = !aiActive;
                _aiQuickReplies = replies;
                _aiNavRoute = (nav != null && nav.isNotEmpty) ? nav : null;
              });
              _scrollToBottom();
            }
          }
        } catch (_) {
          // Non-blocking: realtime stream still works if AI gateway times out.
        } finally {
          if (mounted) setState(() => _aiThinking = false);
        }
      }
    } catch (e) {
      _msgCtrl.text = text;
      if (mounted) {
        setState(() => _pendingAttachment = attachment);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text(AppLocalizations.localizeSystemMessage(
                  'Failed to send: ${AppException.readable(e)}'))),
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  void dispose() {
    _msgCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final thread = _thread;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(leading: const SafiBackButton(), 
        title: Text(AppLocalizations.tr('Live Concierge Chat')),
        actions: [
          IconButton(
            tooltip: AppLocalizations.tr('Chat History'),
            icon: const Icon(Icons.history_rounded),
            onPressed: _openChatHistorySheet,
          ),
          if (thread != null)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 14),
              child: Center(
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: AppColors.successSoft,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.circle, size: 8, color: AppColors.success),
                      SizedBox(width: 5),
                      Text(
                        AppLocalizations.tr('REALTIME'),
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: AppColors.success,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
      body: SafeArea(
        child: _loadingThread
            ? Center(
                child: CircularProgressIndicator(color: AppColors.primary),
              )
            : _loadError != null || thread == null
                ? Padding(
                    padding: const EdgeInsets.all(24),
                    child: SafiClayContainer(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.cloud_off_rounded,
                              size: 40, color: AppColors.textMuted),
                          const SizedBox(height: 10),
                          Text(
                            _loadError ?? 'Unable to connect to live support.',
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 16),
                          SafiClayButton(
                            label: AppLocalizations.tr('Retry Connection'),
                            onPressed: _initThread,
                          ),
                        ],
                      ),
                    ),
                  )
                : Column(
                    children: [
                      // Live Agent Status Bar (Updates in Realtime when Admin joins!)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                        child: widget.initialThreadOverride != null
                            ? _AgentStatusBanner(thread: thread)
                            : StreamBuilder<SupportChatThreadModel?>(
                                stream: SupabaseService()
                                    .watchSupportThread(thread.id),
                                initialData: thread,
                                builder: (_, snap) {
                                  final live = snap.data ?? thread;
                                  return _AgentStatusBanner(thread: live);
                                },
                              ),
                      ),

                      // Realtime Message Stream
                      Expanded(
                        child: widget.initialThreadOverride != null
                            ? const _EmptyChatWelcome()
                            : StreamBuilder<List<SupportChatMessageModel>>(
                                stream: SupabaseService()
                                    .watchSupportMessages(thread.id),
                                builder: (ctx, snap) {
                                  final msgs = snap.data ?? [];
                                  if (snap.connectionState ==
                                          ConnectionState.waiting &&
                                      msgs.isEmpty) {
                                    return Center(
                                      child: CircularProgressIndicator(
                                        color: AppColors.primary,
                                      ),
                                    );
                                  }
                                  if (msgs.isEmpty) {
                                    _lastMessageCount = 0;
                                    return _EmptyChatWelcome(
                                      onSelectPrompt: _sendQuickMessage,
                                    );
                                  }
                                  if (!_didInitialScroll) {
                                    _didInitialScroll = true;
                                    _lastMessageCount = msgs.length;
                                    _scrollToBottom(jump: true);
                                  } else if (msgs.length > _lastMessageCount) {
                                    final shouldScroll =
                                        _forceScrollOnNextBuild || _isNearBottom;
                                    _lastMessageCount = msgs.length;
                                    if (shouldScroll) {
                                      _forceScrollOnNextBuild = false;
                                      _scrollToBottom();
                                    }
                                  } else {
                                    _lastMessageCount = msgs.length;
                                  }
                                  return ListView.builder(
                                    controller: _scrollCtrl,
                                    keyboardDismissBehavior:
                                        ScrollViewKeyboardDismissBehavior.onDrag,
                                    padding: const EdgeInsets.fromLTRB(
                                        16, 8, 16, 16),
                                    itemCount: msgs.length,
                                    itemBuilder: (_, i) =>
                                        _ChatBubble(message: msgs[i]),
                                  );
                                },
                              ),
                      ),

                      // Message Composer OR Locked Resolved Banner
                      StreamBuilder<SupportChatThreadModel?>(
                        stream: widget.initialThreadOverride != null
                            ? Stream.value(thread)
                            : SupabaseService().watchSupportThread(thread.id),
                        initialData: thread,
                        builder: (context, threadSnap) {
                          final liveThread = threadSnap.data ?? thread;
                          final isLocked = liveThread.status == 'RESOLVED' ||
                              liveThread.status == 'CLOSED';

                          if (isLocked) {
                            return Container(
                              padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                              decoration: BoxDecoration(
                                color: AppColors.surface,
                                border: Border(
                                  top: BorderSide(color: AppColors.border),
                                ),
                                boxShadow: AppShadows.claySurface,
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Row(
                                    children: [
                                      Icon(
                                        Icons.verified_rounded,
                                        color: AppColors.success,
                                        size: 20,
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Text(
                                          AppLocalizations.localizeSystemMessage(
                                              'This support chat was marked ${liveThread.status.toLowerCase()}. Open a new conversation to contact support again.'),
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                            color: AppColors.textSecondary,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 12),
                                  SafiClayButton(
                                    label: AppLocalizations.tr('Start New Support Chat'),
                                    icon: Icons.add_comment_rounded,
                                    onPressed: () => _initThread(forceNew: true),
                                  ),
                                ],
                              ),
                            );
                          }

                            return Container(
                              padding: const EdgeInsets.fromLTRB(12, 10, 12, 14),
                              decoration: BoxDecoration(
                                color: AppColors.surface,
                                border: Border(
                                  top: BorderSide(color: AppColors.border),
                                ),
                                boxShadow: AppShadows.claySurface,
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (_aiThinking)
                                    Padding(
                                      padding: const EdgeInsets.only(bottom: 8),
                                      child: Row(
                                        children: [
                                          SizedBox(
                                            width: 14,
                                            height: 14,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color: AppColors.primary,
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Text(
                                            'Safi AI is analyzing your request...',
                                            style: TextStyle(
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w700,
                                              color: AppColors.primaryDark,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  if (_aiNavRoute != null ||
                                      _aiQuickReplies.isNotEmpty)
                                    Padding(
                                      padding: const EdgeInsets.only(bottom: 8),
                                      child: SingleChildScrollView(
                                        scrollDirection: Axis.horizontal,
                                        child: Row(
                                          children: [
                                            if (_aiNavRoute != null)
                                              Padding(
                                                padding: const EdgeInsets.only(
                                                    right: 8),
                                                child: ActionChip(
                                                  avatar: const Icon(
                                                    Icons.open_in_new_rounded,
                                                    size: 15,
                                                    color: Colors.white,
                                                  ),
                                                  backgroundColor:
                                                      AppColors.primary,
                                                  label: Text(
                                                    'Open ${_aiNavRoute!.replaceAll('/', '').toUpperCase()}',
                                                    style: const TextStyle(
                                                      color: Colors.white,
                                                      fontSize: 11.5,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                    ),
                                                  ),
                                                  onPressed: () =>
                                                      context.push(_aiNavRoute!),
                                                ),
                                              ),
                                            for (final qr in _aiQuickReplies)
                                              Padding(
                                                padding: const EdgeInsets.only(
                                                    right: 8),
                                                child: ActionChip(
                                                  backgroundColor:
                                                      AppColors.secondarySurface,
                                                  label: Text(
                                                    qr['label']?.toString() ??
                                                        '',
                                                    style: TextStyle(
                                                      color:
                                                          AppColors.primaryDark,
                                                      fontSize: 11.5,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                    ),
                                                  ),
                                                  onPressed: () =>
                                                      _sendQuickMessage(
                                                    qr['message']?.toString() ??
                                                        qr['label']
                                                            ?.toString() ??
                                                        '',
                                                  ),
                                                ),
                                              ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  if (_pendingAttachment != null) ...[
                                  Container(
                                    margin: const EdgeInsets.only(bottom: 8),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 8,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.secondarySurface,
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                    child: Row(
                                      children: [
                                        Icon(
                                          Icons.attachment_rounded,
                                          size: 16,
                                          color: AppColors.primaryDark,
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            _pendingAttachment!.path
                                                .split('/')
                                                .last,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w700,
                                              color: AppColors.primaryDark,
                                            ),
                                          ),
                                        ),
                                        GestureDetector(
                                          onTap: () => setState(
                                            () => _pendingAttachment = null,
                                          ),
                                          child: Icon(
                                            Icons.close_rounded,
                                            size: 18,
                                            color: AppColors.error,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                                Row(
                                  children: [
                                    IconButton(
                                      onPressed:
                                          _sending ? null : _pickAttachment,
                                      tooltip: AppLocalizations.tr('Attach image or file'),
                                      icon: Icon(
                                        Icons.attach_file_rounded,
                                        color: AppColors.primaryDark,
                                      ),
                                    ),
                                    Expanded(
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 14),
                                        decoration: BoxDecoration(
                                          color: AppColors.background,
                                          borderRadius:
                                              BorderRadius.circular(20),
                                          border: Border.all(
                                              color: AppColors.border),
                                        ),
                                        child: TextField(
                                          controller: _msgCtrl,
                                          textInputAction: TextInputAction.send,
                                          onSubmitted: (_) => _send(),
                                          decoration: InputDecoration(
                                            hintText:
                                                AppLocalizations.tr('Write your message or attach file...'),
                                            border: InputBorder.none,
                                            enabledBorder: InputBorder.none,
                                            focusedBorder: InputBorder.none,
                                            filled: false,
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    GestureDetector(
                                      onTap: _sending ? null : _send,
                                      child: Container(
                                        width: 48,
                                        height: 48,
                                        decoration: BoxDecoration(
                                          gradient: AppColors.primaryGradient,
                                          shape: BoxShape.circle,
                                          boxShadow:
                                              AppShadows.clayPrimaryButton,
                                        ),
                                        child: _sending
                                            ? Padding(
                                                padding: const EdgeInsets.all(13),
                                                child:
                                                    CircularProgressIndicator(
                                                  strokeWidth: 2,
                                                  color: AppColors.onPrimary,
                                                ),
                                              )
                                            : Icon(
                                                Icons.send_rounded,
                                                color: AppColors.onPrimary,
                                                size: 20,
                                              ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ],
                  ),
      ),
    );
  }
}

class _AgentStatusBanner extends StatelessWidget {
  final SupportChatThreadModel thread;

  const _AgentStatusBanner({required this.thread});

  @override
  Widget build(BuildContext context) {
    final adminName = thread.assignedAdminName?.trim();
    final hasAdmin = adminName != null && adminName.isNotEmpty;

    return SafiClayContainer(
      radius: 20,
      color: hasAdmin ? AppColors.successSoft : AppColors.secondarySurface,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: hasAdmin ? AppColors.success : AppColors.primary,
              shape: BoxShape.circle,
            ),
            child: Icon(
              hasAdmin ? Icons.support_agent_rounded : Icons.schedule_rounded,
              color: hasAdmin ? Colors.white : AppColors.onPrimary,
              size: 18,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  hasAdmin
                      ? '$adminName joined • Safi AI paused'
                      : 'Safi AI • Intelligent Financial Support (24/7)',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 13.5,
                    color: AppColors.textPrimary,
                  ),
                ),
                Text(
                  hasAdmin
                      ? 'Assigned Specialist • Real-time encrypted chat'
                      : 'Admins are notified immediately via Telegram when you message.',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          SafiStatusBadge.fromStatus(thread.status),
        ],
      ),
    );
  }
}

class _EmptyChatWelcome extends StatelessWidget {
  final ValueChanged<String>? onSelectPrompt;
  const _EmptyChatWelcome({this.onSelectPrompt});

  static const _categories = [
    (
      title: 'Cards & Visa',
      subtitle: 'Manage your card and payments',
      icon: Icons.credit_card_rounded,
      prompt: 'I need help with my SafiPay Visa card',
    ),
    (
      title: 'Wallets & Balance',
      subtitle: 'Deposits, withdrawals and transfers',
      icon: Icons.account_balance_wallet_outlined,
      prompt: 'Explain my USD Card Wallet vs Crypto Vault and Load/Unload',
    ),
    (
      title: 'Identity Verification',
      subtitle: 'KYC and account verification',
      icon: Icons.verified_user_outlined,
      prompt: 'Check my KYC identity verification status',
    ),
    (
      title: 'TopUp, eSIM & Gift Cards',
      subtitle: 'Digital products and orders',
      icon: Icons.phone_android_rounded,
      prompt: 'I have a question about Safi TopUp, eSIM, or Gift Cards',
    ),
    (
      title: 'Transactions & Payments',
      subtitle: 'Track a payment or report an issue',
      icon: Icons.receipt_long_rounded,
      prompt: 'Check my recent transactions and payment status',
    ),
    (
      title: 'Security & Account',
      subtitle: 'Protect or recover your account',
      icon: Icons.shield_outlined,
      prompt: 'I need help with account security',
    ),
    (
      title: 'Talk to a Human Agent',
      subtitle: 'Connect with our support team',
      icon: Icons.support_agent_rounded,
      prompt: 'I want to talk to a human agent',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
      children: [
        SafiClayContainer(
          radius: 22,
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.smart_toy_rounded,
                  color: Colors.white,
                  size: 24,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Text(
                          'Safi AI',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 15.5,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: AppColors.successSoft,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            '● AI Support · 24/7',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: AppColors.success,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      "Hello! Welcome to SafiPay. I'm Safi AI, your intelligent financial support assistant. How can I help you today?",
                      style: TextStyle(
                        fontSize: 12.5,
                        color: AppColors.textSecondary,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        for (final cat in _categories) ...[
          SafiClayContainer(
            radius: 18,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            onTap: () => onSelectPrompt?.call(cat.prompt),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: AppColors.secondarySurface,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(cat.icon, color: AppColors.primaryDark, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        cat.title,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 13.5,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        cat.subtitle,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.chevron_right_rounded,
                  color: AppColors.textMuted,
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
        ],
      ],
    );
  }
}

class _ChatBubble extends StatelessWidget {
  final SupportChatMessageModel message;

  const _ChatBubble({required this.message});

  @override
  Widget build(BuildContext context) {
    if (message.senderRole == 'SYSTEM') {
      return Center(
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 8),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: AppColors.secondarySurface,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Text(
            message.message,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: AppColors.primaryDark,
            ),
          ),
        ),
      );
    }

    final isUser = message.senderRole == 'USER';
    return Align(
      alignment: isUser
          ? AlignmentDirectional.centerEnd
          : AlignmentDirectional.centerStart,
      child: Container(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.78,
        ),
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        decoration: BoxDecoration(
          gradient: isUser
              ? AppColors.primaryGradient
              : null,
          color: isUser ? null : AppColors.surface,
          borderRadius: BorderRadiusDirectional.only(
            topStart: const Radius.circular(20),
            topEnd: const Radius.circular(20),
            bottomStart: Radius.circular(isUser ? 20 : 6),
            bottomEnd: Radius.circular(isUser ? 6 : 20),
          ),
          boxShadow:
              isUser ? AppShadows.clayPrimaryButton : AppShadows.claySurface,
        ),
        child: Column(
          crossAxisAlignment:
              isUser ? CrossAxisAlignment.end : CrossAxisAlignment.start,
          children: [
            if (!isUser) ...[
              Text(
                '${message.senderName} • ${AppLocalizations.tr('Admin')}',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(height: 3),
            ],
            if (message.hasAttachment) ...[
              Builder(
                builder: (_) {
                  final viewUrl = SupabaseService()
                      .getSignedR2ViewUrl(message.attachmentR2Key);
                  final isImage = (message.attachmentMime ?? '')
                          .startsWith('image/') ||
                      (message.attachmentName ?? '')
                          .toLowerCase()
                          .endsWith('.jpg') ||
                      (message.attachmentName ?? '')
                          .toLowerCase()
                          .endsWith('.png') ||
                      (message.attachmentName ?? '')
                          .toLowerCase()
                          .endsWith('.jpeg');
                  if (viewUrl != null && isImage) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Image.network(
                          viewUrl,
                          width: 210,
                          height: 150,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => Text(
                            '${AppLocalizations.tr('Attachment')}: ${message.attachmentName ?? AppLocalizations.tr('Image')}',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: isUser
                                  ? AppColors.onPrimary.withValues(alpha: 0.78)
                                  : AppColors.primary,
                            ),
                          ),
                        ),
                      ),
                    );
                  }
                  return Container(
                    margin: const EdgeInsets.only(bottom: 6),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: isUser
                          ? AppColors.onPrimary.withValues(alpha: 0.14)
                          : AppColors.secondarySurface,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.insert_drive_file_outlined,
                          size: 15,
                          color: isUser
                              ? AppColors.onPrimary
                              : AppColors.primaryDark,
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            message.attachmentName ??
                                AppLocalizations.tr('Attached File'),
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: isUser
                                  ? AppColors.onPrimary
                                  : AppColors.primaryDark,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ],
            Text(
              message.message,
              style: TextStyle(
                fontSize: 13.5,
                color: isUser ? AppColors.onPrimary : AppColors.textPrimary,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              AppFormatters.shortDate(message.createdAt),
              style: TextStyle(
                fontSize: 10,
                color: isUser
                    ? AppColors.onPrimary.withValues(alpha: 0.74)
                    : AppColors.textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Screen 73: Submit Support Ticket (Claymorphic)
class SupportTicketScreen extends ConsumerStatefulWidget {
  const SupportTicketScreen({super.key});

  @override
  ConsumerState<SupportTicketScreen> createState() =>
      _SupportTicketScreenState();
}

class _SupportTicketScreenState extends ConsumerState<SupportTicketScreen> {
  final _formKey = GlobalKey<FormState>();
  final _subjectCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _picker = ImagePicker();
  String _category = 'GENERAL';
  File? _attachmentFile;
  bool _submitting = false;
  String? _error;

  Future<void> _pickTicketFile() async {
    try {
      final picked = await _picker.pickMedia(imageQuality: 85);
      if (picked != null && mounted) {
        setState(() => _attachmentFile = File(picked.path));
      }
    } catch (_) {
      final img = await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
      );
      if (img != null && mounted) {
        setState(() => _attachmentFile = File(img.path));
      }
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _submitting = true;
      _error = null;
    });

    try {
      await SupabaseService().createSupportTicket(
        subject: _subjectCtrl.text.trim(),
        category: _category,
        description: _descCtrl.text.trim(),
        attachmentFile: _attachmentFile,
      );
      ref.invalidate(supportTicketsProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.tr('Support ticket submitted!')),
          backgroundColor: AppColors.success,
        ),
      );
      context.pop();
    } catch (e) {
      setState(() => _error = AppException.readable(e));
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  void dispose() {
    _subjectCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  static const _ticketCategories = <Map<String, dynamic>>[
    {
      'id': 'GENERAL',
      'label': 'General Inquiry',
      'subtitle': 'Questions about your account or app features',
      'icon': Icons.help_outline_rounded,
    },
    {
      'id': 'KYC',
      'label': 'Identity Verification (KYC)',
      'subtitle': 'Document scan, selfie or address appeal status',
      'icon': Icons.verified_user_outlined,
    },
    {
      'id': 'CARDS',
      'label': 'Virtual Visa Card',
      'subtitle': 'Card issuance, 60-day policy, PAN/CVV or freeze',
      'icon': Icons.credit_card_rounded,
    },
    {
      'id': 'DEPOSITS',
      'label': 'Crypto Deposits',
      'subtitle': 'USDT / USDC TRC20, BEP20 or ERC20 confirmations',
      'icon': Icons.account_balance_wallet_outlined,
    },
    {
      'id': 'TRANSFERS',
      'label': 'Transfers & Visa Direct',
      'subtitle': 'P2P sends, payment requests or card payouts',
      'icon': Icons.swap_horiz_rounded,
    },
    {
      'id': 'SECURITY',
      'label': 'Account Security',
      'subtitle': 'Login activity, PIN, biometrics or suspicious alert',
      'icon': Icons.shield_outlined,
    },
  ];

  void _openCategorySheet() {
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(ctx).size.height * 0.78,
        ),
        padding: EdgeInsets.fromLTRB(
          20,
          14,
          20,
          26 + MediaQuery.of(ctx).padding.bottom,
        ),
        decoration: BoxDecoration(
          color: AppColors.background,
          borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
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
            const SizedBox(height: 16),
            Text(
              AppLocalizations.tr('Select Ticket Category'),
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            const SizedBox(height: 4),
            Text(
              AppLocalizations.tr('Choose the department best suited to assist you.'),
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 16),
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: _ticketCategories.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (_, idx) {
                  final item = _ticketCategories[idx];
                  final id = item['id'] as String;
                  final selected = _category == id;
                  return GestureDetector(
                    onTap: () {
                      setState(() => _category = id);
                      Navigator.pop(ctx);
                    },
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        gradient: selected
                            ? AppColors.primaryGradient
                            : AppColors.secondaryGradient,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: selected
                              ? AppColors.primary.withValues(alpha: 0.45)
                              : AppColors.border,
                        ),
                        boxShadow: selected
                            ? AppShadows.clayPrimaryButton
                            : AppShadows.claySurface,
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: selected
                                  ? AppColors.onPrimary.withValues(alpha: 0.16)
                                  : AppColors.secondarySurface,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(
                              item['icon'] as IconData,
                              color: selected
                                  ? AppColors.onPrimary
                                  : AppColors.primaryDark,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  AppLocalizations.tr(item['label'] as String),
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 13.5,
                                    color: selected
                                        ? AppColors.onPrimary
                                        : AppColors.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  AppLocalizations.tr(item['subtitle'] as String),
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: selected
                                        ? AppColors.onPrimary.withValues(alpha: 0.85)
                                        : AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Icon(
                            selected
                                ? Icons.check_circle_rounded
                                : AppLocalizations.chevronForward(context),
                            color: selected
                                ? AppColors.onPrimary
                                : AppColors.textMuted,
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final activeCat = _ticketCategories.firstWhere(
      (c) => c['id'] == _category,
      orElse: () => _ticketCategories.first,
    );

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(leading: const SafiBackButton(), title: Text(AppLocalizations.tr('Submit a Ticket'))),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SafiClayContainer(
                  radius: 26,
                  padding: const EdgeInsets.all(18),
                  child: Row(
                    children: [
                      Container(
                        width: 46,
                        height: 46,
                        decoration: BoxDecoration(
                          gradient: AppColors.primaryGradient,
                          borderRadius: BorderRadius.circular(15),
                          boxShadow: AppShadows.clayPrimaryButton,
                        ),
                        child: Icon(
                          Icons.confirmation_number_outlined,
                          color: AppColors.onPrimary,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              AppLocalizations.tr('Priority Support Desk'),
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 16,
                              ),
                            ),
                            SizedBox(height: 2),
                            Text(
                              AppLocalizations.tr('Routed directly to SafiPay compliance & operations specialists.'),
                              style: TextStyle(
                                fontSize: 12,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                if (_error != null) ...[
                  SafiErrorBanner(message: _error!),
                  const SizedBox(height: 16),
                ],

                SafiClayContainer(
                  radius: 28,
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AppLocalizations.tr('CATEGORY'),
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textMuted,
                          letterSpacing: 0.7,
                        ),
                      ),
                      const SizedBox(height: 8),
                      GestureDetector(
                        onTap: _openCategorySheet,
                        child: Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: AppColors.secondarySurface,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                              color: AppColors.primary.withValues(alpha: 0.45),
                              width: 1.4,
                            ),
                            boxShadow: AppShadows.claySurface,
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 36,
                                height: 36,
                                decoration: BoxDecoration(
                                  color: AppColors.secondarySurface,
                                  borderRadius: BorderRadius.circular(11),
                                ),
                                child: Icon(
                                  activeCat['icon'] as IconData,
                                  color: AppColors.primaryDark,
                                  size: 19,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  activeCat['label'] as String,
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 14,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                              ),
                              Icon(
                                Icons.keyboard_arrow_down_rounded,
                                color: AppColors.primaryDark,
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),

                      Text(
                        AppLocalizations.tr('SUBJECT'),
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textMuted,
                          letterSpacing: 0.7,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 4),
                        decoration: BoxDecoration(
                          color: AppColors.secondarySurface,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: TextFormField(
                          controller: _subjectCtrl,
                          validator: (v) =>
                              AppValidators.requiredField(v, label: AppLocalizations.tr('Subject')),
                          decoration: InputDecoration(
                            hintText: AppLocalizations.tr('Brief summary of your inquiry'),
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            filled: false,
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),

                      Text(
                        AppLocalizations.tr('ISSUE DESCRIPTION'),
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textMuted,
                          letterSpacing: 0.7,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppColors.secondarySurface,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: TextFormField(
                          controller: _descCtrl,
                          maxLines: 5,
                          validator: (v) => AppValidators.requiredField(v,
                              label: AppLocalizations.tr('Description')),
                          decoration: InputDecoration(
                            hintText:
                                AppLocalizations.tr('Provide details, dates, card last 4 digits, or transaction references...'),
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            filled: false,
                            contentPadding: EdgeInsets.zero,
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),

                      Text(
                        AppLocalizations.tr('ATTACHMENT (OPTIONAL SCREENSHOT OR FILE)'),
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textMuted,
                          letterSpacing: 0.7,
                        ),
                      ),
                      const SizedBox(height: 8),
                      GestureDetector(
                        onTap: _pickTicketFile,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 14),
                          decoration: BoxDecoration(
                            color: AppColors.secondarySurface,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                              color: _attachmentFile != null
                                  ? AppColors.primary
                                  : AppColors.border,
                            ),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 36,
                                height: 36,
                                decoration: BoxDecoration(
                                  color: AppColors.secondarySurface,
                                  borderRadius: BorderRadius.circular(11),
                                ),
                                child: Icon(
                                  Icons.attach_file_rounded,
                                  color: AppColors.primaryDark,
                                  size: 18,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  _attachmentFile != null
                                      ? _attachmentFile!.path.split('/').last
                                      : 'Tap to attach photo or proof document',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: _attachmentFile != null
                                        ? AppColors.primaryDark
                                        : AppColors.textSecondary,
                                  ),
                                ),
                              ),
                              if (_attachmentFile != null)
                                GestureDetector(
                                  onTap: () =>
                                      setState(() => _attachmentFile = null),
                                  child: Icon(Icons.close_rounded,
                                      size: 18, color: AppColors.error),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 22),

                SafiClayButton(
                  label: AppLocalizations.tr('Submit Support Ticket'),
                  icon: Icons.send_rounded,
                  isLoading: _submitting,
                  onPressed: _submit,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
