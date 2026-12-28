import 'dart:async';

import 'package:aniliberty_multiplatform/src/features/profile/domain/account_repository.dart';
import 'package:aniliberty_multiplatform/src/features/profile/widget/account_feedback.dart';
import 'package:material_ui/material_ui.dart';

/// Current device first, followed by the most recently active sessions.
class AccountSessions extends StatefulWidget {
  final IAccountRepository repository;

  const AccountSessions({required this.repository, super.key});

  @override
  State<AccountSessions> createState() => _AccountSessionsState();
}

class _AccountSessionsState extends State<AccountSessions> {
  List<AccountSession>? _sessions;
  AccountException? _failure;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _failure = null;
    });
    try {
      final sessions = await widget.repository.sessions();
      if (mounted) _sessions = sessions;
    } on AccountException catch (error) {
      if (mounted) _failure = error;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _confirm([AccountSession? target]) async {
    if (_busy || (target?.current ?? false)) return;
    final title = target == null
        ? 'Выйти на всех других устройствах?'
        : 'Завершить сеанс на этом устройстве?';
    final accepted = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        scrollable: true,
        content: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (target != null) ...[
              Text(_name(target)),
              Text(_details(target)),
              const SizedBox(height: 12),
            ],
            const Text(
              'Для доступа к аккаунту потребуется повторный вход. Текущий сеанс сохранится.',
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Отмена'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Завершить'),
          ),
        ],
      ),
    );
    if (!mounted || accepted != true || _busy) return;
    setState(() {
      _busy = true;
      _failure = null;
    });
    try {
      if (target == null) {
        await widget.repository.revokeOthers();
      } else {
        await widget.repository.revoke(target);
      }
      if (!mounted) return;
      _sessions = null;
      _busy = false;
      await _load();
    } on AccountException catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _failure = error;
      });
    }
  }

  String _name(AccountSession device) =>
      device.device ?? device.browser ?? 'Неизвестное устройство';

  String _details(AccountSession device) {
    final local = MaterialLocalizations.of(context);
    final time = device.lastActive?.toLocal();
    return [
      if (device.current) 'Это устройство',
      if (device.device != null) device.browser,
      device.country,
      device.address,
      if (time != null)
        '${local.formatMediumDate(time)} · ${TimeOfDay.fromDateTime(time).format(context)}',
      if (device.device == null && device.browser == null) device.userAgent,
    ].nonNulls.join('\n');
  }

  @override
  Widget build(BuildContext context) {
    final sessions = _sessions;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (_busy) const LinearProgressIndicator(),
        if (_failure case final failure?)
          AccountFeedback(failure: failure, section: 'sessions'),
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: TextButton.icon(
            onPressed: _busy ? null : _load,
            icon: const Icon(Icons.refresh),
            label: const Text('Обновить список'),
          ),
        ),
        if (sessions != null) ...[
          for (final session in sessions)
            ListTile(
              leading: Icon(
                session.mobile ? Icons.phone_android : Icons.computer,
              ),
              title: Text(_name(session)),
              subtitle: Text(_details(session)),
              trailing: session.current
                  ? null
                  : IconButton(
                      tooltip: 'Завершить сеанс',
                      icon: const Icon(Icons.logout),
                      onPressed: _busy ? null : () => _confirm(session),
                    ),
            ),
          const SizedBox(height: 12),
          if (sessions.any((session) => !session.current))
            OutlinedButton(
              onPressed: _busy ? null : _confirm,
              child: const Text('Выйти на других устройствах'),
            )
          else
            const Center(child: Text('Других активных сеансов нет')),
        ],
      ],
    );
  }
}
