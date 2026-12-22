import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../game/progress.dart';

/// A child's animal. A child who cannot read knows their animal, and the grown-up knows which child has which.
enum Avatar {
  fox,
  panda,
  frog,
  unicorn,
  rabbit,
  penguin,
  tiger,
  bear;

  /// Asset name. tools/pictures.tsv uses the same names.
  String get picture => 'avatar_$name';
}

/// One child.
final class Profile {
  const Profile(this.id, this.avatar);

  final String id;
  final Avatar avatar;

  Map<String, Object?> toJson() => {'id': id, 'avatar': avatar.name};

  /// Null for an animal this version does not have.
  static Profile? fromJson(Map<String, Object?> json) => switch (Avatar.values.asNameMap()[json['avatar']]) {
    final avatar? => Profile(json['id'] as String, avatar),
    null => null,
  };

  @override
  bool operator ==(Object other) => other is Profile && other.id == id && other.avatar == avatar;

  @override
  int get hashCode => Object.hash(id, avatar);

  @override
  String toString() => 'Profile($id, ${avatar.name})';
}

/// Where the children and their progress are kept.
abstract interface class ProfileStore {
  Future<List<Profile>> loadProfiles();

  Future<void> saveProfiles(List<Profile> profiles);

  /// A child with no stored progress starts fresh.
  Future<Progress> loadProgress(String profileId);

  Future<void> saveProgress(String profileId, Progress progress);

  Future<void> deleteProgress(String profileId);
}

/// The device's shared preferences: one list of children, and one progress JSON per child.
final class PrefsProfileStore implements ProfileStore {
  final _prefs = SharedPreferencesAsync();

  static const _profiles = 'profiles';

  static String _progress(String profileId) => 'progress_$profileId';

  @override
  Future<List<Profile>> loadProfiles() async {
    final json = await _prefs.getString(_profiles);
    if (json == null) return [];
    return [for (final it in jsonDecode(json) as List<Object?>) ?Profile.fromJson(it as Map<String, Object?>)];
  }

  @override
  Future<void> saveProfiles(List<Profile> profiles) =>
      _prefs.setString(_profiles, jsonEncode([for (final it in profiles) it.toJson()]));

  @override
  Future<Progress> loadProgress(String profileId) async {
    final json = await _prefs.getString(_progress(profileId));
    return json == null ? const Progress() : Progress.fromJson(jsonDecode(json) as Map<String, Object?>);
  }

  @override
  Future<void> saveProgress(String profileId, Progress progress) =>
      _prefs.setString(_progress(profileId), jsonEncode(progress.toJson()));

  @override
  Future<void> deleteProgress(String profileId) => _prefs.remove(_progress(profileId));
}

/// Keeps everything in memory, for tests.
final class MemoryProfileStore implements ProfileStore {
  MemoryProfileStore([List<Profile> profiles = const [], Map<String, Progress> progress = const {}])
    : profiles = [...profiles],
      progress = {...progress};

  List<Profile> profiles;
  final Map<String, Progress> progress;

  @override
  Future<List<Profile>> loadProfiles() async => [...profiles];

  @override
  Future<void> saveProfiles(List<Profile> profiles) async => this.profiles = [...profiles];

  @override
  Future<Progress> loadProgress(String profileId) async => progress[profileId] ?? const Progress();

  @override
  Future<void> saveProgress(String profileId, Progress progress) async => this.progress[profileId] = progress;

  @override
  Future<void> deleteProgress(String profileId) async => progress.remove(profileId);
}
