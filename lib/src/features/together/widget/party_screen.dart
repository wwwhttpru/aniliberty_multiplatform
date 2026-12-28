import 'dart:async';

import 'package:aniliberty_multiplatform/src/features/together/domain/watch_party.dart';
import 'package:aniliberty_multiplatform/src/features/together/widget/party_controller.dart';
import 'package:aniliberty_multiplatform/src/features/together/widget/party_scope.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

class PartyScreen extends StatelessWidget {
  final String? code;
  const PartyScreen({this.code, super.key});

  @override
  Widget build(BuildContext context) {
    final controller = PartyScope.maybeOf(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Смотрим вместе')),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 580),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: controller == null
                  ? const Text('Совместный просмотр недоступен')
                  : PartyPanel(controller: controller, code: code),
            ),
          ),
        ),
      ),
    );
  }
}

class PartyButton extends StatelessWidget {
  final String episodeId;
  const PartyButton({required this.episodeId, super.key});
  @override
  Widget build(BuildContext context) {
    final controller = PartyScope.maybeOf(context);
    if (controller == null) return const SizedBox.shrink();
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) => IconButton(
        tooltip: controller.notice ?? 'Смотреть вместе',
        icon: Icon(
          controller.code == null ? Icons.group_add_outlined : Icons.groups,
          color: controller.notice == null ? Colors.white : Colors.amber,
        ),
        onPressed: () => _open(context, controller),
      ),
    );
  }

  Future<void> _open(BuildContext context, PartyController controller) =>
      showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Смотрим вместе'),
          content: SingleChildScrollView(
            child: SizedBox(
              width: 420,
              child: PartyPanel(controller: controller, episodeId: episodeId),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Закрыть'),
            ),
          ],
        ),
      );
}

class PartyPanel extends StatefulWidget {
  final String? code;
  final String? episodeId;
  final PartyController controller;

  const PartyPanel({
    required this.controller,
    this.code,
    this.episodeId,
    super.key,
  });

  @override
  State<PartyPanel> createState() => _PartyPanelState();
}

class _PartyPanelState extends State<PartyPanel> {
  late final TextEditingController _code;
  Invitation? _invitation;
  int _revision = 0;
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _code = TextEditingController(text: widget.code);
    if (widget.code != null && widget.controller.code == null) {
      unawaited(_preview());
    }
  }

  @override
  void didUpdateWidget(PartyPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.code == oldWidget.code &&
        widget.controller == oldWidget.controller) {
      return;
    }
    _revision++;
    _invitation = null;
    _error = null;
    _loading = false;
    _code.text = widget.code ?? '';
    if (widget.code != null && widget.controller.code == null) {
      unawaited(_preview());
    }
  }

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  void _edit(String _) {
    _revision++;
    if (_error != null || _invitation != null || _loading) {
      setState(() {
        _error = null;
        _invitation = null;
        _loading = false;
      });
    }
  }

  Future<void> _preview() async {
    final code = roomCode(_code.text);
    if (code == null) {
      setState(() => _error = 'Введите пять символов кода без буквы U');
      return;
    }
    final revision = ++_revision;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final room = await widget.controller.preview(code);
      if (mounted && revision == _revision) _invitation = room;
    } on Exception catch (error) {
      if (mounted && revision == _revision) {
        _error = PartyController.failureText(error);
      }
    } finally {
      if (mounted && revision == _revision) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.controller,
    builder: (context, _) {
      final controller = widget.controller;
      final invitation = _invitation;
      final busy = _loading || controller.busy;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        spacing: 12,
        children: [
          if (controller.notice case final notice?)
            Text(
              notice,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          if (controller.code case final code?)
            _ActiveRoom(
              controller: controller,
              code: code,
              inPlayer: widget.episodeId != null,
            )
          else if (widget.episodeId case final id?) ...[
            const Text(
              'Вы станете ведущим. Участники увидят ваше имя и будут смотреть серию в вашем темпе.',
            ),
            FilledButton.icon(
              onPressed: busy ? null : () => controller.start(id),
              icon: const Icon(Icons.group_add_outlined),
              label: const Text('Создать комнату'),
            ),
          ] else ...[
            const Text(
              'Введите код с экрана ведущего. Чтобы создать свою комнату, откройте серию и нажмите «Смотреть вместе».',
            ),
            TextField(
              controller: _code,
              textCapitalization: TextCapitalization.characters,
              textInputAction: TextInputAction.search,
              autocorrect: false,
              enabled: !controller.busy,
              onChanged: _edit,
              onSubmitted: busy ? null : (_) => _preview(),
              decoration: InputDecoration(
                labelText: 'Код комнаты',
                errorText: _error,
                errorMaxLines: 3,
                border: const OutlineInputBorder(),
              ),
            ),
            if (invitation == null)
              FilledButton(
                onPressed: busy ? null : _preview,
                child: const Text('Найти комнату'),
              )
            else ...[
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  invitation.state.title.isEmpty
                      ? 'Комната ${invitation.code}'
                      : invitation.state.title,
                ),
                subtitle: Text(
                  [
                    if (invitation.host.isNotEmpty)
                      'Ведущий — ${invitation.host}',
                    if (invitation.count case final count?)
                      'Участников — $count',
                  ].join(' · '),
                ),
              ),
              const Text(
                'Плеером управляет ведущий. Участники комнаты увидят ваше имя.',
              ),
              FilledButton(
                onPressed: busy ? null : () => controller.join(invitation.code),
                child: const Text('Присоединиться'),
              ),
            ],
          ],
          if (busy) const LinearProgressIndicator(),
        ],
      );
    },
  );
}

class _ActiveRoom extends StatelessWidget {
  final PartyController controller;
  final String code;
  final bool inPlayer;
  const _ActiveRoom({
    required this.controller,
    required this.code,
    required this.inPlayer,
  });

  Future<void> _copy(BuildContext context) async {
    try {
      await Clipboard.setData(
        ClipboardData(text: 'https://www.aniliberty.top/together/$code'),
      );
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Ссылка скопирована')));
      }
    } on PlatformException {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Не удалось скопировать ссылку')),
        );
      }
    }
  }

  Future<void> _leave(BuildContext context) async {
    if (controller.hosting) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Завершить просмотр для всех?'),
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
      if (!context.mounted || confirmed != true || controller.code != code) {
        return;
      }
    }
    await controller.leave();
    if (inPlayer && context.mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 8,
    children: [
      Text(controller.hosting ? 'Вы ведущий' : 'Вы в комнате'),
      SelectableText(code, style: Theme.of(context).textTheme.headlineMedium),
      OutlinedButton.icon(
        onPressed: () => _copy(context),
        icon: const Icon(Icons.link),
        label: const Text('Скопировать ссылку'),
      ),
      if (controller.members.isNotEmpty)
        Text('Участники · ${controller.members.join(', ')}'),
      if (!controller.hosting)
        SwitchListTile(
          title: const Text('Синхронизация с ведущим'),
          value: controller.following,
          onChanged: (value) => controller.setFollowing(enabled: value),
        ),
      if (!inPlayer)
        FilledButton(
          onPressed: controller.openCurrent,
          child: const Text('К серии комнаты'),
        ),
      TextButton(
        onPressed: () => _leave(context),
        child: Text(
          controller.hosting ? 'Завершить просмотр' : 'Покинуть комнату',
        ),
      ),
    ],
  );
}
