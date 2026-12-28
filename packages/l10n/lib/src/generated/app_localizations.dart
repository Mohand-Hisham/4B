import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_ar.dart';
import 'app_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        ...GlobalMaterialLocalizations.delegates,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('ar'),
  ];

  /// Name of the rider app
  ///
  /// In en, this message translates to:
  /// **'4B'**
  String get riderAppName;

  /// Name of the driver app
  ///
  /// In en, this message translates to:
  /// **'4B Driver'**
  String get driverAppName;

  /// Heading on the rider's placeholder home screen
  ///
  /// In en, this message translates to:
  /// **'Your way across Cairo'**
  String get riderHomeTitle;

  /// Text on the rider's placeholder home screen
  ///
  /// In en, this message translates to:
  /// **'We\'re still getting the road ready. Booking a trip will start here.'**
  String get riderHomeBody;

  /// Heading on the driver's placeholder home screen
  ///
  /// In en, this message translates to:
  /// **'Welcome behind the wheel'**
  String get driverHomeTitle;

  /// Text on the driver's placeholder home screen
  ///
  /// In en, this message translates to:
  /// **'We\'re still getting the road ready. Your trips will show up here.'**
  String get driverHomeBody;

  /// Banner on development builds
  ///
  /// In en, this message translates to:
  /// **'Development build'**
  String get environmentDev;

  /// Banner on staging builds
  ///
  /// In en, this message translates to:
  /// **'Staging build'**
  String get environmentStaging;

  /// Welcome screen button. Always in English
  ///
  /// In en, this message translates to:
  /// **'Continue in English'**
  String get continueInEnglish;

  /// Welcome screen button. Always in Arabic
  ///
  /// In en, this message translates to:
  /// **'المتابعة بالعربية'**
  String get continueInArabic;

  /// Text on the rider welcome screen
  ///
  /// In en, this message translates to:
  /// **'See the price before you ride. Pay your driver in cash.'**
  String get welcomeRiderBody;

  /// Text on the driver welcome screen
  ///
  /// In en, this message translates to:
  /// **'See what you keep before you accept a trip. Riders pay you in cash.'**
  String get welcomeDriverBody;

  /// Place name on the welcome drawing
  ///
  /// In en, this message translates to:
  /// **'Downtown'**
  String get mapDowntown;

  /// Place name on the welcome drawing
  ///
  /// In en, this message translates to:
  /// **'Nile'**
  String get mapNile;

  /// Place name on the welcome drawing
  ///
  /// In en, this message translates to:
  /// **'Maadi'**
  String get mapMaadi;

  /// Title of the sign-in screens
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get signInTitle;

  /// Text under the phone field
  ///
  /// In en, this message translates to:
  /// **'We try WhatsApp first, then SMS.'**
  String get phoneHelper;

  /// Title of the registration screen
  ///
  /// In en, this message translates to:
  /// **'Create account'**
  String get createAccountTitle;

  /// Warning above both documents
  ///
  /// In en, this message translates to:
  /// **'This is a test version, not the final document.'**
  String get draftNotice;

  /// Placeholder for a section of a document
  ///
  /// In en, this message translates to:
  /// **'The final text will go here after legal review.'**
  String get draftSection;

  /// First section of the terms
  ///
  /// In en, this message translates to:
  /// **'This is a test version of 4B. The real document isn\'t ready yet, and no real trips take place.'**
  String get termsIntro;

  /// Heading in the terms
  ///
  /// In en, this message translates to:
  /// **'Your account'**
  String get termsAccount;

  /// Heading in the terms
  ///
  /// In en, this message translates to:
  /// **'Trips and payment'**
  String get termsTrips;

  /// Heading in the privacy policy
  ///
  /// In en, this message translates to:
  /// **'What we save'**
  String get privacySaved;

  /// First section of the privacy policy
  ///
  /// In en, this message translates to:
  /// **'Your phone number, your name and the fact that you agreed.'**
  String get privacySavedBody;

  /// Heading in the privacy policy
  ///
  /// In en, this message translates to:
  /// **'How we use it'**
  String get privacyUse;

  /// Heading in the privacy policy
  ///
  /// In en, this message translates to:
  /// **'Your choices'**
  String get privacyChoices;

  /// Text when the account can't load without a connection
  ///
  /// In en, this message translates to:
  /// **'Check your internet and try again.'**
  String get accountErrorNetwork;

  /// Bottom navigation
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get homeTab;

  /// Bottom navigation and title of the account screen
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get accountTab;

  /// Title of the settings screen
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settingsTitle;

  /// Settings row
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get languageLabel;

  /// Name of the language, in that language
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get languageEnglish;

  /// Name of the language, in that language
  ///
  /// In en, this message translates to:
  /// **'العربية'**
  String get languageArabic;

  /// Settings switch
  ///
  /// In en, this message translates to:
  /// **'Dark mode'**
  String get darkMode;

  /// Heading on the first sign-in screen
  ///
  /// In en, this message translates to:
  /// **'Enter your mobile number'**
  String get phoneTitle;

  /// Text under the phone heading
  ///
  /// In en, this message translates to:
  /// **'We\'ll send you a code to sign in.'**
  String get phoneBody;

  /// Label of the phone field
  ///
  /// In en, this message translates to:
  /// **'Mobile number'**
  String get phoneLabel;

  /// Example phone number
  ///
  /// In en, this message translates to:
  /// **'10 1234 5678'**
  String get phoneHint;

  /// Error for a wrong phone number
  ///
  /// In en, this message translates to:
  /// **'Enter an Egyptian mobile number, such as 010 1234 5678.'**
  String get phoneInvalid;

  /// Button that requests a code
  ///
  /// In en, this message translates to:
  /// **'Send code'**
  String get sendCode;

  /// Heading on the code screen
  ///
  /// In en, this message translates to:
  /// **'Enter the code'**
  String get codeTitle;

  /// Label of the code field
  ///
  /// In en, this message translates to:
  /// **'6-digit code'**
  String get codeLabel;

  /// Button that checks the code
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get confirmCode;

  /// Button that requests another code
  ///
  /// In en, this message translates to:
  /// **'Send a new code'**
  String get resendCode;

  /// Button that goes back to the phone screen
  ///
  /// In en, this message translates to:
  /// **'Change number'**
  String get changeNumber;

  /// Heading of the registration form
  ///
  /// In en, this message translates to:
  /// **'Tell us about you'**
  String get registerTitle;

  /// Tells riders who sees the name
  ///
  /// In en, this message translates to:
  /// **'Drivers see your first name during a trip.'**
  String get registerRiderBody;

  /// Tells drivers who sees the name
  ///
  /// In en, this message translates to:
  /// **'Riders see your first name during a trip.'**
  String get registerDriverBody;

  /// Label of the name field
  ///
  /// In en, this message translates to:
  /// **'Your name'**
  String get nameLabel;

  /// Error for a wrong name
  ///
  /// In en, this message translates to:
  /// **'Enter a name with 2 to 60 characters.'**
  String get nameInvalid;

  /// Checkbox to accept the documents
  ///
  /// In en, this message translates to:
  /// **'I agree to the terms of use and the privacy policy'**
  String get consentLabel;

  /// Error when the checkbox is empty
  ///
  /// In en, this message translates to:
  /// **'You need to agree before you continue.'**
  String get consentMissing;

  /// Title and link of the terms
  ///
  /// In en, this message translates to:
  /// **'Terms of use'**
  String get termsTitle;

  /// Title and link of the privacy policy
  ///
  /// In en, this message translates to:
  /// **'Privacy policy'**
  String get privacyTitle;

  /// Button that saves the registration form
  ///
  /// In en, this message translates to:
  /// **'Start'**
  String get saveAccount;

  /// Heading when an account is suspended
  ///
  /// In en, this message translates to:
  /// **'Your account is suspended'**
  String get suspendedTitle;

  /// Text when a driver account is suspended
  ///
  /// In en, this message translates to:
  /// **'You can\'t go online right now. Contact support if you think this is a mistake.'**
  String get suspendedDriverBody;

  /// Text when an account is suspended
  ///
  /// In en, this message translates to:
  /// **'You can\'t use 4B right now. Contact support if you think this is a mistake.'**
  String get suspendedBody;

  /// Button, and heading of the sheet it opens
  ///
  /// In en, this message translates to:
  /// **'Contact support'**
  String get contactSupport;

  /// Label of the support email address. Tapping the row copies it
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get supportEmail;

  /// Name of the copy icon for screen readers
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get copy;

  /// Shown after the support email address is copied
  ///
  /// In en, this message translates to:
  /// **'Email address copied.'**
  String get supportEmailCopied;

  /// Screen reader label while loading
  ///
  /// In en, this message translates to:
  /// **'Loading your account'**
  String get loadingAccount;

  /// Heading when the account can't be loaded
  ///
  /// In en, this message translates to:
  /// **'We couldn\'t load your account'**
  String get accountErrorTitle;

  /// Button that repeats a failed request
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get retry;

  /// Button that signs out
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get signOut;

  /// Tooltip of the back button
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get back;

  /// Error
  ///
  /// In en, this message translates to:
  /// **'That code isn\'t right. Check it and try again.'**
  String get errorCodeInvalid;

  /// Error for an expired code or too many attempts
  ///
  /// In en, this message translates to:
  /// **'That code no longer works. Ask for a new one.'**
  String get errorCodeExpired;

  /// Error
  ///
  /// In en, this message translates to:
  /// **'Too many requests. Wait a little and try again.'**
  String get errorRateLimited;

  /// Error
  ///
  /// In en, this message translates to:
  /// **'We couldn\'t send the code. Try again in a moment.'**
  String get errorDelivery;

  /// Error
  ///
  /// In en, this message translates to:
  /// **'The terms have changed. Read them and agree again.'**
  String get errorDocuments;

  /// Error
  ///
  /// In en, this message translates to:
  /// **'No connection. Check your internet and try again.'**
  String get errorNetwork;

  /// Error
  ///
  /// In en, this message translates to:
  /// **'Something went wrong. Try again.'**
  String get errorUnknown;

  /// Shows where the code went
  ///
  /// In en, this message translates to:
  /// **'We sent it to {phone}.'**
  String codeBody(String phone);

  /// Countdown before another code
  ///
  /// In en, this message translates to:
  /// **'Send a new code in {seconds} s'**
  String resendWait(int seconds);

  /// Greets the signed-in person on the home screen
  ///
  /// In en, this message translates to:
  /// **'Hi {name}'**
  String greeting(String name);
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['ar', 'en'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'ar':
      return AppLocalizationsAr();
    case 'en':
      return AppLocalizationsEn();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
