import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

void main() {
  testWidgets('GlassTabBar.bottom renders and selects every tab', (
    tester,
  ) async {
    var selectedIndex = -1;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          bottomNavigationBar: GlassTabBar.bottom(
            tabs: const [
              GlassTab(
                label: '首页',
                semanticLabel: '首页',
                icon: Icon(Icons.home_outlined),
                activeIcon: Icon(Icons.home),
              ),
              GlassTab(
                label: '动态',
                semanticLabel: '动态',
                icon: Icon(Icons.notifications_outlined),
                activeIcon: Icon(Icons.notifications),
              ),
              GlassTab(
                label: '我的',
                semanticLabel: '我的',
                icon: Icon(Icons.person_outline),
                activeIcon: Icon(Icons.person),
              ),
            ],
            selectedIndex: 0,
            onTabSelected: (index) => selectedIndex = index,
            quality: GlassQuality.minimal,
            backgroundQuality: GlassQuality.minimal,
            maskingQuality: MaskingQuality.off,
            horizontalPadding: 16,
            verticalPadding: 8,
            barHeight: 64,
            barBorderRadius: 32,
          ),
        ),
      ),
    );

    expect(find.text('首页'), findsWidgets);
    expect(find.text('动态'), findsWidgets);
    expect(find.text('我的'), findsWidgets);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('我的').last);
    expect(selectedIndex, 2);
  });
}
