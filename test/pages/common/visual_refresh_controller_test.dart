import 'dart:async';
import 'dart:io';

import 'package:PiliPlus/common/widgets/flutter/refresh_indicator.dart';
import 'package:PiliPlus/pages/common/common_controller.dart';
import 'package:PiliPlus/pages/common/visual_refresh_controller.dart';
import 'package:PiliPlus/utils/storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:material_ui/material_ui.dart'
    hide RefreshIndicator, RefreshIndicatorState;

class _TestController with VisualRefreshControllerMixin {
  _TestController(this.refreshCompleter) {
    refreshIndicatorKey = registerRefreshIndicatorKey();
  }

  final Completer<void> refreshCompleter;
  late final GlobalKey<RefreshIndicatorState> refreshIndicatorKey;
  @override
  final ScrollController scrollController = ScrollController();
  int refreshCount = 0;

  @override
  Future<void> onRefresh() {
    refreshCount++;
    return refreshCompleter.future;
  }

  void dispose() {
    unregisterRefreshIndicatorKey(refreshIndicatorKey);
    scrollController.dispose();
  }
}

class _DelegatingController
    with ScrollOrRefreshMixin
    implements VisualRefreshController {
  @override
  final ScrollController scrollController = ScrollController();
  int refreshCount = 0;
  int visualRefreshCount = 0;

  @override
  Future<void> onRefresh() async {
    refreshCount++;
  }

  @override
  Future<void> visualRefresh({bool scrollToTop = false}) async {
    visualRefreshCount++;
  }

  void dispose() => scrollController.dispose();
}

Widget _buildTestApp(
  _TestController controller, {
  bool attachIndicator = true,
}) {
  return MaterialApp(
    home: Scaffold(
      body: attachIndicator
          ? refreshIndicator(
              key: controller.refreshIndicatorKey,
              onRefresh: controller.onRefresh,
              child: ListView(
                controller: controller.scrollController,
                physics: const AlwaysScrollableScrollPhysics(),
                children: const [SizedBox(height: 1000)],
              ),
            )
          : ListView(controller: controller.scrollController),
    ),
  );
}

void main() {
  late Directory tempDir;

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp('piliplus-refresh-test-');
    Hive.init(tempDir.path);
    GStorage.setting = await Hive.openBox('setting');
    displacement = 40;
  });

  tearDownAll(() async {
    await Hive.close();
    await tempDir.delete(recursive: true);
  });

  testWidgets('visualRefresh displays one indicator until refresh completes', (
    tester,
  ) async {
    final refreshCompleter = Completer<void>();
    final controller = _TestController(refreshCompleter);
    addTearDown(controller.dispose);
    await tester.pumpWidget(_buildTestApp(controller));

    final first = controller.visualRefresh();
    final second = controller.visualRefresh();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump();

    expect(find.byType(RefreshProgressIndicator), findsOneWidget);
    expect(controller.refreshCount, 1);
    expect(identical(first, second), isTrue);

    refreshCompleter.complete();
    await tester.pumpAndSettle();

    expect(find.byType(RefreshProgressIndicator), findsNothing);
  });

  testWidgets('top reselect uses the optional visual refresh contract', (
    tester,
  ) async {
    final controller = _DelegatingController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: ListView(
          controller: controller.scrollController,
          children: const [SizedBox(height: 1000)],
        ),
      ),
    );

    controller.toTopOrRefresh();

    expect(controller.visualRefreshCount, 1);
    expect(controller.refreshCount, 0);
    await tester.pump(const Duration(milliseconds: 500));
  });

  testWidgets('visualRefresh waits for scrolling to top before refreshing', (
    tester,
  ) async {
    final refreshCompleter = Completer<void>();
    final controller = _TestController(refreshCompleter);
    addTearDown(controller.dispose);
    await tester.pumpWidget(_buildTestApp(controller));
    controller.scrollController.jumpTo(200);

    final refresh = controller.visualRefresh(scrollToTop: true);
    await tester.pump();

    expect(controller.refreshCount, 0);
    await tester.pump(const Duration(milliseconds: 550));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump();
    expect(controller.scrollController.offset, 0);
    expect(controller.refreshCount, 1);

    refreshCompleter.complete();
    await refresh;
    await tester.pumpAndSettle();
  });

  testWidgets('one controller supports multiple attached refresh views', (
    tester,
  ) async {
    final refreshCompleter = Completer<void>();
    final controller = _TestController(refreshCompleter);
    final secondKey = controller.registerRefreshIndicatorKey();
    addTearDown(() {
      controller
        ..unregisterRefreshIndicatorKey(secondKey)
        ..dispose();
    });

    await tester.pumpWidget(
      MaterialApp(
        home: Column(
          children: [
            for (final key in [controller.refreshIndicatorKey, secondKey])
              Expanded(
                child: refreshIndicator(
                  key: key,
                  onRefresh: controller.onRefresh,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                  ),
                ),
              ),
          ],
        ),
      ),
    );

    expect(tester.takeException(), isNull);

    final refresh = controller.visualRefresh();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump();
    expect(controller.refreshCount, 1);

    refreshCompleter.complete();
    await refresh;
    await tester.pumpAndSettle();

    controller.unregisterRefreshIndicatorKey(secondKey);
    final remainingRefresh = controller.visualRefresh();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump();

    expect(controller.refreshCount, 2);
    await remainingRefresh;
    await tester.pumpAndSettle();
  });

  testWidgets('visualRefresh falls back when indicator is not attached', (
    tester,
  ) async {
    final refreshCompleter = Completer<void>();
    final controller = _TestController(refreshCompleter);
    addTearDown(controller.dispose);
    await tester.pumpWidget(_buildTestApp(controller, attachIndicator: false));

    final refresh = controller.visualRefresh(scrollToTop: true);
    await tester.pump();

    expect(controller.refreshCount, 1);
    refreshCompleter.complete();
    await refresh;
  });

  test('visualRefresh handles a scroll controller without clients', () async {
    final refreshCompleter = Completer<void>();
    final controller = _TestController(refreshCompleter);
    addTearDown(controller.dispose);

    final refresh = controller.visualRefresh(scrollToTop: true);

    expect(controller.refreshCount, 1);
    refreshCompleter.complete();
    await refresh;
  });
}
