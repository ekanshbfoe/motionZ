/// Feature flags and tunables. v1 reads compiled-in defaults; a remote source can replace it later.
abstract interface class RemoteConfig {
  bool flag(String key, {bool fallback = false});
  int integer(String key, {required int fallback});
  String string(String key, {required String fallback});
}

class LocalDefaultsConfig implements RemoteConfig {
  const LocalDefaultsConfig([this._values = const {}]);
  final Map<String, Object> _values;

  @override
  bool flag(String key, {bool fallback = false}) =>
      _values[key] is bool ? _values[key]! as bool : fallback;

  @override
  int integer(String key, {required int fallback}) =>
      _values[key] is int ? _values[key]! as int : fallback;

  @override
  String string(String key, {required String fallback}) =>
      _values[key] is String ? _values[key]! as String : fallback;
}
