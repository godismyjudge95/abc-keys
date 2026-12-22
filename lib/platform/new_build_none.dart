/// The phone app updates itself through lib/update/updater.dart instead.
abstract final class NewBuild {
  static void watch({required bool Function() idle}) {}
}
