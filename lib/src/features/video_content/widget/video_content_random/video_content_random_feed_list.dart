import 'package:aniliberty_multiplatform/src/core/core.dart';
import 'package:aniliberty_multiplatform/src/datasource_v2/datasource_v2.dart';
import 'package:aniliberty_multiplatform/src/features/feed/feed.dart';
import 'package:aniliberty_multiplatform/src/features/video_content/domain/domain.dart';
import 'package:aniliberty_multiplatform/src/features/video_content/widget/common/video_content_grid_item.dart';
import 'package:aniliberty_multiplatform/src/features/video_content/widget/consumer/video_content_random_state_consumer.dart';
import 'package:aniliberty_multiplatform/src/features/video_content/widget/scope/video_content_scope.dart';
import 'package:aniliberty_multiplatform/src/features/video_content/widget/widget_model/video_content_random_wm.dart';
import 'package:material_ui/material_ui.dart';

/// Feed list widget for displaying random video content.
class VideoContentRandomFeedList extends StatefulWidget {
  /// Creates a new instance of [VideoContentRandomFeedList].
  const VideoContentRandomFeedList({super.key});

  @override
  State<VideoContentRandomFeedList> createState() =>
      _VideoContentRandomFeedListState();
}

class _VideoContentRandomFeedListState
    extends State<VideoContentRandomFeedList> {
  late final IVideoContentRandomWM _videoContentRandomWM;

  @override
  void initState() {
    super.initState();
    _videoContentRandomWM = VideoContentScope.videoContentRandomWMOf(
      context,
      listen: false,
    );

    _videoContentRandomWM.read();
  }

  @override
  Widget build(BuildContext context) => FeedCategoryItem(
    title: 'Последние видео',
    subtitle: 'Самые интересные видео ролики от любимой команды',
    onTap: _videoContentRandomWM.openAll,
    child: VideoContentRandomStateBuilder(
      builder: (context, state, _) => AnimateSwitchLayout(
        child: state.map<Widget>(
          idle: (_) => const ProgressLayout(),
          progress: (_) => const ProgressLayout(),
          success: (success) => _SuccessLayout(success.mediaVideoContents),
          error: (_) => ErrorLayout(onTap: _videoContentRandomWM.read),
        ),
      ),
    ),
  );
}

class _SuccessLayout extends StatelessWidget {
  final MediaVideoContentsModel mediaVideoContents;

  const _SuccessLayout(this.mediaVideoContents);

  @override
  Widget build(BuildContext context) {
    final videos = mediaVideoContents.mediaVideoContents;
    if (videos.isEmpty) return const Center(child: Text('Пока нет видео'));
    return ListView.separated(
      scrollDirection: Axis.horizontal,
      padding: context.spacingH,
      itemCount: videos.length,
      itemBuilder: (context, index) {
        final video = videos.elementAtOrNull(index);
        if (video == null) return null;
        return SizedBox(
          width: 300,
          child: VideoContentGridItem(
            key: ValueKey(video.id),
            videoContent: video,
          ),
        );
      },
      separatorBuilder: (context, index) => const SizedBox(
        width: FeedCategoryItem.hPadding,
      ),
    );
  }
}
