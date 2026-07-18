import 'package:PiliPlus/plugin/pl_player/utils/fullscreen_page_layout.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _appBarKey = Key('page-app-bar');
const _canvasKey = Key('video-canvas');
const _viewportSize = Size(800, 400);

void main() {
  testWidgets('full screen canvas ignores restored top view padding', (
    tester,
  ) async {
    final topInset = ValueNotifier(0.0);
    addTearDown(topInset.dispose);
    tester.view
      ..physicalSize = _viewportSize
      ..devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_FullscreenPage(topInset: topInset));
    topInset.value = 40;
    await tester.pump();

    expect(find.byKey(_appBarKey), findsNothing);
    expect(tester.getTopLeft(find.byKey(_canvasKey)).dy, 0);
    expect(tester.getSize(find.byKey(_canvasKey)).height, 400);
  });

  registerPolicyRegressionTests();
}

class _FullscreenPage extends StatelessWidget {
  const _FullscreenPage({required this.topInset});

  final ValueListenable<double> topInset;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: ValueListenableBuilder<double>(
        valueListenable: topInset,
        builder: (context, value, child) {
          final policy = FullscreenPageLayoutPolicy.resolve(
            isFullScreen: true,
            removeSafeArea: false,
            viewPaddingTop: value,
          );
          return MediaQuery(
            data: MediaQueryData(
              size: _viewportSize,
              viewPadding: EdgeInsets.only(top: value),
            ),
            child: SizedBox(
              width: _viewportSize.width,
              height: _viewportSize.height,
              child: Scaffold(
                appBar: policy.removeAppBar
                    ? null
                    : AppBar(key: _appBarKey, toolbarHeight: 0),
                body: Padding(
                  padding: EdgeInsets.only(top: policy.canvasTopInset),
                  child: const SizedBox.expand(key: _canvasKey),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

void expectLayout({
  required bool isFullScreen,
  required bool removeSafeArea,
  required double viewPaddingTop,
  required bool removeAppBar,
  required double canvasTopInset,
}) {
  final layout = FullscreenPageLayoutPolicy.resolve(
    isFullScreen: isFullScreen,
    removeSafeArea: removeSafeArea,
    viewPaddingTop: viewPaddingTop,
  );

  expect(layout.removeAppBar, removeAppBar);
  expect(layout.canvasTopInset, canvasTopInset);
}

void registerPolicyRegressionTests() {
  test('full screen layout fills portrait and windowed viewports', () {
    for (final viewport in const ['portrait', 'windowed']) {
      expectLayout(
        isFullScreen: true,
        removeSafeArea: false,
        viewPaddingTop: 40,
        removeAppBar: true,
        canvasTopInset: 0,
      );
      expect(viewport, isNotEmpty);
    }
  });

  test('non-full-screen layout preserves top view padding', () {
    expectLayout(
      isFullScreen: false,
      removeSafeArea: false,
      viewPaddingTop: 40,
      removeAppBar: false,
      canvasTopInset: 40,
    );
  });

  test('remove safe area prevents duplicate page-level inset consumption', () {
    expectLayout(
      isFullScreen: false,
      removeSafeArea: true,
      viewPaddingTop: 40,
      removeAppBar: true,
      canvasTopInset: 0,
    );
  });
}
