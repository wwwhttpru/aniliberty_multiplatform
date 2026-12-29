import 'package:aniliberty_multiplatform/src/core/core.dart';
import 'package:aniliberty_multiplatform/src/datasource_v2/datasource_v2.dart';
import 'package:aniliberty_multiplatform/src/features/feed/feed.dart';
import 'package:aniliberty_multiplatform/src/features/video_content/di/di.dart';
import 'package:aniliberty_multiplatform/src/features/video_content/domain/domain.dart';
import 'package:aniliberty_multiplatform/src/features/video_content/widget/common/video_content_grid_item.dart';
import 'package:flutter/widgets.dart';

class VideoContentRandomFeedList
    extends FeedSection<VideoContentState, MediaVideoContentsModel> {
  final VideoContentContainerOutputScope _scope;

  const VideoContentRandomFeedList(this._scope, {super.key});

  @override
  VideoContentSM get source => _scope.videoContentRandomSM;

  @override
  void read() => _scope.videoContentRandomWM.read();

  @override
  bool hasError(VideoContentState state) => state.isError;

  @override
  MediaVideoContentsModel? dataOf(VideoContentState state) =>
      state.mapOrNull(success: (value) => value.mediaVideoContents);

  @override
  Widget buildContent(
    BuildContext context,
    MediaVideoContentsModel mediaVideoContents,
  ) => FeedCategoryItem(
    title: 'Последние видео',
    subtitle: 'Самые интересные видео ролики от любимой команды',
    onTap: _scope.videoContentRandomWM.openAll,
    child: _HorizontalListLayout(
      itemBuilder: (context, index) {
        final value = mediaVideoContents.mediaVideoContents.elementAtOrNull(
          index,
        );
        if (value == null) {
          return const SizedBox.shrink();
        }

        return VideoContentGridItem(
          key: ValueKey(value.id),
          videoContent: value,
          onTap: () => _openVideo(value.url),
        );
      },
      itemCount: mediaVideoContents.mediaVideoContents.length,
    ),
  );

  void _openVideo(String url) =>
      _scope.videoContentRandomWM.openVideoContent(url);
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
