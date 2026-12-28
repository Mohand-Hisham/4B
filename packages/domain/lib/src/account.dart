/// The two apps one phone number can be registered in.
enum AccountApp { rider, driver }

/// Where a person stands in one app. A driver in onboarding counts as [active].
enum AccountStatus { active, suspended }

/// What an app should show a signed-in person.
enum AccountStage { registration, suspended, ready }

/// The signed-in person, as the server describes them.
class Account {
  const Account({
    required this.displayName,
    required this.riderStatus,
    required this.driverStatus,
    required this.consentRequired,
    required this.termsVersion,
    required this.privacyVersion,
  });

  final String? displayName;

  /// Null until the person joins that app.
  final AccountStatus? riderStatus;
  final AccountStatus? driverStatus;

  /// True until the current terms and privacy policy are accepted.
  final bool consentRequired;
  final String termsVersion;
  final String privacyVersion;

  AccountStage stageIn(AccountApp app) {
    final (own, other) = switch (app) {
      AccountApp.rider => (riderStatus, driverStatus),
      AccountApp.driver => (driverStatus, riderStatus),
    };
    if (own == AccountStatus.suspended) return AccountStage.suspended;
    final needsForm = own == null || displayName == null || consentRequired;
    if (!needsForm) return AccountStage.ready;
    // The server refuses changes from anyone suspended in either app.
    return other == AccountStatus.suspended
        ? AccountStage.suspended
        : AccountStage.registration;
  }
}

/// Why an account request failed. The apps translate each one.
enum AccountFailure implements Exception {
  codeInvalid,
  codeExpired,
  rateLimited,
  phoneNotSupported,
  deliveryFailed,
  nameInvalid,
  documentsOutdated,
  suspended,
  sessionEnded,
  network,
  unknown,
}

/// An Egyptian mobile number.
class EgyptianMobile {
  const EgyptianMobile._(this.digits);

  /// Reads a number typed in any common form, in Western or Arabic digits.
  static EgyptianMobile? tryParse(String text) {
    final compact = westernDigits(text).replaceAll(RegExp(r'[\s\-()]'), '');
    final match = RegExp(r'^(?:\+20|0020|20|0)?(1[0125][0-9]{8})$')
        .firstMatch(compact);
    return match == null ? null : EgyptianMobile._('20${match[1]}');
  }

  /// Digits only, with the country code: the form the server uses.
  final String digits;

  String get display => '+20 $local';

  /// Without the country code, for a field that already shows it.
  String get local =>
      '${digits.substring(2, 4)} ${digits.substring(4, 8)} '
      '${digits.substring(8)}';

  @override
  bool operator ==(Object other) =>
      other is EgyptianMobile && other.digits == digits;

  @override
  int get hashCode => digits.hashCode;

  /// Hides the number, so it can't reach a log by accident.
  @override
  String toString() => 'EgyptianMobile(hidden)';
}

/// The six digits of a login code, or null if [text] isn't one.
String? parseLoginCode(String text) {
  final digits = westernDigits(text).replaceAll(RegExp(r'\s'), '');
  return RegExp(r'^[0-9]{6}$').hasMatch(digits) ? digits : null;
}

/// Tidies the spaces in a name, or returns null if the server would refuse it.
String? tidyDisplayName(String text) =>
    tidyText(text, minLength: 2, maxLength: 60);

/// The name to greet someone with. Arabic names that start with a word such as
/// Abd or Abu need the next word too.
String firstName(String displayName) {
  final words = displayName.trim().split(RegExp(r'\s+'));
  const joined = {
    'abd', 'abdel', 'abdul', 'abd-el', 'abu', 'abo', //
    'عبد', 'أبو', 'ابو',
  };
  return words.length > 1 && joined.contains(words.first.toLowerCase())
      ? '${words[0]} ${words[1]}'
      : words.first;
}

/// Tidies the spaces in [text]. Returns null if the length is wrong, if it has
/// no letter, or if it holds a hidden character that could disguise it.
String? tidyText(
  String text, {
  required int minLength,
  required int maxLength,
}) {
  final tidy = text.trim().replaceAll(RegExp(r'\s+'), ' ');
  final hidden = RegExp(
    '[\u0001-\u001f\u007f-\u009f\u061c\u200b-\u200f\u2028-\u202e\u2060\u2066-\u2069\ufeff]',
  );
  final length = tidy.runes.length;
  final letter = RegExp(r'\p{L}', unicode: true);
  return length < minLength ||
          length > maxLength ||
          hidden.hasMatch(tidy) ||
          !letter.hasMatch(tidy)
      ? null
      : tidy;
}

/// Replaces Arabic and Persian digits with 0-9.
String westernDigits(String text) => String.fromCharCodes([
  for (final rune in text.runes)
    switch (rune) {
      >= 0x660 && <= 0x669 => rune - 0x660 + 0x30,
      >= 0x6F0 && <= 0x6F9 => rune - 0x6F0 + 0x30,
      _ => rune,
    },
]);

/// Sign-in and the signed-in person's account.
///
/// Every method throws an [AccountFailure] when it fails.
abstract interface class AccountRepository {
  bool get isSignedIn;

  /// The signed-in person's own number, or null when nobody is signed in.
  EgyptianMobile? get phone;

  /// Emits whenever someone signs in or out, including when a session ends.
  Stream<bool> get signedInChanges;

  Future<void> requestCode(EgyptianMobile phone);
  Future<void> confirmCode(EgyptianMobile phone, String code);
  Future<Account> loadAccount();

  /// Joins [app], saves the name and accepts the documents in [account].
  Future<Account> saveAccount({
    required AccountApp app,
    required Account account,
    required String displayName,
    required String languageCode,
  });

  /// Always ends the session on this device, even without a network.
  Future<void> signOut();
}
