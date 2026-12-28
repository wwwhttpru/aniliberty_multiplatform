import 'dart:async';

import 'package:aniliberty_multiplatform/src/common/widget/open_external_link.dart';
import 'package:aniliberty_multiplatform/src/features/release/widget/scope/releases_scope.dart';
import 'package:aniliberty_multiplatform/src/features/torrents/domain/torrent.dart';
import 'package:aniliberty_multiplatform/src/features/torrents/domain/torrent_links.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

/// Public metadata, download actions and credits for a single distribution.
class TorrentCard extends StatelessWidget {
  final Torrent torrent;
  final TorrentLinks links;
  final bool showRelease;

  const TorrentCard({
    required this.torrent,
    required this.links,
    required this.showRelease,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final release = torrent.release;
    final blocked = release.isBlockedByCopyrights || release.isBlockedByGeo;
    final magnet = TorrentLinks.magnet(torrent.magnet);
    final theme = Theme.of(context);

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 8,
          children: [
            if (showRelease)
              InkWell(
                onTap: () => _openRelease(context),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        release.name.main,
                        style: theme.textTheme.titleMedium,
                      ),
                    ),
                    const Icon(Icons.chevron_right),
                  ],
                ),
              ),
            Text(_summary, style: theme.textTheme.bodyLarge),
            Wrap(
              spacing: 16,
              runSpacing: 4,
              children: [
                Text(_size),
                Text('Раздают: ${torrent.seeders}'),
                Text('Качают: ${torrent.leechers}'),
              ],
            ),
            if (blocked)
              const Text('Раздача недоступна')
            else
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  FilledButton.tonalIcon(
                    icon: const Icon(Icons.download_outlined),
                    label: const Text('Скачать'),
                    onPressed: () => _download(context),
                  ),
                  if (magnet != null) ...[
                    TextButton.icon(
                      icon: const Icon(Icons.link),
                      label: const Text('Magnet'),
                      onPressed: () => _openMagnet(context, magnet),
                    ),
                    CopyLinkButton(uri: magnet, tooltip: 'Скопировать magnet'),
                  ],
                ],
              ),
            _TorrentDetails(torrent),
          ],
        ),
      ),
    );
  }

  String get _summary => [
    if (torrent.description case final value? when value.isNotEmpty)
      'Эпизоды $value',
    ?torrent.type?.description,
    ?torrent.quality?.description,
    ?torrent.codec?.description,
    ?torrent.color?.description,
    if (torrent.isHardsub ?? false) 'Хардсаб',
  ].join(' · ');

  String get _size {
    final mb = torrent.size / (1024 * 1024);
    final format = NumberFormat('#,##0.##', 'ru');
    if (mb < 1024) return '${format.format(mb)} МБ';
    return '${format.format(mb / 1024)} ГБ';
  }

  void _openRelease(BuildContext context) =>
      ReleasesScope.navigationInteractorOf(
        context,
        listen: false,
      ).openRelease(torrent.release.alias);

  void _download(BuildContext context) =>
      unawaited(openExternalLink(context, links.file(torrent.id)));

  void _openMagnet(BuildContext context, Uri uri) =>
      unawaited(openExternalLink(context, uri, allowMagnet: true));
}

class _TorrentDetails extends StatelessWidget {
  final Torrent torrent;

  const _TorrentDetails(this.torrent);

  @override
  Widget build(BuildContext context) => ExpansionTile(
    tilePadding: EdgeInsets.zero,
    title: const Text('Подробности раздачи'),
    expandedCrossAxisAlignment: CrossAxisAlignment.start,
    expandedAlignment: Alignment.centerLeft,
    children: [
      SelectableText(torrent.label),
      if (torrent.bitrate case final bitrate?) Text('Битрейт: $bitrate Кбит/с'),
      if (torrent.completedTimes case final count?) Text('Скачали: $count'),
      Text(
        'Обновлено: ${DateFormat('dd.MM.yyyy HH:mm').format(torrent.updatedAt.toLocal())}',
      ),
      for (final member in torrent.members) _MemberCredit(member),
    ],
  );
}

class _MemberCredit extends StatelessWidget {
  final TorrentMember member;

  const _MemberCredit(this.member);

  @override
  Widget build(BuildContext context) {
    final label = Text([?member.role.description, member.nickname].join(' · '));
    final url = member.externalUrl;
    final uri = url == null ? null : Uri.tryParse(url);
    if (uri == null || !uri.isScheme('https')) return label;
    return TextButton.icon(
      onPressed: () => _open(context, uri),
      label: label,
      icon: const Icon(Icons.open_in_new),
    );
  }

  void _open(BuildContext context, Uri uri) =>
      unawaited(openExternalLink(context, uri));
}

/// Copies an RSS or magnet link when a dedicated client is unavailable.
class CopyLinkButton extends StatelessWidget {
  final Uri uri;
  final String tooltip;

  const CopyLinkButton({required this.uri, required this.tooltip, super.key});

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: tooltip,
    icon: const Icon(Icons.copy_outlined),
    onPressed: () => _onPressed(context),
  );

  void _onPressed(BuildContext context) => unawaited(_copy(context));

  Future<void> _copy(BuildContext context) async {
    String message;
    try {
      await Clipboard.setData(ClipboardData(text: uri.toString()));
      message = 'Ссылка скопирована';
    } on Exception {
      message = 'Не удалось скопировать ссылку';
    }
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }
}
