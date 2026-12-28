import 'package:aniliberty_multiplatform/src/features/settings/domain/state_manager/setting_value_sm.dart';
import 'package:meta/meta.dart';

/// Keys are persisted by name. Missing values use the site's defaults.
enum PlaybackOption {
  autoAdvance,
  autoFullscreen,
  fillScreen,
  tvMode,
  skipOpening,
  skipEnding,
  skipImmediately;

  bool get defaultValue => this == autoAdvance;
}

@immutable
final class PlaybackOptions {
  static const speeds = [0.5, 0.75, 1.0, 1.25, 1.5, 1.75, 2.0, 2.25, 2.5];

  final double speed;
  final Map<PlaybackOption, bool> _values;

  const PlaybackOptions.defaults() : speed = 1, _values = const {};

  PlaybackOptions({
    required this.speed,
    required Map<PlaybackOption, bool> values,
  }) : _values = Map.unmodifiable(values);

  bool operator [](PlaybackOption option) =>
      _values[option] ?? option.defaultValue;

  PlaybackOptions withSpeed(double speed) =>
      PlaybackOptions(speed: speed, values: _values);

  PlaybackOptions withOption(PlaybackOption option, bool enabled) =>
      PlaybackOptions(speed: speed, values: {..._values, option: enabled});
}

typedef PlaybackSettingsSM = SettingValueSM<PlaybackOptions>;

/// The app shares volume across episodes. Stored options also survive restarts.
final class PlaybackPreferences {
  final PlaybackSettingsSM settings;
  double volume = 1;
  double audibleVolume = 1;

  PlaybackPreferences(this.settings);

  PlaybackOptions get value => settings.state.value;
  double get speed => value.speed;
  set speed(double speed) => settings.createOrUpdate(value.withSpeed(speed));
}
