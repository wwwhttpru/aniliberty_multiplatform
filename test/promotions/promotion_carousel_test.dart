import 'package:aniliberty_multiplatform/src/datasource_v2/datasource_v2.dart';
import 'package:aniliberty_multiplatform/src/features/promotions/promotions.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../catalog/discovery_host.dart';

void main() {
  testWidgets('a paused carousel stays put, then wraps by manual navigation', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final scope = _Scope();
    addTearDown(scope.promotionsSM.close);
    await tester.pumpWidget(
      discoveryHost<PromotionsContainerOutputScope>(
        scope,
        const PromotionsBannerLayout(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('1 / 2'), findsOneWidget);
    expect(find.text('Открыть сайт'), findsOneWidget);

    await tester.tap(find.byTooltip('Приостановить показ'));
    await tester.pump(const Duration(seconds: 6));
    expect(find.text('1 / 2'), findsOneWidget);

    await tester.tap(find.byTooltip('Предыдущее промо'));
    await tester.pumpAndSettle();
    expect(find.text('2 / 2'), findsOneWidget);
    expect(find.text('Объявление'), findsOneWidget);

    await tester.tap(find.byTooltip('Продолжить показ'));
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(find.text('1 / 2'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}

class _Scope implements PromotionsContainerOutputScope {
  @override
  final promotionsSM = PromotionsSM(repository: _Promotions());
  @override
  PromotionsWM get promotionsWM => PromotionsWM(promotionsSM: promotionsSM);
}

class _Promotions implements IPromotionsRepository {
  @override
  Future<MediaPromotionsModel> readPromotionsFromNetwork() async =>
      const MediaPromotionsModel(
        promotions: [
          MediaPromotionModel(
            id: 'ad',
            image: PosterPreviewModel(optimized: PosterPreviewOptimizedModel()),
            url: 'https://example.org/campaign',
            isAd: true,
            hasOverlay: true,
          ),
          MediaPromotionModel(
            id: 'notice',
            image: PosterPreviewModel(optimized: PosterPreviewOptimizedModel()),
            title: 'Объявление',
            isAd: false,
            hasOverlay: true,
          ),
        ],
      );
}
