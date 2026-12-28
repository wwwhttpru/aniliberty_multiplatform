import 'dart:async';

import 'package:aniliberty_multiplatform/src/features/release/domain/domain.dart';
import 'package:meta/meta.dart';

abstract interface class IReleasesLatestAllWM {
  /// Loads the linked page or retries its initial request.
  void read();

  /// Continues from the last successfully loaded page.
  void readMore();

  /// Prepends the page before the earliest loaded release.
  void readPrevious();
}

@immutable
class ReleasesLatestAllWM implements IReleasesLatestAllWM {
  /// Same page boundaries as /anime/releases/latest on the website.
  static const _pageSize = 42;
  final ReleasesSM _releasesSM;

  const ReleasesLatestAllWM({required this._releasesSM});

  @override
  void read() {
    final state = _releasesSM.state;
    if (state.isProgress || state.isSuccess) {
      return;
    }

    readMore();
  }

  @override
  void readMore() => unawaited(_releasesSM.readLatest(_pageSize));

  @override
  void readPrevious() =>
      unawaited(_releasesSM.readLatest(_pageSize, previousPage: true));
}
