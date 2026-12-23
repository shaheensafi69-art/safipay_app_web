import 'dart:async';
import 'dart:math';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show FileOptions;
import '../../app/router/app_router.dart';
import '../../core/api/supabase_service.dart';
import '../../core/notifications/push_notification_service.dart';
import '../../core/security/app_security.dart';
import '../../core/security/account_notice_status.dart';
import '../../features/cards/presentation/three_ds_challenge_screen.dart';
import '../../shared/models/models.dart';

import '../../app/localization/app_localizations.dart';
import '../../app/theme/app_theme.dart';
import '../../shared/widgets/app_back_navigation_scope.dart';

class AccountNoticeShell extends StatefulWidget {
  final Widget child;
  const AccountNoticeShell({super.key, required this.child});
  @override
  State<AccountNoticeShell> createState() => _AccountNoticeShellState();
}

class _AccountNoticeShellState extends State<AccountNoticeShell>
    with WidgetsBindingObserver {
  Timer? _timer;
  bool _loading = false;
  final Set<String> _shown3dsChallengeIds = <String>{};
  bool _is3dsSheetOpen = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    AppSecurity.sessionChanges.addListener(_refresh);
    PushNotificationService.instance.foregroundMessages
        .addListener(_onForegroundPush);
    _refresh();
    _timer = Timer.periodic(const Duration(seconds: 5), (_) => _refresh());
  }

  void _onForegroundPush() {
    final user = SupabaseService().currentUser;
    if (user != null && AppSecurity.isSessionUnlocked) {
      unawaited(_checkPendingThreeDsChallenges(user.id));
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  Future<void> _refresh() async {
    if (_loading) return;
    final service = SupabaseService();
    final user = service.currentUser;
    if (user == null || !AppSecurity.isSessionUnlocked) {
      if (mounted) {
        AccountNoticeStatus.instance.update(frozen: false, pending: false);
      }
      return;
    }
    _loading = true;
    try {
      final profile = await service.client
          .from('profiles')
          .select('is_blacklisted, blacklist_reason, restriction_instructions')
          .eq('id', user.id)
          .maybeSingle();
      if (mounted && service.currentUser?.id == user.id) {
        AccountNoticeStatus.instance.update(
          frozen: profile?['is_blacklisted'] == true,
          reason: profile?['blacklist_reason']?.toString(),
        );
      }
      // Optional notices must never prevent the restriction banner from updating.
      try {
        final requests = await service.client
            .from('account_proof_requests')
            .select('id')
            .eq('user_id', user.id)
            .eq('status', 'REQUESTED')
            .limit(1);
        if (mounted && service.currentUser?.id == user.id) {
          AccountNoticeStatus.instance.update(
            pending: requests.isNotEmpty,
            reason: AccountNoticeStatus.instance.reason,
          );
        }
      } catch (_) {}
      await _checkPendingThreeDsChallenges(user.id);
      unawaited(PushNotificationService.instance.ensureRegistered());
    } catch (_) {
      // Keep the last known restriction while the connection is unavailable.
    } finally {
      _loading = false;
    }
  }

  Future<void> _checkPendingThreeDsChallenges(String userId) async {
    if (_is3dsSheetOpen || !mounted) return;
    final service = SupabaseService();
    if (service.currentUser?.id != userId || !AppSecurity.isSessionUnlocked) {
      return;
    }
    try {
      final challenges = await service.getThreeDsChallenges();
      ThreeDsChallengeModel? pending;
      for (final c in challenges) {
        if (c.decision.toUpperCase() == 'PENDING' &&
            !c.isExpired &&
            !_shown3dsChallengeIds.contains(c.id)) {
          pending = c;
          break;
        }
      }
      if (pending == null || _is3dsSheetOpen || !mounted) return;
      final navCtx = AppRouter.rootNavigatorKey.currentContext;
      if (navCtx == null || !navCtx.mounted) return;

      String last4 = '••••';
      try {
        final cards = await service.getVirtualCards();
        for (final card in cards) {
          if (card.id == pending.cardId || card.ktapCardId == pending.ktapCardId) {
            last4 = card.last4;
            break;
          }
        }
      } catch (_) {}

      if (!navCtx.mounted || _is3dsSheetOpen) return;
      _shown3dsChallengeIds.add(pending.id);
      _is3dsSheetOpen = true;
      await Navigator.of(navCtx, rootNavigator: true).push(
        MaterialPageRoute<void>(
          fullscreenDialog: true,
          builder: (_) => ThreeDsChallengeScreen(
            challenge: pending!,
            cardLast4: last4,
          ),
        ),
      );
    } catch (_) {
      // Non-blocking 3DS challenge check
    } finally {
      _is3dsSheetOpen = false;
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    AppSecurity.sessionChanges.removeListener(_refresh);
    PushNotificationService.instance.foregroundMessages
        .removeListener(_onForegroundPush);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Inline dashboard notice, placed beneath the profile header.
class HomeAccountNotice extends StatelessWidget {
  const HomeAccountNotice({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AccountNoticeStatus.instance,
      builder: (context, _) {
        final status = AccountNoticeStatus.instance;
        if (!status.frozen && !status.pending) return const SizedBox.shrink();
        final frozen = status.frozen;
        final ink = frozen ? AppColors.error : AppColors.warning;
        return Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Material(
            color: frozen ? AppColors.errorSoft : AppColors.warningSoft,
            borderRadius: BorderRadius.circular(20),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => AppRouter.router
                  .go(frozen ? '/account/appeal' : '/account/requests'),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                child: Row(children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                        color: (frozen ? AppColors.error : AppColors.warning)
                            .withValues(alpha: 0.16),
                        shape: BoxShape.circle),
                    child: Icon(
                        frozen
                            ? Icons.lock_outline_rounded
                            : Icons.description_outlined,
                        color: ink,
                        size: 21),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                      child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                          AppLocalizations.tr(
                              frozen ? 'Account restricted' : 'Document requested'),
                          style: TextStyle(
                              color: ink,
                              fontWeight: FontWeight.w800,
                              fontSize: 15)),
                      const SizedBox(height: 3),
                      Text(
                          AppLocalizations.tr(
                              frozen ? 'View details & appeal' : 'Review request'),
                          style: TextStyle(
                              color: ink,
                              fontWeight: FontWeight.w600,
                              fontSize: 12)),
                    ],
                  )),
                  Icon(AppLocalizations.chevronForward(context), color: ink),
                ]),
              ),
            ),
          ),
        );
      },
    );
  }
}

