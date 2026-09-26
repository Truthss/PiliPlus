import 'package:PiliPlus/pages/main/navigation_reselect_policy.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('same refreshable item at or after 500ms goes to top or refresh', () {
    final action = NavigationReselectPolicy.decide(
      selectedItem: 'home',
      tappedItem: 'home',
      isRefreshable: true,
      elapsed: const Duration(milliseconds: 501),
    );

    expect(action, NavigationReselectAction.toTopOrRefresh);
  });

  test('same refreshable item before 500ms performs a visual refresh', () {
    final action = NavigationReselectPolicy.decide(
      selectedItem: 'home',
      tappedItem: 'home',
      isRefreshable: true,
      elapsed: const Duration(milliseconds: 499),
    );

    expect(action, NavigationReselectAction.visualRefresh);
  });

  test('same refreshable item at exactly 500ms goes to top or refresh', () {
    final action = NavigationReselectPolicy.decide(
      selectedItem: 'dynamics',
      tappedItem: 'dynamics',
      isRefreshable: true,
      elapsed: const Duration(milliseconds: 500),
    );

    expect(action, NavigationReselectAction.toTopOrRefresh);
  });

  test('switching items has no reselect action', () {
    final action = NavigationReselectPolicy.decide(
      selectedItem: 'home',
      tappedItem: 'dynamics',
      isRefreshable: true,
      elapsed: const Duration(milliseconds: 100),
    );

    expect(action, NavigationReselectAction.none);
  });

  test('same non-refreshable mine item has no reselect action', () {
    final action = NavigationReselectPolicy.decide(
      selectedItem: 'mine',
      tappedItem: 'mine',
      isRefreshable: false,
      elapsed: const Duration(milliseconds: 1000),
    );

    expect(action, NavigationReselectAction.none);
  });
}
