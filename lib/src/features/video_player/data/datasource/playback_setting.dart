import 'dart:convert';

import 'package:aniliberty_multiplatform/src/core/database/database.dart';
import 'package:aniliberty_multiplatform/src/features/settings/domain/state_manager/setting_value_sm.dart';
import 'package:aniliberty_multiplatform/src/features/video_player/domain/entity/playback_preferences.dart';

final class PlaybackSetting implements ISettingValueUseCase<PlaybackOptions> {
  final IKeyValueDB<String> _storage;
  const PlaybackSetting(this._storage);

  @override
  PlaybackOptions get defaultValue => const PlaybackOptions.defaults();

  @override
  Future<PlaybackOptions> read() async {
    final raw = await _storage.read();
    if (raw == null) return defaultValue;
    final Object? decoded = jsonDecode(raw);
    if (decoded is! Map<String, Object?>) {
      throw const FormatException('Expected an object with playback options');
    }
    final speed = decoded['speed'];
    return PlaybackOptions(
      speed: speed is num && PlaybackOptions.speeds.contains(speed)
          ? speed.toDouble()
          : defaultValue.speed,
      values: {
        for (final option in PlaybackOption.values)
          if (decoded[option.name] case final bool value) option: value,
      },
    );
  }

  @override
  Future<void> createOrUpdate(PlaybackOptions value) => _storage.createOrUpdate(
    jsonEncode({
      'speed': value.speed,
      for (final option in PlaybackOption.values) option.name: value[option],
    }),
  );
}