class AccountProofRequestsScreen extends StatefulWidget {
  const AccountProofRequestsScreen({super.key});
  @override
  State<AccountProofRequestsScreen> createState() =>
      _AccountProofRequestsScreenState();
}

class _AccountProofRequestsScreenState
    extends State<AccountProofRequestsScreen> {
  List<Map<String, dynamic>> _requests = [];
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final service = SupabaseService();
      final user = service.currentUser;
      if (user == null) return;
      final rows = await service.client
          .from('account_proof_requests')
          .select()
          .eq('user_id', user.id)
          .order('created_at', ascending: false);
      if (mounted) {
        setState(() => _requests = List<Map<String, dynamic>>.from(rows));
      }
    } catch (_) {
      if (mounted) {
        setState(() =>
            _error = 'Unable to load document requests. Please try again.');
      }
    }
  }

  Future<void> _upload(String id) async {
    try {
      final file = await openFile(acceptedTypeGroups: [
        XTypeGroup(
            label: AppLocalizations.tr('Documents'),
            extensions: ['pdf', 'jpg', 'jpeg', 'png', 'webp'])
      ]);
      if (file == null || !mounted) return;
      if (await file.length() > 15 * 1024 * 1024) {
        if (mounted) {
          setState(() => _error = 'Choose a document smaller than 15 MB.');
        }
        return;
      }
      final type = switch (file.name.split('.').last.toLowerCase()) {
        'pdf' => 'application/pdf',
        'png' => 'image/png',
        'webp' => 'image/webp',
        _ => 'image/jpeg',
      };
      if (mounted) {
        setState(() {
          _busy = true;
          _error = null;
        });
      }
      await SupabaseService().submitTransactionProof(
          requestId: id, bytes: await file.readAsBytes(), contentType: type);
      await _load();
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Document upload failed. Please try again.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(leading: const SafiBackButton(), title: Text(AppLocalizations.tr('Document requests'))),
        body: ListView(padding: const EdgeInsets.all(20), children: [
          if (_error != null)
            Text(_error!, style: const TextStyle(color: Colors.red)),
          if (_requests.isEmpty) Text(AppLocalizations.tr('No document requests.')),
          for (final request in _requests)
            Card(
              child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                          '${AppLocalizations.tr('Transaction')} ${request['transaction_reference']}',
                          style: const TextStyle(fontWeight: FontWeight.bold)),
                      const SizedBox(height: 8),
                      Text(request['instructions']?.toString() ?? ''),
                      const SizedBox(height: 8),
                      Text(
                          '${AppLocalizations.tr('Status')}: ${AppLocalizations.localizeStatus(request['status']?.toString() ?? '')}'),
                      if (request['status'] == 'REQUESTED')
                        FilledButton(
                            onPressed: _busy
                                ? null
                                : () => _upload(request['id'].toString()),
                            child: Text(AppLocalizations.tr('Upload document'))),
                    ],
                  )),
            ),
        ]),
      );
}

