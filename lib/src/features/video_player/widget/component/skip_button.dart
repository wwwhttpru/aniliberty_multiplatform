import 'package:aniliberty_multiplatform/src/features/video_player/widget/scope/scope.dart';
import 'package:material_ui/material_ui.dart';

class SkipButton extends StatelessWidget {
  const SkipButton({super.key});

  @override
  Widget build(BuildContext context) {
    final skip = PlayerEpisodeScope.containerOf(context).playbackSkip;
    return StreamBuilder(
      stream: skip.prompts,
      initialData: skip.prompt,
      builder: (context, snapshot) {
        final prompt = snapshot.data;
        if (prompt == null) return const SizedBox.shrink();
        final seconds = prompt.seconds;
        return Wrap(
          alignment: WrapAlignment.end,
          spacing: 4,
          children: [
            ElevatedButton(
              onPressed: skip.skip,
              child: Text(
                seconds == null ? 'Пропустить' : 'Пропустить через $seconds с',
              ),
            ),
            if (seconds != null)
              ElevatedButton(
                onPressed: skip.cancel,
                child: const Text('Отмена'),
              ),
          ],
        );
      },
    );
  }
}
