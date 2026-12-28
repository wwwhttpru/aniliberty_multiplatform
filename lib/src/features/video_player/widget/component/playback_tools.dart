import 'dart:async';

import 'package:aniliberty_multiplatform/src/common/widget/open_external_link.dart';
import 'package:aniliberty_multiplatform/src/features/video_player/domain/domain.dart';
import 'package:aniliberty_multiplatform/src/features/video_player/widget/scope/scope.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

enum PlaybackStage {
  active('Воспроизведение'),
  episode('Загрузка эпизода'),
  settings('Чтение настроек видео'),
  noStream('Нет доступных видеопотоков'),
  playbackError('Ошибка воспроизведения'),
  unavailable('Плеер недоступен'),
  geography('Региональное ограничение'),
  copyright('Ограничение правообладателя');

  final String label;
  const PlaybackStage(this.label);
}

/// Allowlist diagnostics. Never include player exception text, URLs, source
/// labels, episode IDs, account details or a playback session identifier.
String playbackReport(
  PlaybackStage stage, {
  Episode? episode,
  VideoQuality? quality,
}) {
  final platform = kIsWeb ? 'Web' : defaultTargetPlatform.name;
  final available = [
    for (final option in VideoQuality.values)
      if (episode != null && option.streamUri(episode.hls) != null) option.name,
  ];
  return [
    'AniLiberty · $platform',
    stage.label,
    if (episode != null) 'Серия ${formatOrdinal(episode.episode)}',
    if (quality != null) 'Выбрано — ${quality.name}',
    if (available.isNotEmpty) 'Доступно — ${available.join(', ')}',
  ].join('\n');
}

/// The user may inspect and copy a report, without submitting anything.
class PlaybackTools extends StatelessWidget {
  final PlaybackStage stage;
  final Episode? episode;
  final VideoQuality? quality;

  const PlaybackTools({
    required this.stage,
    this.episode,
    this.quality,
    super.key,
  });

  void _open(BuildContext context, AlternativePlayer player) {
    if (stage == PlaybackStage.active) {
      final controls = PlayerEpisodeScope.controlWMOf(context, listen: false);
      unawaited(controls.pause());
    }
    // Keep web navigation inside the tap's activation window.
    unawaited(openExternalLink(context, player.destination));
  }

  Future<void> _report(BuildContext context) => showDialog<void>(
    context: context,
    builder: (_) => _ReportDialog(
      report: playbackReport(stage, episode: episode, quality: quality),
    ),
  );

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      for (final player in episode?.alternatives ?? const <AlternativePlayer>[])
        OutlinedButton.icon(
          icon: const Icon(Icons.open_in_new),
          label: Text(switch (player.origin) {
            PlayerOrigin.youtube => 'Смотреть на YouTube',
            PlayerOrigin.rutube => 'Смотреть на Rutube',
            PlayerOrigin.external => 'Смотреть в другом плеере',
          }),
          onPressed: () => _open(context, player),
        ),
      TextButton.icon(
        icon: const Icon(Icons.description_outlined),
        label: const Text('Отчёт для поддержки'),
        onPressed: () => _report(context),
      ),
    ],
  );
}

class _ReportDialog extends StatefulWidget {
  final String report;
  const _ReportDialog({required this.report});

  @override
  State<_ReportDialog> createState() => _ReportDialogState();
}

class _ReportDialogState extends State<_ReportDialog> {
  String? _result;

  Future<void> _copy() async {
    try {
      await Clipboard.setData(ClipboardData(text: widget.report));
      if (mounted) setState(() => _result = 'Отчёт скопирован');
    } on Exception {
      if (!mounted) return;
      setState(() => _result = 'Выделите текст и скопируйте вручную');
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: const Text('Отчёт для поддержки'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 12,
      children: [
        SelectableText(widget.report),
        Text(_result ?? 'Приложение не отправляет отчёт автоматически.'),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Закрыть'),
      ),
      FilledButton(
        onPressed: _copy,
        child: const Text('Скопировать'),
      ),
    ],
  );
}
