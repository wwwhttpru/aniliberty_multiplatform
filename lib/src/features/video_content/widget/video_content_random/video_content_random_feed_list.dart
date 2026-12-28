import 'package:aniliberty_multiplatform/src/core/core.dart';
import 'package:aniliberty_multiplatform/src/datasource_v2/datasource_v2.dart';
import 'package:aniliberty_multiplatform/src/features/feed/feed.dart';
import 'package:aniliberty_multiplatform/src/features/video_content/widget/common/video_content_grid_item.dart';
import 'package:aniliberty_multiplatform/src/features/video_content/widget/scope/video_content_scope.dart';
import 'package:flutter/widgets.dart';

class VideoContentRandomFeedList extends StatelessWidget {
  final MediaVideoContentsModel mediaVideoContents;

  const VideoContentRandomFeedList(this.mediaVideoContents, {super.key});

  @override
  Widget build(BuildContext context) => FeedCategoryItem(
    title: 'Последние видео',
    subtitle: 'Самые интересные видео ролики от любимой команды',
    onTap: VideoContentScope.videoContentRandomWMOf(context).openAll,
    child: _HorizontalListLayout(
      itemBuilder: (context, index) {
        final value = mediaVideoContents.mediaVideoContents[index];
        return VideoContentGridItem(
          key: ValueKey(value.id),
          videoContent: value,
          onTap: () => _onTap(context, value.url),
        );
      },
      itemCount: mediaVideoContents.mediaVideoContents.length,
    ),
  );

  void _onTap(BuildContext context, String url) {
    final wm = VideoContentScope.videoContentRandomWMOf(
      context,
      listen: false,
    );

    return wm.openVideoContent(url);
  }
}

class _HorizontalListLayout extends StatelessWidget {
  final IndexedWidgetBuilder itemBuilder;
  final int itemCount;

  const _HorizontalListLayout({
    required this.itemBuilder,
    required this.itemCount,
  });

  @override
  Widget build(BuildContext context) => ListView.separated(
    scrollDirection: Axis.horizontal,
    padding: context.spacingH,
    itemCount: itemCount,
    itemBuilder: (context, index) {
      final child = itemBuilder(context, index);
      return SizedBox(width: 300, child: child);
    },
    separatorBuilder: (context, index) => const SizedBox(
      width: FeedCategoryItem.hPadding,
    ),
  );
}
