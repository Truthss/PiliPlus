class FullscreenPageLayoutPolicy {
  const FullscreenPageLayoutPolicy._({
    required this.removeAppBar,
    required this.canvasTopInset,
  });

  final bool removeAppBar;
  final double canvasTopInset;

  factory FullscreenPageLayoutPolicy.resolve({
    required bool isFullScreen,
    required bool removeSafeArea,
    required double viewPaddingTop,
  }) {
    return FullscreenPageLayoutPolicy._(
      removeAppBar: removeSafeArea || isFullScreen,
      canvasTopInset: isFullScreen || removeSafeArea ? 0 : viewPaddingTop,
    );
  }
}
