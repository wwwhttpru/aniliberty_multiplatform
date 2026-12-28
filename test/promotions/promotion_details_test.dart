import 'package:aniliberty_multiplatform/src/datasource_v2/datasource_v2.dart';
import 'package:aniliberty_multiplatform/src/features/promotions/widget/promotions/promotion_banner_item.dart';
import 'package:flutter_test/flutter_test.dart';

import '../catalog/release_fixture.dart';

void main() {
  const ad = MediaPromotionModel(
    id: 'ad',
    image: PosterPreviewModel(optimized: PosterPreviewOptimizedModel()),
    url: 'https://example.org/campaign',
    urlLabel: '  Подробнее  ',
    isAd: true,
    adOrigin: 'Sponsor',
    adErid: '123',
    hasOverlay: true,
  );

  test(
    'shows an explicit external action for a campaign without a release',
    () {
      expect(ad.link, Uri.https('example.org', '/campaign'));
      expect(ad.actionLabel, 'Подробнее');
      expect(ad.adLabel, 'Реклама · Sponsor · erid: 123');
    },
  );

  test('does not open a campaign URL instead of the release', () {
    expect(ad.copyWith(release: discoveryRelease(1)).link, isNull);
  });

  test('suppresses missing, non-HTTPS and credential-bearing actions', () {
    for (final url in [
      null,
      '',
      'javascript:alert(1)',
      'http://example.org',
      'https://user@example.com',
    ]) {
      expect(ad.copyWith(url: url).link, isNull);
    }
  });
}
