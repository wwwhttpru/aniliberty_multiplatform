import 'package:aniliberty_multiplatform/src/features/queue/domain/episode_queue.dart';
import 'package:flutter/widgets.dart';

/// Episode actions work independently of the signed-in history session.
class QueueScope extends InheritedWidget {
  final EpisodeQueue queue;
  final ValueChanged<String> onPlay;
  const QueueScope({
    required this.queue,
    required this.onPlay,
    required super.child,
    super.key,
  });

  static QueueScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<QueueScope>();

  @override
  bool updateShouldNotify(QueueScope oldWidget) =>
      queue != oldWidget.queue || onPlay != oldWidget.onPlay;
}
