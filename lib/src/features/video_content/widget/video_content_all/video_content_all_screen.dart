import 'package:aniliberty_multiplatform/src/common/widget/first_page.dart';
import 'package:aniliberty_multiplatform/src/common/widget/previous_pages.dart';
import 'package:aniliberty_multiplatform/src/core/core.dart';
import 'package:aniliberty_multiplatform/src/datasource_v2/datasource_v2.dart';
import 'package:aniliberty_multiplatform/src/features/video_content/domain/domain.dart';
import 'package:aniliberty_multiplatform/src/features/video_content/router/video_content_route.dart';
import 'package:aniliberty_multiplatform/src/features/video_content/widget/common/video_content_grid_item.dart';
import 'package:aniliberty_multiplatform/src/features/video_content/widget/consumer/video_content_all_state_consumer.dart';
import 'package:aniliberty_multiplatform/src/features/video_content/widget/scope/video_content_scope.dart';
import 'package:aniliberty_multiplatform/src/features/video_content/widget/widget_model/video_content_all_wm.dart';
import 'package:material_ui/material_ui.dart';

/// Screen for displaying all video content.
class VideoContentAllScreen extends StatefulWidget {
  final int firstPage;
  const VideoContentAllScreen({this.firstPage = 1, super.key});

  @override
  State<VideoContentAllScreen> createState() => _VideoContentAllScreenState();
}

class _VideoContentAllScreenState extends State<VideoContentAllScreen> {
  late final IVideoContentAllWM _videoContentAllWM;

  @override
  void initState() {
    super.initState();
    _videoContentAllWM = VideoContentScope.videoContentAllWMOf(
      context,
      listen: false,
    );

    _open();
  }

  @override
  void didUpdateWidget(VideoContentAllScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.firstPage != oldWidget.firstPage) _open();
  }

  void _open() => _videoContentAllWM.read(firstPage: widget.firstPage);

  void _first() =>
      goToFirstPage(context, const VideoContentRoute().videoContent);

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Новые видео'),
      leading: BackButton(onPressed: _videoContentAllWM.close),
    ),
    body: VideoContentAllStateBuilder(
      builder: (context, state, _) => state.map<Widget>(
        idle: (_) => const ProgressLayout(),
        progress: (_) => const ProgressLayout(),
        success: (success) => _SuccessLayout(
          mediaVideoContents: success.mediaVideoContents,
          firstPage: success.firstPage,
          more: success.more,
          requestingPrevious: success.requestingPrevious,
          hasMore: !success.pagination.isEndOfPage,
          onLoadMore: _videoContentAllWM.loadMore,
          onPrevious: () => _videoContentAllWM.loadMore(previous: true),
          onFirst: _first,
        ),
        error: (_) => Column(
          children: [
            PreviousPages(firstPage: widget.firstPage, onFirst: _first),
            Expanded(child: ErrorLayout(onTap: _open)),
          ],
        ),
      ),
    ),
  );
}

class _SuccessLayout extends StatelessWidget {
  final MediaVideoContentsModel mediaVideoContents;
  final VideoPageStatus more;
  final int firstPage;
  final bool hasMore;
  final bool requestingPrevious;
  final VoidCallback onLoadMore;
  final VoidCallback onPrevious;
  final VoidCallback onFirst;

  const _SuccessLayout({
    required this.mediaVideoContents,
    required this.more,
    required this.firstPage,
    required this.hasMore,
    required this.requestingPrevious,
    required this.onLoadMore,
    required this.onPrevious,
    required this.onFirst,
  });

  @override
  Widget build(BuildContext context) {
    final videos = mediaVideoContents.mediaVideoContents;
    return CustomScrollView(
      scrollCacheExtent: const ScrollCacheExtent.pixels(1000),
      slivers: [
        if (firstPage > 1)
          SliverToBoxAdapter(
            child: PreviousPages(
              firstPage: firstPage,
              onFirst: onFirst,
              onPrevious: videos.isEmpty ? null : onPrevious,
              busy: more == VideoPageStatus.loading,
              loading: requestingPrevious && more == VideoPageStatus.loading,
              failed: requestingPrevious && more == VideoPageStatus.failed,
            ),
          ),
        if (videos.isEmpty)
          SliverFillRemaining(
            hasScrollBody: false,
            child: Center(
              child: Text(
                firstPage > 1 ? 'На этой странице нет видео' : 'Пока нет видео',
              ),
            ),
          )
        else
          SliverPadding(
            padding: context.spacingAll,
            sliver: SliverGrid.builder(
              gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 330,
                mainAxisExtent:
                    180 + MediaQuery.textScalerOf(context).scale(120),
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
              ),
              itemBuilder: (context, index) {
                final content = videos.elementAtOrNull(index);
                if (content == null) return null;
                return VideoContentGridItem(
                  videoContent: content,
                  key: ValueKey(content.id),
                );
              },
              itemCount: videos.length,
            ),
          ),
        if (hasMore &&
            videos.isNotEmpty &&
            !(requestingPrevious && more == VideoPageStatus.loading))
          SliverToBoxAdapter(
            child: SafeArea(
              top: false,
              child: Center(
                child: switch (requestingPrevious
                    ? VideoPageStatus.ready
                    : more) {
                  VideoPageStatus.loading => const ProgressLayout(),
                  VideoPageStatus.ready => TextButton(
                    onPressed: onLoadMore,
                    child: const Text('Показать ещё'),
                  ),
                  VideoPageStatus.failed => TextButton(
                    onPressed: onLoadMore,
                    child: const Text('Повторить загрузку'),
                  ),
                },
              ),
            ),
          ),
      ],
    );
  }
}
