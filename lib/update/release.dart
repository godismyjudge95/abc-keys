import 'dart:convert';

/// A published release that has the APK.
typedef Release = ({String version, Uri apk});

/// The APK's name in every release. tools/release-android.sh keeps it the same.
const apkName = 'abc-keys.apk';

/// The release in GitHub's "latest release" JSON, or null for a draft, a prerelease, a release without the APK, or
/// anything that is not that JSON. The version is the tag without its leading v.
Release? parseLatestRelease(String json) {
  try {
    if (jsonDecode(json) case {
      'tag_name': String tag,
      'draft': false,
      'prerelease': false,
      'assets': List<Object?> assets,
    }) {
      for (final asset in assets) {
        if (asset case {'name': apkName, 'browser_download_url': String url}) {
          return (version: tag.startsWith('v') ? tag.substring(1) : tag, apk: Uri.parse(url));
        }
      }
    }
  } on FormatException {
    return null;
  }
  return null;
}
