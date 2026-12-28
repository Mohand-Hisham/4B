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
  /// **'Your phone number, your name and the fact that you agreed. For drivers, also your date of birth, your area, your vehicle and your documents. For riders, also the places you save, and the start and end of trips you ask a price for.'**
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

  /// Title of the setup screen
  ///
  /// In en, this message translates to:
  /// **'Become a driver'**
  String get setupTitle;

  /// Heading of the setup screen
  ///
  /// In en, this message translates to:
  /// **'Three steps to your first trip'**
  String get setupHeading;

  /// Below the setup heading
  ///
  /// In en, this message translates to:
  /// **'We save your progress, so you can stop and come back.'**
  String get setupBody;

  /// Notice on the setup screen
  ///
  /// In en, this message translates to:
  /// **'Our team reviews everything before you can go online.'**
  String get setupNotice;

  /// Staff asked for changes
  ///
  /// In en, this message translates to:
  /// **'We sent your application back: {reason}'**
  String setupReturned(String reason);

  /// A finished setup step
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get stepDone;

  /// How long a setup step takes
  ///
  /// In en, this message translates to:
  /// **'{minutes} min'**
  String stepMinutes(int minutes);

  /// Opens the next setup step
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get setupContinue;

  /// Leaves the setup screen
  ///
  /// In en, this message translates to:
  /// **'Finish later'**
  String get finishLater;

  /// Setup step and screen title
  ///
  /// In en, this message translates to:
  /// **'Your details'**
  String get detailsTitle;

  /// Field label
  ///
  /// In en, this message translates to:
  /// **'Full name, as on your ID'**
  String get fullNameLabel;

  /// Error
  ///
  /// In en, this message translates to:
  /// **'Enter your full name, with at least two names.'**
  String get fullNameInvalid;

  /// Field label
  ///
  /// In en, this message translates to:
  /// **'Date of birth'**
  String get birthDateLabel;

  /// Below the date of birth, also as an error
  ///
  /// In en, this message translates to:
  /// **'Drivers must be {age} or older.'**
  String birthDateHelper(int age);

  /// Field label
  ///
  /// In en, this message translates to:
  /// **'City or district'**
  String get areaLabel;

  /// Shown in an empty area field, and above the list
  ///
  /// In en, this message translates to:
  /// **'Choose your area'**
  String get areaPlaceholder;

  /// Error
  ///
  /// In en, this message translates to:
  /// **'Choose the area you live in.'**
  String get areaMissing;

  /// Shown in an empty date field
  ///
  /// In en, this message translates to:
  /// **'Choose a date'**
  String get chooseDate;

  /// Error
  ///
  /// In en, this message translates to:
  /// **'Choose a date.'**
  String get dateMissing;

  /// Main button of a setup step
  ///
  /// In en, this message translates to:
  /// **'Save and continue'**
  String get saveAndContinue;

  /// Area
  ///
  /// In en, this message translates to:
  /// **'Ain Shams'**
  String get areaAinShams;

  /// Area
  ///
  /// In en, this message translates to:
  /// **'Dokki'**
  String get areaDokki;

  /// Area
  ///
  /// In en, this message translates to:
  /// **'Downtown'**
  String get areaDowntown;

  /// Area
  ///
  /// In en, this message translates to:
  /// **'Faisal'**
  String get areaFaisal;

  /// Area
  ///
  /// In en, this message translates to:
  /// **'Giza'**
  String get areaGiza;

  /// Area
  ///
  /// In en, this message translates to:
  /// **'Haram'**
  String get areaHaram;

  /// Area
  ///
  /// In en, this message translates to:
  /// **'Heliopolis'**
  String get areaHeliopolis;

  /// Area
  ///
  /// In en, this message translates to:
  /// **'Helwan'**
  String get areaHelwan;

  /// Area
  ///
  /// In en, this message translates to:
  /// **'Maadi'**
  String get areaMaadi;

  /// Area
  ///
  /// In en, this message translates to:
  /// **'Mohandessin'**
  String get areaMohandessin;

  /// Area
  ///
  /// In en, this message translates to:
  /// **'Mokattam'**
  String get areaMokattam;

  /// Area
  ///
  /// In en, this message translates to:
  /// **'Nasr City'**
  String get areaNasrCity;

  /// Area
  ///
  /// In en, this message translates to:
  /// **'New Cairo'**
  String get areaNewCairo;

  /// Area
  ///
  /// In en, this message translates to:
  /// **'Obour City'**
  String get areaObour;

  /// Area
  ///
  /// In en, this message translates to:
  /// **'6th of October'**
  String get areaOctober;

  /// Area
  ///
  /// In en, this message translates to:
  /// **'Sheikh Zayed'**
  String get areaSheikhZayed;

  /// Area
  ///
  /// In en, this message translates to:
  /// **'Shorouk'**
  String get areaShorouk;

  /// Area
  ///
  /// In en, this message translates to:
  /// **'Shubra'**
  String get areaShubra;

  /// Area
  ///
  /// In en, this message translates to:
  /// **'Zamalek'**
  String get areaZamalek;

  /// Area that is not in the list
  ///
  /// In en, this message translates to:
  /// **'Another area'**
  String get areaOther;

  /// Setup step and screen title
  ///
  /// In en, this message translates to:
  /// **'Your vehicle'**
  String get vehicleTitle;

  /// Title when the vehicle was sent before
  ///
  /// In en, this message translates to:
  /// **'Edit your vehicle'**
  String get editVehicleTitle;

  /// Notice above the vehicle form
  ///
  /// In en, this message translates to:
  /// **'Our team reviews changes. You can\'t go online until they\'re approved.'**
  String get editVehicleNotice;

  /// Read by screen readers before the types
  ///
  /// In en, this message translates to:
  /// **'Vehicle type'**
  String get vehicleTypeLabel;

  /// Vehicle type
  ///
  /// In en, this message translates to:
  /// **'Economy car'**
  String get vehicleEconomy;

  /// Below the vehicle type
  ///
  /// In en, this message translates to:
  /// **'4 seats'**
  String get vehicleEconomyBody;

  /// Vehicle type
  ///
  /// In en, this message translates to:
  /// **'Comfort car'**
  String get vehicleComfort;

  /// Below the vehicle type
  ///
  /// In en, this message translates to:
  /// **'4 seats, newer model'**
  String get vehicleComfortBody;

  /// Vehicle type
  ///
  /// In en, this message translates to:
  /// **'Motorbike'**
  String get vehicleMotorbike;

  /// Below the vehicle type
  ///
  /// In en, this message translates to:
  /// **'1 passenger'**
  String get vehicleMotorbikeBody;

  /// Field label
  ///
  /// In en, this message translates to:
  /// **'Make and model'**
  String get makeModelLabel;

  /// Error
  ///
  /// In en, this message translates to:
  /// **'Enter the make and the model.'**
  String get makeModelInvalid;

  /// Field label
  ///
  /// In en, this message translates to:
  /// **'Year'**
  String get yearLabel;

  /// Error
  ///
  /// In en, this message translates to:
  /// **'Enter a year from 1990 to {last}.'**
  String yearInvalid(String last);

  /// Field label
  ///
  /// In en, this message translates to:
  /// **'Colour'**
  String get colourLabel;

  /// Error
  ///
  /// In en, this message translates to:
  /// **'Enter the colour.'**
  String get colourInvalid;

  /// Field label
  ///
  /// In en, this message translates to:
  /// **'Plate'**
  String get plateLabel;

  /// Error
  ///
  /// In en, this message translates to:
  /// **'Enter the plate in Arabic letters and numbers, such as ⁧س ن ق 4826⁩.'**
  String get plateInvalid;

  /// Below the plate when the vehicle was sent before
  ///
  /// In en, this message translates to:
  /// **'A new plate needs a new vehicle licence.'**
  String get plateHelper;

  /// A vehicle in one line
  ///
  /// In en, this message translates to:
  /// **'{colour} {makeModel}'**
  String vehicleSummary(String colour, String makeModel);

  /// Sends the application or a vehicle
  ///
  /// In en, this message translates to:
  /// **'Send for review'**
  String get sendForReview;

  /// Setup step and screen title
  ///
  /// In en, this message translates to:
  /// **'Your documents'**
  String get yourDocumentsTitle;

  /// Title and account row once the application was sent
  ///
  /// In en, this message translates to:
  /// **'Documents'**
  String get documentsTitle;

  /// Notice above the documents
  ///
  /// In en, this message translates to:
  /// **'Take clear photos with all four corners showing.'**
  String get documentsNotice;

  /// Document
  ///
  /// In en, this message translates to:
  /// **'National ID'**
  String get documentNationalId;

  /// Document
  ///
  /// In en, this message translates to:
  /// **'Driving licence'**
  String get documentDrivingLicence;

  /// Document
  ///
  /// In en, this message translates to:
  /// **'Vehicle licence'**
  String get documentVehicleLicence;

  /// Document
  ///
  /// In en, this message translates to:
  /// **'Criminal record'**
  String get documentCriminalRecord;

  /// Document
  ///
  /// In en, this message translates to:
  /// **'Your photo'**
  String get documentPhoto;

  /// What is needed
  ///
  /// In en, this message translates to:
  /// **'Front and back'**
  String get bothSides;

  /// What is needed
  ///
  /// In en, this message translates to:
  /// **'Certificate'**
  String get certificate;

  /// What is needed
  ///
  /// In en, this message translates to:
  /// **'Face and shoulders'**
  String get faceAndShoulders;

  /// Document status
  ///
  /// In en, this message translates to:
  /// **'Approved'**
  String get statusApproved;

  /// Document status
  ///
  /// In en, this message translates to:
  /// **'In review'**
  String get statusInReview;

  /// Document status
  ///
  /// In en, this message translates to:
  /// **'Rejected'**
  String get statusRejected;

  /// Document status
  ///
  /// In en, this message translates to:
  /// **'Expiring'**
  String get statusExpiring;

  /// Document status
  ///
  /// In en, this message translates to:
  /// **'Expired'**
  String get statusExpired;

  /// Document status before the application is sent
  ///
  /// In en, this message translates to:
  /// **'Added'**
  String get statusAdded;

  /// Document status when it is missing
  ///
  /// In en, this message translates to:
  /// **'Add photo'**
  String get addPhoto;

  /// Below a document
  ///
  /// In en, this message translates to:
  /// **'Sent today'**
  String get sentToday;

  /// Below a document
  ///
  /// In en, this message translates to:
  /// **'Sent {date}'**
  String sentOn(String date);

  /// Below a document
  ///
  /// In en, this message translates to:
  /// **'Checked today'**
  String get checkedToday;

  /// Below a document
  ///
  /// In en, this message translates to:
  /// **'Checked {date}'**
  String checkedOn(String date);

  /// Below a document before the application is sent
  ///
  /// In en, this message translates to:
  /// **'Ready to send'**
  String get readyToSend;

  /// Below an approved document
  ///
  /// In en, this message translates to:
  /// **'Until {date}'**
  String validUntil(String date);

  /// Below a document that expires soon
  ///
  /// In en, this message translates to:
  /// **'Ends {date}'**
  String endsOn(String date);

  /// Below an expired document
  ///
  /// In en, this message translates to:
  /// **'Ended {date}'**
  String endedOn(String date);

  /// Notice for a document that expires soon
  ///
  /// In en, this message translates to:
  /// **'Replace your {document} before {date} to stay online.'**
  String replaceBefore(String document, String date);

  /// Notice for an expired document
  ///
  /// In en, this message translates to:
  /// **'Your {document} has expired. You can\'t go online until a new one is approved.'**
  String replaceExpired(String document);

  /// Button
  ///
  /// In en, this message translates to:
  /// **'Replace {document}'**
  String replaceDocument(String document);

  /// On the account screen
  ///
  /// In en, this message translates to:
  /// **'{days, plural, =0{{document} ends today} one{{document} ends in 1 day} other{{document} ends in {days} days}}'**
  String documentEndsIn(String document, int days);

  /// On the account screen
  ///
  /// In en, this message translates to:
  /// **'Needs your attention'**
  String get documentsAttention;

  /// Why staff rejected a document or a vehicle
  ///
  /// In en, this message translates to:
  /// **'Rejected: {reason}'**
  String rejectedBecause(String reason);

  /// Photo box
  ///
  /// In en, this message translates to:
  /// **'Front side'**
  String get frontSide;

  /// Photo box
  ///
  /// In en, this message translates to:
  /// **'Back side'**
  String get backSide;

  /// Photo box
  ///
  /// In en, this message translates to:
  /// **'Front side added'**
  String get frontSideAdded;

  /// Photo box
  ///
  /// In en, this message translates to:
  /// **'Back side added'**
  String get backSideAdded;

  /// Photo box
  ///
  /// In en, this message translates to:
  /// **'Photo added'**
  String get photoAdded;

  /// Photo box
  ///
  /// In en, this message translates to:
  /// **'Photo of the certificate'**
  String get certificatePhoto;

  /// Photo box after a rejection
  ///
  /// In en, this message translates to:
  /// **'Take a new photo'**
  String get newPhoto;

  /// Photo box
  ///
  /// In en, this message translates to:
  /// **'Take a photo or choose one'**
  String get photoHint;

  /// Photo box after a rejection
  ///
  /// In en, this message translates to:
  /// **'Use good light and hold still'**
  String get photoHintRejected;

  /// Photo box
  ///
  /// In en, this message translates to:
  /// **'Tap to change it'**
  String get photoHintChange;

  /// Choice
  ///
  /// In en, this message translates to:
  /// **'Take a photo'**
  String get photoFromCamera;

  /// Choice
  ///
  /// In en, this message translates to:
  /// **'Choose from your phone'**
  String get photoFromGallery;

  /// Read by screen readers while a photo loads
  ///
  /// In en, this message translates to:
  /// **'Preparing the photo'**
  String get photoPreparing;

  /// Error
  ///
  /// In en, this message translates to:
  /// **'We couldn\'t open that photo. Try another one.'**
  String get photoUnreadable;

  /// Error
  ///
  /// In en, this message translates to:
  /// **'We couldn\'t open the camera. Choose a photo from your phone.'**
  String get photoCameraOff;

  /// Field label
  ///
  /// In en, this message translates to:
  /// **'Expiry date'**
  String get expiryDateLabel;

  /// Field label
  ///
  /// In en, this message translates to:
  /// **'Issue date'**
  String get issueDateLabel;

  /// Below the issue date
  ///
  /// In en, this message translates to:
  /// **'{months, plural, one{It must be less than 1 month old.} other{It must be less than {months} months old.}}'**
  String issueDateHelper(int months);

  /// Notice below a document form
  ///
  /// In en, this message translates to:
  /// **'Only our review team can open your documents.'**
  String get documentsPrivate;

  /// Notice below the photo form
  ///
  /// In en, this message translates to:
  /// **'Our team reviews your photo. Riders see it during a trip.'**
  String get photoPrivate;

  /// Main button
  ///
  /// In en, this message translates to:
  /// **'Save document'**
  String get saveDocument;

  /// Main button after a rejection
  ///
  /// In en, this message translates to:
  /// **'Send again'**
  String get sendAgain;

  /// Main button while photos are sent
  ///
  /// In en, this message translates to:
  /// **'Sending…'**
  String get sending;

  /// Home screen
  ///
  /// In en, this message translates to:
  /// **'We\'re checking your documents'**
  String get inReviewTitle;

  /// Home screen
  ///
  /// In en, this message translates to:
  /// **'You can close the app and come back later to see the result.'**
  String get inReviewBody;

  /// Home screen, below inReviewTitle, when an approved driver's document expired and its replacement waits
  ///
  /// In en, this message translates to:
  /// **'You can\'t go online until they\'re approved.'**
  String get documentInReviewBody;

  /// Home screen after a vehicle change
  ///
  /// In en, this message translates to:
  /// **'We\'re checking your vehicle'**
  String get vehicleInReviewTitle;

  /// Home screen after a vehicle change
  ///
  /// In en, this message translates to:
  /// **'You can\'t go online until it\'s approved.'**
  String get vehicleInReviewBody;

  /// Home screen
  ///
  /// In en, this message translates to:
  /// **'We couldn\'t approve your vehicle'**
  String get vehicleRejectedTitle;

  /// Home screen
  ///
  /// In en, this message translates to:
  /// **'A document needs your attention'**
  String get documentProblemTitle;

  /// Home screen
  ///
  /// In en, this message translates to:
  /// **'Open your documents to see what\'s missing.'**
  String get documentProblemBody;

  /// Button
  ///
  /// In en, this message translates to:
  /// **'See my documents'**
  String get seeMyDocuments;

  /// Shown once after the approval
  ///
  /// In en, this message translates to:
  /// **'You\'re approved, {name}'**
  String approvedTitle(String name);

  /// Shown once after the approval
  ///
  /// In en, this message translates to:
  /// **'Trips haven\'t started yet. We\'ll show them here when they do.'**
  String get approvedBody;

  /// Home screen
  ///
  /// In en, this message translates to:
  /// **'We couldn\'t approve your application'**
  String get applicationRejectedTitle;

  /// Home screen. The reason comes from staff.
  ///
  /// In en, this message translates to:
  /// **'{reason}\nContact support if you think this is a mistake.'**
  String applicationRejectedBody(String reason);

  /// Account row
  ///
  /// In en, this message translates to:
  /// **'Vehicle'**
  String get vehicleRow;

  /// Read by screen readers
  ///
  /// In en, this message translates to:
  /// **'Loading your application'**
  String get setupLoading;

  /// Home screen
  ///
  /// In en, this message translates to:
  /// **'We couldn\'t load your application'**
  String get setupErrorTitle;

  /// Error
  ///
  /// In en, this message translates to:
  /// **'This document has already expired. Send a newer one.'**
  String get errorDocumentExpired;

  /// Error
  ///
  /// In en, this message translates to:
  /// **'Check the date and try again.'**
  String get errorDateInvalid;

  /// Error
  ///
  /// In en, this message translates to:
  /// **'The photos didn\'t arrive. Add them again.'**
  String get errorFileMissing;

  /// Error
  ///
  /// In en, this message translates to:
  /// **'Something is still missing. Check your vehicle and your documents.'**
  String get errorSetupIncomplete;

  /// Error
  ///
  /// In en, this message translates to:
  /// **'Your application has changed. Go back and check it.'**
  String get errorOutOfDate;

  /// Read aloud for a map
  ///
  /// In en, this message translates to:
  /// **'Map'**
  String get mapLabel;

  /// List of map data sources
  ///
  /// In en, this message translates to:
  /// **'Where the map comes from'**
  String get mapSourcesTitle;

  /// Location permission
  ///
  /// In en, this message translates to:
  /// **'Find your pickup point'**
  String get locationTitle;

  /// Location permission
  ///
  /// In en, this message translates to:
  /// **'Your location helps us place your pickup on the map. You can also search or drop a pin.'**
  String get locationBody;

  /// Location permission
  ///
  /// In en, this message translates to:
  /// **'Allow location'**
  String get allowLocation;

  /// Location permission
  ///
  /// In en, this message translates to:
  /// **'Enter pickup myself'**
  String get enterPickupMyself;

  /// Round button on a map
  ///
  /// In en, this message translates to:
  /// **'Show my location'**
  String get showMyLocation;

  /// Row when choosing a pickup
  ///
  /// In en, this message translates to:
  /// **'Use my location'**
  String get useMyLocation;

  /// Pickup field while the phone looks for its position
  ///
  /// In en, this message translates to:
  /// **'Finding your location…'**
  String get findingLocation;

  /// Sheet
  ///
  /// In en, this message translates to:
  /// **'Location is off'**
  String get locationOffTitle;

  /// Sheet
  ///
  /// In en, this message translates to:
  /// **'Turn on location in your phone\'s settings, or search for your pickup instead.'**
  String get locationOffBody;

  /// Sheet
  ///
  /// In en, this message translates to:
  /// **'4B can\'t use your location'**
  String get locationBlockedTitle;

  /// Sheet
  ///
  /// In en, this message translates to:
  /// **'Allow location for 4B in your phone\'s settings, or search for your pickup instead.'**
  String get locationBlockedBody;

  /// Sheet
  ///
  /// In en, this message translates to:
  /// **'We couldn\'t find you'**
  String get locationNotFoundTitle;

  /// Sheet
  ///
  /// In en, this message translates to:
  /// **'Try again near a window or outside, or search for your pickup instead.'**
  String get locationNotFoundBody;

  /// Sheet button
  ///
  /// In en, this message translates to:
  /// **'Open settings'**
  String get openSettings;

  /// Sheet button
  ///
  /// In en, this message translates to:
  /// **'Not now'**
  String get notNow;

  /// Rider home
  ///
  /// In en, this message translates to:
  /// **'Where are you going, {name}?'**
  String whereTo(String name);

  /// Search field
  ///
  /// In en, this message translates to:
  /// **'Search for a place or address'**
  String get searchPlaceHint;

  /// Page title
  ///
  /// In en, this message translates to:
  /// **'Plan your ride'**
  String get planTitle;

  /// Field label
  ///
  /// In en, this message translates to:
  /// **'Pickup'**
  String get pickup;

  /// Field label
  ///
  /// In en, this message translates to:
  /// **'Destination'**
  String get destination;

  /// Button
  ///
  /// In en, this message translates to:
  /// **'Pick on the map'**
  String get pickOnMap;

  /// Button
  ///
  /// In en, this message translates to:
  /// **'See prices'**
  String get seePrices;

  /// Search results
  ///
  /// In en, this message translates to:
  /// **'Searching…'**
  String get searching;

  /// Search results
  ///
  /// In en, this message translates to:
  /// **'Nothing found. Try another name, or pick on the map.'**
  String get noPlacesFound;

  /// Map sheet
  ///
  /// In en, this message translates to:
  /// **'Is this the right place?'**
  String get confirmPlaceTitle;

  /// Map sheet
  ///
  /// In en, this message translates to:
  /// **'Is this your pickup point?'**
  String get confirmPickupTitle;

  /// Map sheet
  ///
  /// In en, this message translates to:
  /// **'Move the map to change it.'**
  String get moveMapHint;

  /// Button
  ///
  /// In en, this message translates to:
  /// **'Set destination'**
  String get setDestination;

  /// Button
  ///
  /// In en, this message translates to:
  /// **'Set pickup'**
  String get setPickup;

  /// Button
  ///
  /// In en, this message translates to:
  /// **'Use this place'**
  String get usePlace;

  /// Button
  ///
  /// In en, this message translates to:
  /// **'Search instead'**
  String get searchInstead;

  /// Map sheet
  ///
  /// In en, this message translates to:
  /// **'Finding the address…'**
  String get findingAddress;

  /// Map sheet
  ///
  /// In en, this message translates to:
  /// **'We couldn\'t find the address. You can still use this point.'**
  String get addressNotFound;

  /// Name of a place without an address
  ///
  /// In en, this message translates to:
  /// **'Pin on the map'**
  String get pinnedPlace;

  /// Map sheet
  ///
  /// In en, this message translates to:
  /// **'We don\'t go there yet'**
  String get outsideTitle;

  /// Map sheet
  ///
  /// In en, this message translates to:
  /// **'We don\'t pick up there yet'**
  String get outsidePickupTitle;

  /// Under a place name
  ///
  /// In en, this message translates to:
  /// **'Outside our Cairo service area'**
  String get outsideArea;

  /// Notice
  ///
  /// In en, this message translates to:
  /// **'Choose a destination inside Cairo.'**
  String get outsideDestinationNotice;

  /// Notice
  ///
  /// In en, this message translates to:
  /// **'Choose a pickup inside Cairo.'**
  String get outsidePickupNotice;

  /// Notice
  ///
  /// In en, this message translates to:
  /// **'Choose a place inside Cairo.'**
  String get outsidePlaceNotice;

  /// Button
  ///
  /// In en, this message translates to:
  /// **'Choose another place'**
  String get chooseAnotherPlace;

  /// Page title
  ///
  /// In en, this message translates to:
  /// **'Choose a ride'**
  String get chooseRide;

  /// Ride option
  ///
  /// In en, this message translates to:
  /// **'Economy'**
  String get rideEconomy;

  /// Ride option
  ///
  /// In en, this message translates to:
  /// **'Comfort'**
  String get rideComfort;

  /// Ride option
  ///
  /// In en, this message translates to:
  /// **'Motorbike'**
  String get rideMotorbike;

  /// Ride option
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{1 seat} other{{count} seats}}'**
  String seats(int count);

  /// An amount of money
  ///
  /// In en, this message translates to:
  /// **'EGP {amount}'**
  String price(String amount);

  /// Ride options
  ///
  /// In en, this message translates to:
  /// **'Getting prices…'**
  String get loadingPrices;

  /// Notice
  ///
  /// In en, this message translates to:
  /// **'These are test prices. You can\'t request a ride yet.'**
  String get testPrices;

  /// Notice
  ///
  /// In en, this message translates to:
  /// **'{minutes, plural, one{Prices are held for 1 minute. These have run out.} other{Prices are held for {minutes} minutes. These have run out.}}'**
  String pricesExpired(int minutes);

  /// Button
  ///
  /// In en, this message translates to:
  /// **'Get new prices'**
  String get getNewPrices;

  /// Ride options
  ///
  /// In en, this message translates to:
  /// **'We couldn\'t get the prices'**
  String get pricesErrorTitle;

  /// Button
  ///
  /// In en, this message translates to:
  /// **'Change places'**
  String get changePlaces;

  /// Page title and Account row
  ///
  /// In en, this message translates to:
  /// **'Saved places'**
  String get savedPlaces;

  /// Saved places
  ///
  /// In en, this message translates to:
  /// **'Save home, work and other places you go to often.'**
  String get savedPlacesEmpty;

  /// Read aloud while loading
  ///
  /// In en, this message translates to:
  /// **'Loading your places'**
  String get savedPlacesLoading;

  /// Button and page title
  ///
  /// In en, this message translates to:
  /// **'Add a place'**
  String get addPlace;

  /// Page title
  ///
  /// In en, this message translates to:
  /// **'Edit place'**
  String get editPlace;

  /// Saved place
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get placeHome;

  /// Saved place
  ///
  /// In en, this message translates to:
  /// **'Work'**
  String get placeWork;

  /// Saved place
  ///
  /// In en, this message translates to:
  /// **'Another place'**
  String get placeOther;

  /// Field label
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get placeNameLabel;

  /// Field hint
  ///
  /// In en, this message translates to:
  /// **'Gym, for example'**
  String get placeNameHint;

  /// Error
  ///
  /// In en, this message translates to:
  /// **'Enter a name with 1 to 40 characters.'**
  String get placeNameInvalid;

  /// Field label
  ///
  /// In en, this message translates to:
  /// **'Address'**
  String get addressLabel;

  /// Error
  ///
  /// In en, this message translates to:
  /// **'Choose the address.'**
  String get addressMissing;

  /// Button
  ///
  /// In en, this message translates to:
  /// **'Save place'**
  String get savePlace;

  /// Button while a place is being saved
  ///
  /// In en, this message translates to:
  /// **'Saving…'**
  String get saving;

  /// Button
  ///
  /// In en, this message translates to:
  /// **'Delete place'**
  String get deletePlace;

  /// Sheet
  ///
  /// In en, this message translates to:
  /// **'Delete {name}?'**
  String deletePlaceTitle(String name);

  /// Sheet
  ///
  /// In en, this message translates to:
  /// **'You can add it again later.'**
  String get deletePlaceBody;

  /// Button
  ///
  /// In en, this message translates to:
  /// **'Keep it'**
  String get keepPlace;

  /// Error
  ///
  /// In en, this message translates to:
  /// **'Your pickup and destination are almost the same place. Choose a different pickup or destination.'**
  String get errorPlacesTooClose;

  /// Error
  ///
  /// In en, this message translates to:
  /// **'We couldn\'t find a route between these places.'**
  String get errorNoRoute;

  /// Error
  ///
  /// In en, this message translates to:
  /// **'There are no prices for this trip right now.'**
  String get errorNoPrices;

  /// Error
  ///
  /// In en, this message translates to:
  /// **'You have saved as many places as you can. Delete one first.'**
  String get errorPlaceLimit;

  /// Error
  ///
  /// In en, this message translates to:
  /// **'This place is no longer saved.'**
  String get errorPlaceNotFound;

  /// Error
  ///
  /// In en, this message translates to:
  /// **'This isn\'t working right now. Try again in a moment.'**
  String get errorUnavailable;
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
