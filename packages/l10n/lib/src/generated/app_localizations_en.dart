// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get riderAppName => '4B';

  @override
  String get driverAppName => '4B Driver';

  @override
  String get riderHomeTitle => 'Your way across Cairo';

  @override
  String get riderHomeBody =>
      'We\'re still getting the road ready. Booking a trip will start here.';

  @override
  String get driverHomeTitle => 'Welcome behind the wheel';

  @override
  String get driverHomeBody =>
      'We\'re still getting the road ready. Your trips will show up here.';

  @override
  String get environmentDev => 'Development build';

  @override
  String get environmentStaging => 'Staging build';

  @override
  String get continueInEnglish => 'Continue in English';

  @override
  String get continueInArabic => 'المتابعة بالعربية';

  @override
  String get welcomeRiderBody =>
      'See the price before you ride. Pay your driver in cash.';

  @override
  String get welcomeDriverBody =>
      'See what you keep before you accept a trip. Riders pay you in cash.';

  @override
  String get mapDowntown => 'Downtown';

  @override
  String get mapNile => 'Nile';

  @override
  String get mapMaadi => 'Maadi';

  @override
  String get signInTitle => 'Sign in';

  @override
  String get phoneHelper => 'We try WhatsApp first, then SMS.';

  @override
  String get createAccountTitle => 'Create account';

  @override
  String get draftNotice => 'This is a test version, not the final document.';

  @override
  String get draftSection => 'The final text will go here after legal review.';

  @override
  String get termsIntro =>
      'This is a test version of 4B. The real document isn\'t ready yet, and no real trips take place.';

  @override
  String get termsAccount => 'Your account';

  @override
  String get termsTrips => 'Trips and payment';

  @override
  String get privacySaved => 'What we save';

  @override
  String get privacySavedBody =>
      'Your phone number, your name and the fact that you agreed.';

  @override
  String get privacyUse => 'How we use it';

  @override
  String get privacyChoices => 'Your choices';

  @override
  String get accountErrorNetwork => 'Check your internet and try again.';

  @override
  String get homeTab => 'Home';

  @override
  String get accountTab => 'Account';

  @override
  String get settingsTitle => 'Settings';

  @override
  String get languageLabel => 'Language';

  @override
  String get languageEnglish => 'English';

  @override
  String get languageArabic => 'العربية';

  @override
  String get darkMode => 'Dark mode';

  @override
  String get phoneTitle => 'Enter your mobile number';

  @override
  String get phoneBody => 'We\'ll send you a code to sign in.';

  @override
  String get phoneLabel => 'Mobile number';

  @override
  String get phoneHint => '10 1234 5678';

  @override
  String get phoneInvalid =>
      'Enter an Egyptian mobile number, such as 010 1234 5678.';

  @override
  String get sendCode => 'Send code';

  @override
  String get codeTitle => 'Enter the code';

  @override
  String get codeLabel => '6-digit code';

  @override
  String get confirmCode => 'Continue';

  @override
  String get resendCode => 'Send a new code';

  @override
  String get changeNumber => 'Change number';

  @override
  String get registerTitle => 'Tell us about you';

  @override
  String get registerRiderBody => 'Drivers see your first name during a trip.';

  @override
  String get registerDriverBody => 'Riders see your first name during a trip.';

  @override
  String get nameLabel => 'Your name';

  @override
  String get nameInvalid => 'Enter a name with 2 to 60 characters.';

  @override
  String get consentLabel =>
      'I agree to the terms of use and the privacy policy';

  @override
  String get consentMissing => 'You need to agree before you continue.';

  @override
  String get termsTitle => 'Terms of use';

  @override
  String get privacyTitle => 'Privacy policy';

  @override
  String get saveAccount => 'Start';

  @override
  String get suspendedTitle => 'Your account is suspended';

  @override
  String get suspendedDriverBody =>
      'You can\'t go online right now. Contact support if you think this is a mistake.';

  @override
  String get suspendedBody =>
      'You can\'t use 4B right now. Contact support if you think this is a mistake.';

  @override
  String get contactSupport => 'Contact support';

  @override
  String get supportEmail => 'Email';

  @override
  String get copy => 'Copy';

  @override
  String get supportEmailCopied => 'Email address copied.';

  @override
  String get loadingAccount => 'Loading your account';

  @override
  String get accountErrorTitle => 'We couldn\'t load your account';

  @override
  String get retry => 'Try again';

  @override
  String get signOut => 'Sign out';

  @override
  String get back => 'Back';

  @override
  String get errorCodeInvalid =>
      'That code isn\'t right. Check it and try again.';

  @override
  String get errorCodeExpired =>
      'That code no longer works. Ask for a new one.';

  @override
  String get errorRateLimited =>
      'Too many requests. Wait a little and try again.';

  @override
  String get errorDelivery =>
      'We couldn\'t send the code. Try again in a moment.';

  @override
  String get errorDocuments =>
      'The terms have changed. Read them and agree again.';

  @override
  String get errorNetwork =>
      'No connection. Check your internet and try again.';

  @override
  String get errorUnknown => 'Something went wrong. Try again.';

  @override
  String codeBody(String phone) {
    return 'We sent it to $phone.';
  }

  @override
  String resendWait(int seconds) {
    return 'Send a new code in $seconds s';
  }

  @override
  String greeting(String name) {
    return 'Hi $name';
  }
}
