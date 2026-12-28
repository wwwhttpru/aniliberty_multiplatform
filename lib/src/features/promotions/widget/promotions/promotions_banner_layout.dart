import 'dart:async';

import 'package:aniliberty_multiplatform/src/core/core.dart';
import 'package:aniliberty_multiplatform/src/datasource_v2/datasource_v2.dart';
import 'package:aniliberty_multiplatform/src/features/promotions/domain/domain.dart';
import 'package:aniliberty_multiplatform/src/features/promotions/widget/consumer/promotions_state_consumer.dart';
import 'package:aniliberty_multiplatform/src/features/promotions/widget/promotions/promotion_banner_item.dart';
import 'package:aniliberty_multiplatform/src/features/promotions/widget/scope/promotions_scope.dart';
import 'package:aniliberty_multiplatform/src/features/promotions/widget/widget_model/promotions_wm.dart';
import 'package:material_ui/material_ui.dart';

class PromotionsBannerLayout extends StatefulWidget {
  const PromotionsBannerLayout({super.key});

  @override
  State<PromotionsBannerLayout> createState() => _PromotionsBannerLayoutState();
}

class _PromotionsBannerLayoutState extends State<PromotionsBannerLayout> {
  late final IPromotionsWM _promotionsWM;

  @override
  void initState() {
    super.initState();
    _promotionsWM = PromotionsScope.promotionsWMOf(
      context,
      listen: false,
    );

    _promotionsWM.read();
  }

  @override
  Widget build(BuildContext context) => PromotionsStateBuilder(
    builder: (context, state, _) {
      final child = state.map<Widget?>(
        idle: (_) => const ProgressLayout(),
        progress: (_) => const ProgressLayout(),
        success: (value) {
          if (value.mediaPromotions.promotions.isEmpty) return null;
          return _SuccessLayout(value.mediaPromotions);
        },
        error: (_) => ErrorLayout(onTap: _promotionsWM.read),
      );
      if (child == null) return const SizedBox.shrink();
      return SizedBox(height: 320, child: child);
    },
  );
}

class _SuccessLayout extends StatefulWidget {
  final MediaPromotionsModel mediaPromotions;

  const _SuccessLayout(this.mediaPromotions);

  @override
  State<_SuccessLayout> createState() => _SuccessLayoutState();
}

class _SuccessLayoutState extends State<_SuccessLayout> {
  final _controller = PageController();
  Timer? _timer;
  int _current = 0;
  bool _paused = false;

  int get _count => widget.mediaPromotions.promotions.length;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _resetTimer();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      PageView.builder(
        controller: _controller,
        itemCount: _count,
        onPageChanged: _onPageChanged,
        itemBuilder: (context, index) {
          final value = widget.mediaPromotions.promotions.elementAtOrNull(
            index,
          );
          if (value == null) return null;
          return PromotionBannerItem(
            key: ValueKey(value.id),
            mediaPromotion: value,
          );
        },
      ),
      if (_count > 1)
        Positioned(
          bottom: 4,
          left: 8,
          right: 8,
          child: Row(
            children: [
              if (!MediaQuery.disableAnimationsOf(context))
                IconButton(
                  tooltip: _paused ? 'Продолжить показ' : 'Приостановить показ',
                  color: Colors.white,
                  onPressed: _togglePause,
                  icon: Icon(_paused ? Icons.play_arrow : Icons.pause),
                ),
              const Spacer(),
              IconButton(
                tooltip: 'Предыдущее промо',
                color: Colors.white,
                onPressed: _previous,
                icon: const Icon(Icons.chevron_left),
              ),
              PopupMenuButton<int>(
                tooltip: 'Выбрать промо',
                onSelected: _goTo,
                itemBuilder: (context) => [
                  for (final (index, item)
                      in widget.mediaPromotions.promotions.indexed)
                    PopupMenuItem(
                      value: index,
                      child: Text(
                        item.title ?? item.urlLabel ?? 'Промо ${index + 1}',
                      ),
                    ),
                ],
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: Text(
                    '${_current + 1} / $_count',
                    style: const TextStyle(color: Colors.white),
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Следующее промо',
                color: Colors.white,
                onPressed: _next,
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
        ),
    ],
  );

  void _togglePause() {
    setState(() => _paused = !_paused);
    _resetTimer();
  }

  void _resetTimer() {
    _timer?.cancel();
    if (_count < 2 || _paused || MediaQuery.disableAnimationsOf(context)) {
      return;
    }
    _timer = Timer(const Duration(seconds: 5), _next);
  }

  void _onPageChanged(int index) {
    setState(() => _current = index);
    _resetTimer();
  }

  void _previous() => _goTo((_current - 1) % _count);

  void _next() {
    if (!mounted) return;
    _goTo((_current + 1) % _count);
  }

  void _goTo(int index) {
    if (!_controller.hasClients) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.jumpToPage(index);
      return;
    }
    unawaited(
      _controller.animateToPage(
        index,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      ),
    );
  }
}
