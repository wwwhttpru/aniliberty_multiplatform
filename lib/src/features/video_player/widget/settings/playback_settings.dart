import 'dart:async';

import 'package:aniliberty_multiplatform/src/features/video_player/domain/entity/playback_preferences.dart';
import 'package:aniliberty_multiplatform/src/features/video_player/widget/consumer/consumer.dart';
import 'package:aniliberty_multiplatform/src/features/video_player/widget/scope/scope.dart';
import 'package:aniliberty_multiplatform/src/features/video_player/widget/settings/settings_section_title.dart';
import 'package:material_ui/material_ui.dart';
import 'package:yx_state_flutter/yx_state_flutter.dart';

/// Both screens edit the same options. The player also applies speed and
/// volume changes to the current session.
class PlaybackSettings extends StatelessWidget {
  final PlaybackSettingsSM? _settings;

  const PlaybackSettings({super.key}) : _settings = null;
  const PlaybackSettings.global(PlaybackSettingsSM settings, {super.key})
    : _settings = settings;

  @override
  Widget build(BuildContext context) {
    final settings =
        _settings ??
        PlayerEpisodeScope.containerOf(context).preferences.settings;
    return StateConsumer(
      stateReadable: settings,
      listenWhen: (_, state) => state.isError,
      listener: (context, _) => ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Не удалось сохранить настройки видео')),
      ),
      builder: (context, state, _) {
        final options = state.value;
        final autoSkip =
            options[PlaybackOption.skipOpening] ||
            options[PlaybackOption.skipEnding];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 8,
          children: [
            SettingsSectionTitle(
              title: 'Скорость',
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final speed in PlaybackOptions.speeds)
                      ChoiceChip(
                        selected: speed == options.speed,
                        label: Text('$speed×'),
                        onSelected: (_) => _select(context, speed),
                      ),
                  ],
                ),
              ],
            ),
            if (_settings == null) ...[
              const Divider(),
              const _Volume(),
            ],
            const Divider(),
            for (final option in PlaybackOption.values)
              if (option != PlaybackOption.skipImmediately || autoSkip)
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(_title(option)),
                  subtitle: switch (option) {
                    PlaybackOption.skipImmediately when !options[option] =>
                      const Text(
                        'До пропуска можно отменить отсчёт в течение 5 секунд',
                      ),
                    PlaybackOption.tvMode => const Text(
                      'Крупные кнопки и управление стрелками',
                    ),
                    _ => null,
                  },
                  value: options[option],
                  onChanged: (enabled) => settings.createOrUpdate(
                    settings.state.value.withOption(option, enabled),
                  ),
                ),
          ],
        );
      },
    );
  }

  String _title(PlaybackOption option) => switch (option) {
    PlaybackOption.autoAdvance => 'Автопереход к следующему эпизоду',
    PlaybackOption.autoFullscreen => 'Открывать видео на весь экран',
    PlaybackOption.fillScreen => 'Заполнять экран с обрезкой краёв',
    PlaybackOption.tvMode => 'Режим ТВ',
    PlaybackOption.skipOpening => 'Пропускать опенинг',
    PlaybackOption.skipEnding => 'Пропускать эндинг',
    PlaybackOption.skipImmediately => 'Пропускать без отсчёта',
  };

  void _select(BuildContext context, double speed) {
    final settings = _settings;
    if (settings != null) {
      settings.createOrUpdate(settings.state.value.withSpeed(speed));
      return;
    }
    final controls = PlayerEpisodeScope.controlWMOf(context, listen: false);
    unawaited(controls.setPlaybackSpeed(speed));
  }
}

class _Volume extends StatelessWidget {
  const _Volume();

  @override
  Widget build(BuildContext context) => VideoPlayerInfoStateSelector(
    selector: (state) => state.volume,
    builder: (context, volume, _) => SettingsSectionTitle(
      title: 'Громкость · ${(volume * 100).round()}%',
      children: [
        Row(
          children: [
            IconButton(
              tooltip: volume == 0 ? 'Включить звук' : 'Выключить звук',
              icon: Icon(volume == 0 ? Icons.volume_off : Icons.volume_up),
              onPressed: () => _toggle(context),
            ),
            Expanded(
              child: Slider(
                value: volume,
                onChanged: (value) => _setVolume(context, value),
              ),
            ),
          ],
        ),
      ],
    ),
  );

  void _toggle(BuildContext context) {
    final controls = PlayerEpisodeScope.controlWMOf(context, listen: false);
    unawaited(controls.toggleMute());
  }

  void _setVolume(BuildContext context, double volume) {
    final controls = PlayerEpisodeScope.controlWMOf(context, listen: false);
    unawaited(controls.setVolume(volume));
  }
}
