/// Which build of the game this is, shown small in the lobby: two screens
/// that can't play online together can tell whether one of them runs an
/// old copy. The deploy passes it in with --dart-define; a build made
/// anywhere else says so.
class BuildInfo {
  /// The deploy's run, counting up with every one.
  static const number = String.fromEnvironment('BUILD_NUMBER');

  /// The commit the build was made from, shortened.
  static const commit = String.fromEnvironment('BUILD_COMMIT');

  static const label = number == '' ? 'local build' : 'build $number · $commit';
}
