import 'dart:async';

import 'package:aniliberty_multiplatform/src/core/core.dart';
import 'package:aniliberty_multiplatform/src/datasource_v2/datasource_v2.dart';
import 'package:aniliberty_multiplatform/src/features/feed/feed.dart';
import 'package:aniliberty_multiplatform/src/features/promotions/di/di.dart';
import 'package:aniliberty_multiplatform/src/features/promotions/domain/domain.dart';
import 'package:aniliberty_multiplatform/src/features/promotions/widget/promotions/promotion_banner_item.dart';
import 'package:material_ui/material_ui.dart';

class PromotionsFeedSection
    extends FeedSection<PromotionsState, MediaPromotionsModel> {
  final PromotionsContainerOutputScope _scope;

  const PromotionsFeedSection(this._scope, {super.key});

  @override
  PromotionsSM get source => _scope.promotionsSM;

  @override
  void read() => _scope.promotionsWM.read();

  @override
  bool hasError(PromotionsState state) => state.isError;

  @override
  MediaPromotionsModel? dataOf(PromotionsState state) =>
      state.mapOrNull(success: (value) => value.mediaPromotions);

  @override
  Widget buildContent(
    BuildContext context,
    MediaPromotionsModel mediaPromotions,
  ) {
    if (mediaPromotions.promotions.isEmpty) {
      return const SizedBox.shrink();
    }

    return Padding(
      padding: context.spacingAll.copyWith(bottom: 24),
      child: SizedBox(
        height: 320,
        child: PromotionsBannerLayout(mediaPromotions),
      ),
    );
  }
}

class PromotionsBannerLayout extends StatefulWidget {
  final MediaPromotionsModel mediaPromotions;

  const PromotionsBannerLayout(this.mediaPromotions, {super.key});

  @override
  State<PromotionsBannerLayout> createState() => _PromotionsBannerLayoutState();
}

class _PromotionsBannerLayoutState extends State<PromotionsBannerLayout> {
  late final PageController _controller;
  late Timer _autoScrollTimer;

  @override
  void initState() {
    super.initState();
    _controller = PageController();
    _autoScrollTimer = Timer.periodic(
      const Duration(seconds: 5),
      (_) => _onAutoScroll(),
    );
  }

  @override
  void dispose() {
    _autoScrollTimer.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      PageView.builder(
        controller: _controller,
        itemCount: widget.mediaPromotions.promotions.length,
        itemBuilder: (context, index) {
          final value = widget.mediaPromotions.promotions[index];
          return PromotionBannerItem(
            key: ValueKey(value.id),
            mediaPromotion: value,
          );
        },
      ),
      Positioned(
        bottom: 24,
        right: 24,
        child: _Buttons(onLeftTap: _onLeftTap, onRightTap: _onRightTap),
      ),
    ],
  );

  void _resetAutoScrollTimer() {
    _autoScrollTimer.cancel();
    _autoScrollTimer = Timer.periodic(
      const Duration(seconds: 5),
      (_) => _onAutoScroll(),
    );
  }

  void _onAutoScroll() {
    if (!_controller.hasClients || !mounted) {
      return;
    }

    final length = widget.mediaPromotions.promotions.length;
    final currentIndex = _controller.page?.round() ?? 0;

    if (currentIndex == length - 1) {
      _controller.animateToPage(
        0,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
      return;
    }

    _controller.animateToPage(
      currentIndex + 1,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeInOut,
    );
  }

  void _onLeftTap() {
    if (!_controller.hasClients) {
      return;
    }

    _resetAutoScrollTimer();
    final length = widget.mediaPromotions.promotions.length;
    final currentIndex = _controller.page?.round() ?? 0;

    if (currentIndex == 0) {
      _controller.animateToPage(
        length - 1,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
      return;
    }

    _controller.animateToPage(
      currentIndex - 1,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeInOut,
    );
  }

  void _onRightTap() {
    if (!_controller.hasClients) {
      return;
    }

    _resetAutoScrollTimer();
    final length = widget.mediaPromotions.promotions.length;
    final currentIndex = _controller.page?.round() ?? 0;

    if (currentIndex == length - 1) {
      _controller.animateToPage(
        0,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
      return;
    }

    _controller.animateToPage(
      currentIndex + 1,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeInOut,
    );
  }
}

class _Buttons extends StatelessWidget {
  final VoidCallback onLeftTap;
  final VoidCallback onRightTap;

  const _Buttons({required this.onLeftTap, required this.onRightTap});

  @override
  Widget build(BuildContext context) => Row(
    children: [
      _Button(icon: Icons.chevron_left, onTap: onLeftTap),
      const SizedBox(width: 4),
      _Button(icon: Icons.chevron_right, onTap: onRightTap),
    ],
  );
}

class _Button extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;

  const _Button({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) => IconButton.filledTonal(
    style: IconButton.styleFrom(
      minimumSize: const Size.square(36),
      fixedSize: const Size.square(36),
      padding: EdgeInsets.zero,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(8)),
      ),
      foregroundColor: Colors.white,
      backgroundColor: const Color(0x1affffff),
    ),
    icon: Icon(icon, size: 20),
    onPressed: onTap,
  );
}
