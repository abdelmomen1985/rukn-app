import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../core/api.dart';
import '../core/theme.dart';
import '../l10n/i18n.dart';
import '../services/push_service.dart';
import '../state/auth_state.dart';
import '../widgets/common.dart';

/// Profile → Notifications: per-phone toggles for the order pushes and «إرسال إشعار تجريبي»,
/// like the staff app's «المزيد» sheet. The toggles live on the server, per device
/// (`/store/customer-devices/me`).
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  final _push = PushService.instance;
  bool _loading = true;
  bool _failed = false;
  bool _permitted = false;
  bool _serverConfigured = true;
  bool _sending = false;
  List<Map<String, dynamic>> _categories = const [];
  String? _customerId;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final id = context.watch<AuthState>().customer?.id;
    if (id != _customerId) {
      _customerId = id;
      _load();
    }
  }

  void _apply(Map<String, dynamic> view) {
    _serverConfigured = view['push_configured'] != false;
    _categories = asList(view['categories']).map(asMap).toList();
  }

  Future<void> _load() async {
    if (!_push.enabled || _customerId == null) {
      setState(() => _loading = false);
      return;
    }
    final lang = context.i18nRead.lang;
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      _permitted = await _push.permitted();
      // Registration may still be on its way (first launch after sign-in).
      await _push.sync(customerId: _customerId, locale: lang);
      _apply(await _push.settings());
    } catch (_) {
      _failed = true;
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _toggle(String key, bool on) async {
    final before = _categories;
    setState(() => _categories = [
          for (final c in _categories) c['key'] == key ? {...c, 'enabled': on} : c,
        ]);
    try {
      final view = await _push.setCategory(key, on);
      if (mounted) setState(() => _apply(view));
    } catch (_) {
      if (!mounted) return;
      setState(() => _categories = before);
      _snack(context.i18nRead.t('genericError'));
    }
  }

  Future<void> _test() async {
    final i18n = context.i18nRead;
    setState(() => _sending = true);
    try {
      await _push.sendTest();
      _snack(i18n.t('notificationsTestSent'));
    } on MedusaError catch (e) {
      _snack(e.status == 503 ? i18n.t('notificationsServerOff') : i18n.t('genericError'));
    } catch (_) {
      _snack(i18n.t('genericError'));
    }
    if (mounted) setState(() => _sending = false);
  }

  Future<void> _allow() async {
    final ok = await _push.requestPermission();
    if (!mounted) return;
    if (!ok) _snack(context.i18nRead.t('notificationsBlockedHint'));
    _load();
  }

  void _snack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    final i18n = context.i18n;
    return Scaffold(
      appBar: AppBar(title: Text(i18n.t('notifications'))),
      body: _body(i18n),
    );
  }

  Widget _body(I18n i18n) {
    if (!_push.enabled) {
      return MessageState(
        icon: Icons.notifications_off_outlined,
        title: i18n.t('notificationsUnavailable'),
        subtitle: i18n.t('notificationsUnavailableSubtitle'),
      );
    }
    if (_customerId == null) {
      return MessageState(
        icon: Icons.notifications_none,
        title: i18n.t('notificationsSignIn'),
        subtitle: i18n.t('notificationsSignInSubtitle'),
        actionLabel: i18n.t('signIn'),
        action: () => context.push('/auth'),
      );
    }
    if (_loading) return const LoadingView();
    if (_failed) return ErrorView(onRetry: _load);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (!_permitted) ...[
          CardBox(
            color: AppColors.primary.withValues(alpha: 0.12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(i18n.t('notificationsBlocked'), style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Text(i18n.t('notificationsBlockedHint'), style: const TextStyle(color: AppColors.muted, fontSize: 13)),
              const SizedBox(height: 10),
              GoldButton(label: i18n.t('notificationsAllow'), onPressed: _allow),
            ]),
          ),
          const SizedBox(height: 12),
        ],
        if (!_serverConfigured) ...[
          Text(i18n.t('notificationsServerOff'), style: const TextStyle(color: AppColors.muted, fontSize: 13)),
          const SizedBox(height: 12),
        ],
        CardBox(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(children: [
            for (final c in _categories)
              SwitchListTile(
                value: c['enabled'] != false,
                activeThumbColor: AppColors.darkGreen,
                title: Text(asString(asMap(c['label'])[i18n.lang], asString(c['key']))),
                onChanged: (on) => _toggle(asString(c['key']), on),
              ),
          ]),
        ),
        const SizedBox(height: 8),
        Text(i18n.t('notificationsPerPhone'), style: const TextStyle(color: AppColors.muted, fontSize: 12)),
        const SizedBox(height: 20),
        OutlinedButton.icon(
          onPressed: _sending || !_serverConfigured ? null : _test,
          icon: _sending
              ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
              : const Icon(Icons.send_outlined),
          label: Text(i18n.t('notificationsTest')),
        ),
      ],
    );
  }
}
