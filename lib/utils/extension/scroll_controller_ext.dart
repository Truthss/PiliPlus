import 'package:flutter/widgets.dart'
    show ScrollController, Curves, ScrollPosition;

extension ScrollControllerExt on ScrollController {
  Future<void> animToTop() => animTo(0);

  Future<void> animTo(
    double offset, {
    Duration duration = const Duration(milliseconds: 500),
  }) async {
    if (!hasClients) return;
    await position.animTo(offset, duration: duration);
  }

  void jumpToTop() {
    if (!hasClients) return;
    position.jumpToTop();
  }
}

extension ScrollPositionExt on ScrollPosition {
  void animToTop() => animTo(0);

  Future<void> animTo(
    double offset, {
    Duration duration = const Duration(milliseconds: 500),
  }) async {
    if ((offset - pixels).abs() >= viewportDimension * 7) {
      jumpTo(offset);
      return;
    } else {
      await animateTo(
        offset,
        duration: duration,
        curve: Curves.easeInOut,
      );
    }
  }

  void jumpToTop() {
    jumpTo(0);
  }
}