class AccountRestrictionAppealScreen extends StatefulWidget {
  const AccountRestrictionAppealScreen({super.key});
  @override
  State<AccountRestrictionAppealScreen> createState() =>
      _AccountRestrictionAppealScreenState();
}

class _AccountRestrictionAppealScreenState
    extends State<AccountRestrictionAppealScreen> {
  final _explanation = TextEditingController();
  XFile? _file;
  List<Map<String, dynamic>> _appeals = [];
  bool _busy = false;
  String? _message;
  String? _reason;
  String? _instructions;
  List<Map<String, dynamic>> _topics = [];

  String _topicLabel(String topic) =>
      const {
        'TRANSACTION': 'Transaction review',
        'IDENTITY': 'Identity verification',
        'SECURITY': 'Account security',
        'SOURCE_OF_FUNDS': 'Source of funds',
        'COMPLIANCE': 'Compliance review',
        'OTHER': 'Other concern',
      }[topic] ??
      'Account review';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _explanation.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final service = SupabaseService();
      final user = service.currentUser;
      if (user == null) return;
      final profile = await service.client
          .from('profiles')
          .select('blacklist_reason,restriction_instructions')
          .eq('id', user.id)
          .maybeSingle();
      final rows = await service.client
          .from('account_restriction_appeals')
          .select('id,explanation,status,review_note,created_at')
          .eq('user_id', user.id)
          .order('created_at', ascending: false);
      final topics = await service.client
          .from('account_restriction_topics')
          .select('topic,transaction_source,transaction_id')
          .eq('user_id', user.id);
      if (mounted) {
        setState(() {
          _reason = profile?['blacklist_reason']?.toString();
          _instructions = profile?['restriction_instructions']?.toString();
          _appeals = List<Map<String, dynamic>>.from(rows);
          _topics = List<Map<String, dynamic>>.from(topics);
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _message = 'Unable to load appeals. Please try again.');
      }
    }
  }

  Future<void> _pick() async {
    final file = await openFile(acceptedTypeGroups: [
      XTypeGroup(
          label: AppLocalizations.tr('Evidence'), extensions: ['pdf', 'jpg', 'jpeg', 'png', 'webp'])
    ]);
    if (file == null) return;
    if (await file.length() > 15 * 1024 * 1024) {
      if (mounted) setState(() => _message = 'File must be 15 MB or smaller.');
      return;
    }
    if (mounted) {
      setState(() {
        _file = file;
        _message = null;
      });
    }
  }

  Future<void> _submit() async {
    final explanation = _explanation.text.trim();
    if (explanation.length < 10 || explanation.length > 4000) {
      setState(() => _message = 'Enter between 10 and 4000 characters.');
      return;
    }
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final service = SupabaseService();
      final user = service.currentUser;
      if (user == null) throw StateError('Not signed in');
      String? key;
      if (_file != null) {
        final ext = _file!.name.split('.').last.toLowerCase();
        final mime = {
          'pdf': 'application/pdf',
          'jpg': 'image/jpeg',
          'jpeg': 'image/jpeg',
          'png': 'image/png',
          'webp': 'image/webp'
        }[ext];
        if (mime == null) throw StateError('Unsupported file');
        key =
            '${user.id}/${DateTime.now().microsecondsSinceEpoch}-${Random.secure().nextInt(1 << 32)}.$ext';
        await service.client.storage
            .from('account-appeal-evidence')
            .uploadBinary(key, await _file!.readAsBytes(),
                fileOptions: FileOptions(contentType: mime));
      }
      await service.client.rpc('submit_restriction_appeal', params: {
        'p_explanation': explanation,
        'p_object_key': key,
      });
      if (mounted) {
        setState(() {
          _file = null;
          _explanation.clear();
          _message = 'Your appeal has been submitted for review.';
        });
      }
      await _load();
    } catch (_) {
      if (mounted) {
        setState(() => _message =
            'Unable to submit. Check for an existing pending appeal and try again.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pending = _appeals.any((a) => a['status'] == 'PENDING');
    return Scaffold(
      appBar: AppBar(
          title: Text(AppLocalizations.tr('Account appeal')),
          leading: BackButton(onPressed: () => AppRouter.router.go('/home'))),
      body: ListView(padding: const EdgeInsets.all(20), children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
              color: AppColors.errorSoft,
              borderRadius: BorderRadius.circular(24)),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(Icons.lock_person_outlined,
                color: AppColors.error, size: 32),
            const SizedBox(height: 12),
            Text(AppLocalizations.tr('Account restriction details'),
                style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: AppColors.error)),
            if (_reason != null) ...[const SizedBox(height: 8), Text(_reason!)],
            if (_instructions != null) ...[
              const SizedBox(height: 8),
              Text(_instructions!)
            ],
            if (_topics.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text(AppLocalizations.tr('Review topics'),
                  style: TextStyle(fontWeight: FontWeight.w800)),
              for (final topic in _topics)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                      '• ${_topicLabel(topic['topic'].toString())}${topic['transaction_id'] != null ? ' · ${topic['transaction_id']}' : ''}',
                      style: TextStyle(color: AppColors.error)),
                ),
              if (_topics.any((topic) => topic['transaction_id'] != null))
                TextButton.icon(
                  onPressed: () => AppRouter.router.go('/transactions'),
                  icon: const Icon(Icons.receipt_long_outlined),
                  label: Text(AppLocalizations.tr('View reviewed transactions')),
                ),
            ],
          ]),
        ),
        const SizedBox(height: 24),
        Text(AppLocalizations.tr('Submit an appeal'),
            style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        if (pending)
          Text(AppLocalizations.tr('Your appeal is awaiting review.'))
        else ...[
          TextField(
              controller: _explanation,
              maxLines: 5,
              maxLength: 4000,
              decoration: InputDecoration(
                  labelText: AppLocalizations.tr('Explain your situation'),
                  border: OutlineInputBorder())),
          OutlinedButton.icon(
              onPressed: _busy ? null : _pick,
              icon: const Icon(Icons.attach_file),
              label: Text(
                  _file?.name ?? AppLocalizations.tr('Attach evidence (optional)'))),
          if (_file != null)
            TextButton(
                onPressed: () => setState(() => _file = null),
                child: Text(AppLocalizations.tr('Remove attachment'))),
          FilledButton(
              onPressed: _busy ? null : _submit,
              child: Text(AppLocalizations.tr(_busy ? 'Submitting…' : 'Submit appeal'))),
        ],
        if (_message != null)
          Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(_message!)),
        const SizedBox(height: 24),
        Text(AppLocalizations.tr('Appeal history'),
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
        for (final appeal in _appeals)
          Card(
              child: ListTile(
                  title: Text('${appeal['status']}'),
                  subtitle: Text([
                    appeal['explanation'],
                    if (appeal['review_note'] != null) appeal['review_note']
                  ].join('\n')))),
      ]),
    );
  }
}
