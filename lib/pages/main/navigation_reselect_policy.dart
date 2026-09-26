/// The action to take when a navigation item is selected again.
enum NavigationReselectAction { none, visualRefresh, toTopOrRefresh }

/// Determines how repeated navigation-item selections should be handled.
class NavigationReselectPolicy {
  const NavigationReselectPolicy._();

  static const Duration reselectThreshold = Duration(milliseconds: 500);

  static NavigationReselectAction decide<T>({
    required T selectedItem,
    required T tappedItem,
    required bool isRefreshable,
    required Duration elapsed,
  }) {
    if (selectedItem != tappedItem || !isRefreshable) {
      return NavigationReselectAction.none;
    }

    return elapsed < reselectThreshold
        ? NavigationReselectAction.visualRefresh
        : NavigationReselectAction.toTopOrRefresh;
  }
}
