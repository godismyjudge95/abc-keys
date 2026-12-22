/// A published release and its APK.
typedef Release = ({String version, Uri apk});

/// Where GitHub sends a request for the latest release. It skips drafts and prereleases.
final latestReleaseUrl = Uri.parse('$_releases/latest');

const _releases = 'https://github.com/godismyjudge95/abc-keys/releases';
final _tagUrl = RegExp('^${RegExp.escape(_releases)}/tag/(v?\\d+\\.\\d+\\.\\d+)\$');

/// The release that [latestReleaseUrl] redirects to, from the redirect's Location header
/// (".../releases/tag/v2.2.0"), or null for anything else. The APK has the same name in every release, as
/// tools/release-android.sh publishes it. The version is the tag without its leading v.
Release? releaseFromLocation(String? location) {
  final tag = _tagUrl.firstMatch(location?.trim() ?? '')?.group(1);
  if (tag == null) return null;
  return (
    version: tag.startsWith('v') ? tag.substring(1) : tag,
    apk: Uri.parse('$_releases/download/$tag/abc-keys.apk'),
  );
}
