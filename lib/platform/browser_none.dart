/// The phone app has no browser around it: it is always full screen and opens no links.
abstract final class Browser {
  static const available = false;

  static void toggleFullScreen() {}

  static void open(String url) {}
}
