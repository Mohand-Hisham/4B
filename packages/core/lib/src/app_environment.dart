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

  /// A placeholder until 4B has a real support address. It is null in [prod],
  /// so a public build never shows it.
  String? get supportEmail => switch (this) {
    dev || staging => 'support@example.com',
    prod => null,
  };
}
