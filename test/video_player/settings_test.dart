import 'package:aniliberty_multiplatform/src/core/database/base/key_value_db.dart';
import 'package:aniliberty_multiplatform/src/features/video_player/data/datasource/desktop_full_screen_service.dart';
import 'package:aniliberty_multiplatform/src/features/video_player/data/datasource/playback_setting.dart';
import 'package:aniliberty_multiplatform/src/features/video_player/domain/domain.dart';
import 'package:aniliberty_multiplatform/src/features/video_player/router/video_player_route.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:window_manager/window_manager.dart';

void main() {
  test('only automatic advance is enabled by default', () async {
    final setting = PlaybackSetting(_Store());
    final options = await setting.read();
    expect(options.speed, 1);
    expect(PlaybackOption.values.where((key) => options[key]), [
      PlaybackOption.autoAdvance,
    ]);
  });

  test('stored settings survive creating a new reader', () async {
    final store = _Store();
    final setting = PlaybackSetting(store);
    var options = setting.defaultValue.withSpeed(1.75);
    for (final key in PlaybackOption.values) {
      options = options.withOption(key, !key.defaultValue);
    }
    await setting.createOrUpdate(options);
    final restored = await PlaybackSetting(store).read();
    expect(restored.speed, 1.75);
    for (final key in PlaybackOption.values) {
      expect(restored[key], options[key]);
    }
  });

  test('invalid and absent options do not override the defaults', () async {
    final store = _Store()
      ..value =
          '{"speed":-1,"autoAdvance":null,"someFutureKey":false,"tvMode":true}';
    final options = await PlaybackSetting(store).read();
    expect(options.speed, 1);
    expect(options[PlaybackOption.autoAdvance], isTrue);
    expect(options[PlaybackOption.tvMode], isTrue);
  });

  test('only player-initiated fullscreen is restored', () async {
    final window = _Window();
    final service = DesktopFullScreenService(window);
    await service.init();
    expect(window.listener, service);
    await service.enterFullscreen();
    await service.restoreWindow();
    expect(window.requests, [true, false]);
    window.listener?.onWindowEnterFullScreen();
    expect(service.isFullscreen, isTrue);
    await service.restoreWindow();
    await service.dispose();
    expect(window.requests, [true, false]);
    expect(window.listener, isNull);
  });

  test('video player rejects malformed episode IDs', () {
    const route = VideoPlayerRoute();
    for (final id in ['', ' ', '../id', 'id?search', 'id#foo', 'video/id']) {
      expect(route.getEpisodeIDFromMap({route.episodeId: id}), isNull);
    }
    expect(route.getEpisodeIDFromMap({route.episodeId: 'a1-b2'}), 'a1-b2');
  });
}

class _Window extends Fake implements WindowManager {
  WindowListener? listener;
  final requests = <bool>[];

  @override
  Future<bool> isFullScreen() async => false;

  @override
  Future<void> setFullScreen(bool isFullScreen) async =>
      requests.add(isFullScreen);

  @override
  void addListener(WindowListener listener) => this.listener = listener;

  @override
  void removeListener(WindowListener listener) => this.listener = null;
}

class _Store implements IKeyValueDB<String> {
  String? value;
  @override
  Future<String?> read() async => value;

  @override
  Future<void> createOrUpdate(String value) async => this.value = value;

  @override
  Future<void> delete() async => value = null;
}
