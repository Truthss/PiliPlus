import 'package:PiliPlus/common/widgets/flutter/refresh_indicator.dart';
import 'package:PiliPlus/utils/extension/scroll_controller_ext.dart';
import 'package:flutter/material.dart' show GlobalKey, ScrollController;

abstract interface class VisualRefreshController {
  Future<void> visualRefresh({bool scrollToTop = false});
}

mixin VisualRefreshControllerMixin implements VisualRefreshController {
  final List<GlobalKey<RefreshIndicatorState>> _refreshIndicatorKeys = [];

  Future<void>? _visualRefreshFuture;

  ScrollController get scrollController;
  Future<void> onRefresh();

  GlobalKey<RefreshIndicatorState> registerRefreshIndicatorKey() {
    final key = GlobalKey<RefreshIndicatorState>();
    _refreshIndicatorKeys.add(key);
    return key;
  }

  void unregisterRefreshIndicatorKey(
    GlobalKey<RefreshIndicatorState> key,
  ) {
    _refreshIndicatorKeys.remove(key);
  }

  @override
  Future<void> visualRefresh({bool scrollToTop = false}) {
    return _visualRefreshFuture ??= _runVisualRefresh(
      scrollToTop: scrollToTop,
    ).whenComplete(() => _visualRefreshFuture = null);
  }

  Future<void> _runVisualRefresh({required bool scrollToTop}) async {
    if (scrollToTop && scrollController.hasClients) {
      await scrollController.animToTop();
    }
    return _activeRefreshIndicatorState?.show() ?? onRefresh();
  }

  RefreshIndicatorState? get _activeRefreshIndicatorState {
    for (final key in _refreshIndicatorKeys.reversed) {
      if (key.currentState case final state?) {
        return state;
      }
    }
    return null;
  }

  void toTopOrRefresh() {
    if (!scrollController.hasClients) {
      return;
    }
    if (scrollController.position.pixels == 0) {
      visualRefresh();
    } else {
      scrollController.animToTop();
    }
  }
}
