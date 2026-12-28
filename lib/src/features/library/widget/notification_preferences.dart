import 'dart:async';

import 'package:aniliberty_multiplatform/src/common/widget/open_external_link.dart';
import 'package:aniliberty_multiplatform/src/core/core.dart';
import 'package:aniliberty_multiplatform/src/features/library/domain/library.dart';
import 'package:material_ui/material_ui.dart';

/// Preferences are account-wide and independent of device push registration.
class NotificationPreferences extends StatefulWidget {
  final ILibraryRepository library;
  const NotificationPreferences({required this.library, super.key});

  @override
  State<NotificationPreferences> createState() =>
      _NotificationPreferencesState();
}

class _NotificationPreferencesState extends State<NotificationPreferences> {
  NotificationSettings? _settings;
  late Future<List<PushDevice>> _devices;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _devices = widget.library.devices();
    unawaited(_load());
  }

  Future<void> _load() => _update(widget.library.notifications());

  Future<void> _update(Future<NotificationSettings> operation) async {
    setState(() => _busy = true);
    try {
      final settings = await operation;
      if (mounted) _settings = settings;
    } on Exception catch (error) {
      if (mounted && _settings != null) showLibraryError(context, error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _toggle(
    bool enabled, {
    CollectionStatus? collection,
    bool favorites = false,
  }) => _update(
    widget.library.changeNotifications(
      enabled: enabled,
      collection: collection,
      favorites: favorites,
    ),
  );

  String _deviceName(PushDevice device) {
    final parts = [
      device.browser,
      device.platform,
    ].whereType<String>().where((part) => part.trim().isNotEmpty);
    return parts.isEmpty ? 'Неизвестное устройство' : parts.join(' · ');
  }

  void _reloadDevices() => setState(() {
    _devices = widget.library.devices();
  });

  Widget _devicesLayout(
    BuildContext context,
  ) => FutureBuilder<List<PushDevice>>(
    future: _devices,
    builder: (context, snapshot) {
      final devices = snapshot.data;
      return ExpansionTile(
        title: const Text('Устройства'),
        subtitle: devices == null
            ? null
            : Text('Подключено: ${devices.length}'),
        children: [
          if (snapshot.hasError)
            TextButton(
              onPressed: _reloadDevices,
              child: const Text('Повторить загрузку'),
            )
          else if (devices == null)
            const LinearProgressIndicator()
          else if (devices.isEmpty)
            const Text('Нет подключённых устройств')
          else
            for (final device in devices)
              ListTile(
                leading: Icon(
                  device.standalone ? Icons.install_mobile : Icons.web,
                ),
                title: Text(_deviceName(device)),
                subtitle: Text(
                  '${device.active ? 'Активно' : 'Приостановлено'} · ${MaterialLocalizations.of(context).formatShortDate(device.createdAt.toLocal())}',
                ),
              ),
          TextButton.icon(
            onPressed: () => _openSettings(context),
            icon: const Icon(Icons.open_in_new),
            label: const Text('Управлять устройствами на сайте'),
          ),
        ],
      );
    },
  );

  @override
  Widget build(BuildContext context) {
    final settings = _settings;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _devicesLayout(context),
        if (settings == null && _busy)
          const LinearProgressIndicator()
        else if (settings == null)
          ErrorLayout(onTap: _load)
        else ...[
          Text(
            settings.available
                ? 'Настройки действуют на устройствах, где вы разрешили уведомления AniLiberty.'
                : 'Сервис временно не отправляет уведомления.',
          ),
          SwitchListTile(
            title: const Text('Все релизы'),
            value: settings.all,
            onChanged: _busy ? null : _toggle,
          ),
          SwitchListTile(
            title: const Text('Избранное'),
            value: settings.favorites,
            onChanged: _busy
                ? null
                : (value) => _toggle(value, favorites: true),
          ),
          for (final item in CollectionStatus.values)
            SwitchListTile(
              title: Text(item.label),
              value: settings.collections.contains(item),
              onChanged: _busy
                  ? null
                  : (value) => _toggle(value, collection: item),
            ),
        ],
        Text(
          'Отдельные релизы',
          style: Theme.of(context).textTheme.titleMedium,
        ),
      ],
    );
  }
}

Future<void> _openSettings(BuildContext context) => openExternalLink(
  context,
  Uri.https('www.aniliberty.top', '/settings/notifications'),
  useBrowserView: true,
);

void showLibraryError(BuildContext context, Exception error) {
  final message = error is NotificationOriginRequired
      ? 'Сервис разрешает менять уведомления только на сайте AniLiberty'
      : 'Не удалось сохранить изменение';
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(message),
      action: error is NotificationOriginRequired
          ? SnackBarAction(
              label: 'Открыть',
              onPressed: () => _openSettings(context),
            )
          : null,
    ),
  );
}
