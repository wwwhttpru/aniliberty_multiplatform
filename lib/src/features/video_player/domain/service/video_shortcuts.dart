import 'package:aniliberty_multiplatform/src/features/video_player/widget/widget_model/widget_model.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

enum VideoShortcut {
  playPause(LogicalKeyboardKey.space, 'Space / K', 'Воспроизведение или пауза'),
  seekForward(LogicalKeyboardKey.arrowRight, '→', 'Вперёд на 10 секунд'),
  seekBackward(LogicalKeyboardKey.arrowLeft, '←', 'Назад на 10 секунд'),
  toggleFullscreen(LogicalKeyboardKey.keyF, 'F', 'Полноэкранный режим'),
  mute(LogicalKeyboardKey.keyM, 'M', 'Включить или выключить звук'),
  louder(LogicalKeyboardKey.arrowUp, '↑', 'Громче'),
  quieter(LogicalKeyboardKey.arrowDown, '↓', 'Тише'),
  slower(LogicalKeyboardKey.less, '<', 'Медленнее'),
  faster(LogicalKeyboardKey.greater, '>', 'Быстрее');

  final LogicalKeyboardKey key;
  final String _label;
  final String _description;

  const VideoShortcut(this.key, this._label, this._description);

  String descriptionOf(BuildContext context) => _description;
  String labelOf(BuildContext context) => _label;
}

abstract interface class IVideoShortcuts {
  Map<LogicalKeySet, Intent> get shortcuts;
  Map<Type, Action<Intent>> get actions;
}

/// Key bindings and the settings legend share one set of player commands.
class VideoShortcuts implements IVideoShortcuts {
  final IVideoPlayerControlWM controlWM;

  @override
  final shortcuts = <LogicalKeySet, Intent>{};
  @override
  final actions = <Type, Action<Intent>>{};

  VideoShortcuts({required this.controlWM});

  Future<void> init() async {
    for (final command in VideoShortcut.values) {
      shortcuts[LogicalKeySet(command.key)] = _PlayerIntent(command);
    }
    shortcuts[LogicalKeySet(LogicalKeyboardKey.keyK)] = const _PlayerIntent(
      VideoShortcut.playPause,
    );
    // Platforms report either an angle bracket or a shifted punctuation key.
    shortcuts[LogicalKeySet(
      LogicalKeyboardKey.shift,
      LogicalKeyboardKey.comma,
    )] = const _PlayerIntent(
      VideoShortcut.slower,
    );
    shortcuts[LogicalKeySet(
      LogicalKeyboardKey.shift,
      LogicalKeyboardKey.period,
    )] = const _PlayerIntent(
      VideoShortcut.faster,
    );
    actions[_PlayerIntent] = CallbackAction<_PlayerIntent>(onInvoke: _invoke);
  }

  Future<void> _invoke(_PlayerIntent intent) => switch (intent.command) {
    VideoShortcut.playPause => controlWM.playOrPause(),
    VideoShortcut.seekForward => controlWM.seekNext(),
    VideoShortcut.seekBackward => controlWM.seekPrev(),
    VideoShortcut.toggleFullscreen => controlWM.toggleFullscreen(),
    VideoShortcut.mute => controlWM.toggleMute(),
    VideoShortcut.louder => controlWM.adjustVolume(0.1),
    VideoShortcut.quieter => controlWM.adjustVolume(-0.1),
    VideoShortcut.slower => controlWM.adjustSpeed(increase: false),
    VideoShortcut.faster => controlWM.adjustSpeed(increase: true),
  };

  Future<void> dispose() async {
    shortcuts.clear();
    actions.clear();
  }
}

class _PlayerIntent extends Intent {
  final VideoShortcut command;
  const _PlayerIntent(this.command);
}
