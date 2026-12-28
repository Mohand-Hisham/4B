/// The backend an app build talks to. Matches the Android flavor names.
enum AppEnvironment {
  dev,
  staging,
  prod;

  /// Reads the flavor name. A build without a flavor (tests) counts as [dev].
  static AppEnvironment fromFlavor(String? flavor) {
    if (flavor == null) return dev;
    return values.firstWhere(
      (value) => value.name == flavor,
      orElse: () => throw ArgumentError.value(flavor, 'flavor', 'Unknown'),
    );
  }
}
