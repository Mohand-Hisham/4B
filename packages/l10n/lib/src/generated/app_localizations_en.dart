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
      'Your phone number, your name and the fact that you agreed. For drivers, also your date of birth, your area, your vehicle and your documents. For riders, also the places you save, and the start and end of trips you ask a price for.';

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

  @override
  String get setupTitle => 'Become a driver';

  @override
  String get setupHeading => 'Three steps to your first trip';

  @override
  String get setupBody =>
      'We save your progress, so you can stop and come back.';

  @override
  String get setupNotice =>
      'Our team reviews everything before you can go online.';

  @override
  String setupReturned(String reason) {
    return 'We sent your application back: $reason';
  }

  @override
  String get stepDone => 'Done';

  @override
  String stepMinutes(int minutes) {
    return '$minutes min';
  }

  @override
  String get setupContinue => 'Continue';

  @override
  String get finishLater => 'Finish later';

  @override
  String get detailsTitle => 'Your details';

  @override
  String get fullNameLabel => 'Full name, as on your ID';

  @override
  String get fullNameInvalid =>
      'Enter your full name, with at least two names.';

  @override
  String get birthDateLabel => 'Date of birth';

  @override
  String birthDateHelper(int age) {
    return 'Drivers must be $age or older.';
  }

  @override
  String get areaLabel => 'City or district';

  @override
  String get areaPlaceholder => 'Choose your area';

  @override
  String get areaMissing => 'Choose the area you live in.';

  @override
  String get chooseDate => 'Choose a date';

  @override
  String get dateMissing => 'Choose a date.';

  @override
  String get saveAndContinue => 'Save and continue';

  @override
  String get areaAinShams => 'Ain Shams';

  @override
  String get areaDokki => 'Dokki';

  @override
  String get areaDowntown => 'Downtown';

  @override
  String get areaFaisal => 'Faisal';

  @override
  String get areaGiza => 'Giza';

  @override
  String get areaHaram => 'Haram';

  @override
  String get areaHeliopolis => 'Heliopolis';

  @override
  String get areaHelwan => 'Helwan';

  @override
  String get areaMaadi => 'Maadi';

  @override
  String get areaMohandessin => 'Mohandessin';

  @override
  String get areaMokattam => 'Mokattam';

  @override
  String get areaNasrCity => 'Nasr City';

  @override
  String get areaNewCairo => 'New Cairo';

  @override
  String get areaObour => 'Obour City';

  @override
  String get areaOctober => '6th of October';

  @override
  String get areaSheikhZayed => 'Sheikh Zayed';

  @override
  String get areaShorouk => 'Shorouk';

  @override
  String get areaShubra => 'Shubra';

  @override
  String get areaZamalek => 'Zamalek';

  @override
  String get areaOther => 'Another area';

  @override
  String get vehicleTitle => 'Your vehicle';

  @override
  String get editVehicleTitle => 'Edit your vehicle';

  @override
  String get editVehicleNotice =>
      'Our team reviews changes. You can\'t go online until they\'re approved.';

  @override
  String get vehicleTypeLabel => 'Vehicle type';

  @override
  String get vehicleEconomy => 'Economy car';

  @override
  String get vehicleEconomyBody => '4 seats';

  @override
  String get vehicleComfort => 'Comfort car';

  @override
  String get vehicleComfortBody => '4 seats, newer model';

  @override
  String get vehicleMotorbike => 'Motorbike';

  @override
  String get vehicleMotorbikeBody => '1 passenger';

  @override
  String get makeModelLabel => 'Make and model';

  @override
  String get makeModelInvalid => 'Enter the make and the model.';

  @override
  String get yearLabel => 'Year';

  @override
  String yearInvalid(String last) {
    return 'Enter a year from 1990 to $last.';
  }

  @override
  String get colourLabel => 'Colour';

  @override
  String get colourInvalid => 'Enter the colour.';

  @override
  String get plateLabel => 'Plate';

  @override
  String get plateInvalid =>
      'Enter the plate in Arabic letters and numbers, such as ⁧س ن ق 4826⁩.';

  @override
  String get plateHelper => 'A new plate needs a new vehicle licence.';

  @override
  String vehicleSummary(String colour, String makeModel) {
    return '$colour $makeModel';
  }

  @override
  String get sendForReview => 'Send for review';

  @override
  String get yourDocumentsTitle => 'Your documents';

  @override
  String get documentsTitle => 'Documents';

  @override
  String get documentsNotice =>
      'Take clear photos with all four corners showing.';

  @override
  String get documentNationalId => 'National ID';

  @override
  String get documentDrivingLicence => 'Driving licence';

  @override
  String get documentVehicleLicence => 'Vehicle licence';

  @override
  String get documentCriminalRecord => 'Criminal record';

  @override
  String get documentPhoto => 'Your photo';

  @override
  String get bothSides => 'Front and back';

  @override
  String get certificate => 'Certificate';

  @override
  String get faceAndShoulders => 'Face and shoulders';

  @override
  String get statusApproved => 'Approved';

  @override
  String get statusInReview => 'In review';

  @override
  String get statusRejected => 'Rejected';

  @override
  String get statusExpiring => 'Expiring';

  @override
  String get statusExpired => 'Expired';

  @override
  String get statusAdded => 'Added';

  @override
  String get addPhoto => 'Add photo';

  @override
  String get sentToday => 'Sent today';

  @override
  String sentOn(String date) {
    return 'Sent $date';
  }

  @override
  String get checkedToday => 'Checked today';

  @override
  String checkedOn(String date) {
    return 'Checked $date';
  }

  @override
  String get readyToSend => 'Ready to send';

  @override
  String validUntil(String date) {
    return 'Until $date';
  }

  @override
  String endsOn(String date) {
    return 'Ends $date';
  }

  @override
  String endedOn(String date) {
    return 'Ended $date';
  }

  @override
  String replaceBefore(String document, String date) {
    return 'Replace your $document before $date to stay online.';
  }

  @override
  String replaceExpired(String document) {
    return 'Your $document has expired. You can\'t go online until a new one is approved.';
  }

  @override
  String replaceDocument(String document) {
    return 'Replace $document';
  }

  @override
  String documentEndsIn(String document, int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$document ends in $days days',
      one: '$document ends in 1 day',
      zero: '$document ends today',
    );
    return '$_temp0';
  }

  @override
  String get documentsAttention => 'Needs your attention';

  @override
  String rejectedBecause(String reason) {
    return 'Rejected: $reason';
  }

  @override
  String get frontSide => 'Front side';

  @override
  String get backSide => 'Back side';

  @override
  String get frontSideAdded => 'Front side added';

  @override
  String get backSideAdded => 'Back side added';

  @override
  String get photoAdded => 'Photo added';

  @override
  String get certificatePhoto => 'Photo of the certificate';

  @override
  String get newPhoto => 'Take a new photo';

  @override
  String get photoHint => 'Take a photo or choose one';

  @override
  String get photoHintRejected => 'Use good light and hold still';

  @override
  String get photoHintChange => 'Tap to change it';

  @override
  String get photoFromCamera => 'Take a photo';

  @override
  String get photoFromGallery => 'Choose from your phone';

  @override
  String get photoPreparing => 'Preparing the photo';

  @override
  String get photoUnreadable =>
      'We couldn\'t open that photo. Try another one.';

  @override
  String get photoCameraOff =>
      'We couldn\'t open the camera. Choose a photo from your phone.';

  @override
  String get expiryDateLabel => 'Expiry date';

  @override
  String get issueDateLabel => 'Issue date';

  @override
  String issueDateHelper(int months) {
    String _temp0 = intl.Intl.pluralLogic(
      months,
      locale: localeName,
      other: 'It must be less than $months months old.',
      one: 'It must be less than 1 month old.',
    );
    return '$_temp0';
  }

  @override
  String get documentsPrivate =>
      'Only our review team can open your documents.';

  @override
  String get photoPrivate =>
      'Our team reviews your photo. Riders see it during a trip.';

  @override
  String get saveDocument => 'Save document';

  @override
  String get sendAgain => 'Send again';

  @override
  String get sending => 'Sending…';

  @override
  String get inReviewTitle => 'We\'re checking your documents';

  @override
  String get inReviewBody =>
      'You can close the app and come back later to see the result.';

  @override
  String get documentInReviewBody =>
      'You can\'t go online until they\'re approved.';

  @override
  String get vehicleInReviewTitle => 'We\'re checking your vehicle';

  @override
  String get vehicleInReviewBody =>
      'You can\'t go online until it\'s approved.';

  @override
  String get vehicleRejectedTitle => 'We couldn\'t approve your vehicle';

  @override
  String get documentProblemTitle => 'A document needs your attention';

  @override
  String get documentProblemBody =>
      'Open your documents to see what\'s missing.';

  @override
  String get seeMyDocuments => 'See my documents';

  @override
  String approvedTitle(String name) {
    return 'You\'re approved, $name';
  }

  @override
  String get approvedBody =>
      'Trips haven\'t started yet. We\'ll show them here when they do.';

  @override
  String get applicationRejectedTitle =>
      'We couldn\'t approve your application';

  @override
  String applicationRejectedBody(String reason) {
    return '$reason\nContact support if you think this is a mistake.';
  }

  @override
  String get vehicleRow => 'Vehicle';

  @override
  String get setupLoading => 'Loading your application';

  @override
  String get setupErrorTitle => 'We couldn\'t load your application';

  @override
  String get errorDocumentExpired =>
      'This document has already expired. Send a newer one.';

  @override
  String get errorDateInvalid => 'Check the date and try again.';

  @override
  String get errorFileMissing => 'The photos didn\'t arrive. Add them again.';

  @override
  String get errorSetupIncomplete =>
      'Something is still missing. Check your vehicle and your documents.';

  @override
  String get errorOutOfDate =>
      'Your application has changed. Go back and check it.';

  @override
  String get mapLabel => 'Map';

  @override
  String get mapSourcesTitle => 'Where the map comes from';

  @override
  String get locationTitle => 'Find your pickup point';

  @override
  String get locationBody =>
      'Your location helps us place your pickup on the map. You can also search or drop a pin.';

  @override
  String get allowLocation => 'Allow location';

  @override
  String get enterPickupMyself => 'Enter pickup myself';

  @override
  String get showMyLocation => 'Show my location';

  @override
  String get useMyLocation => 'Use my location';

  @override
  String get findingLocation => 'Finding your location…';

  @override
  String get locationOffTitle => 'Location is off';

  @override
  String get locationOffBody =>
      'Turn on location in your phone\'s settings, or search for your pickup instead.';

  @override
  String get locationBlockedTitle => '4B can\'t use your location';

  @override
  String get locationBlockedBody =>
      'Allow location for 4B in your phone\'s settings, or search for your pickup instead.';

  @override
  String get locationNotFoundTitle => 'We couldn\'t find you';

  @override
  String get locationNotFoundBody =>
      'Try again near a window or outside, or search for your pickup instead.';

  @override
  String get openSettings => 'Open settings';

  @override
  String get notNow => 'Not now';

  @override
  String whereTo(String name) {
    return 'Where are you going, $name?';
  }

  @override
  String get searchPlaceHint => 'Search for a place or address';

  @override
  String get planTitle => 'Plan your ride';

  @override
  String get pickup => 'Pickup';

  @override
  String get destination => 'Destination';

  @override
  String get pickOnMap => 'Pick on the map';

  @override
  String get seePrices => 'See prices';

  @override
  String get searching => 'Searching…';

  @override
  String get noPlacesFound =>
      'Nothing found. Try another name, or pick on the map.';

  @override
  String get confirmPlaceTitle => 'Is this the right place?';

  @override
  String get confirmPickupTitle => 'Is this your pickup point?';

  @override
  String get moveMapHint => 'Move the map to change it.';

  @override
  String get setDestination => 'Set destination';

  @override
  String get setPickup => 'Set pickup';

  @override
  String get usePlace => 'Use this place';

  @override
  String get searchInstead => 'Search instead';

  @override
  String get findingAddress => 'Finding the address…';

  @override
  String get addressNotFound =>
      'We couldn\'t find the address. You can still use this point.';

  @override
  String get pinnedPlace => 'Pin on the map';

  @override
  String get outsideTitle => 'We don\'t go there yet';

  @override
  String get outsidePickupTitle => 'We don\'t pick up there yet';

  @override
  String get outsideArea => 'Outside our Cairo service area';

  @override
  String get outsideDestinationNotice => 'Choose a destination inside Cairo.';

  @override
  String get outsidePickupNotice => 'Choose a pickup inside Cairo.';

  @override
  String get outsidePlaceNotice => 'Choose a place inside Cairo.';

  @override
  String get chooseAnotherPlace => 'Choose another place';

  @override
  String get chooseRide => 'Choose a ride';

  @override
  String get rideEconomy => 'Economy';

  @override
  String get rideComfort => 'Comfort';

  @override
  String get rideMotorbike => 'Motorbike';

  @override
  String seats(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count seats',
      one: '1 seat',
    );
    return '$_temp0';
  }

  @override
  String price(String amount) {
    return 'EGP $amount';
  }

  @override
  String get loadingPrices => 'Getting prices…';

  @override
  String get testPrices =>
      'These are test prices. You can\'t request a ride yet.';

  @override
  String pricesExpired(int minutes) {
    String _temp0 = intl.Intl.pluralLogic(
      minutes,
      locale: localeName,
      other: 'Prices are held for $minutes minutes. These have run out.',
      one: 'Prices are held for 1 minute. These have run out.',
    );
    return '$_temp0';
  }

  @override
  String get getNewPrices => 'Get new prices';

  @override
  String get pricesErrorTitle => 'We couldn\'t get the prices';

  @override
  String get changePlaces => 'Change places';

  @override
  String get savedPlaces => 'Saved places';

  @override
  String get savedPlacesEmpty =>
      'Save home, work and other places you go to often.';

  @override
  String get savedPlacesLoading => 'Loading your places';

  @override
  String get addPlace => 'Add a place';

  @override
  String get editPlace => 'Edit place';

  @override
  String get placeHome => 'Home';

  @override
  String get placeWork => 'Work';

  @override
  String get placeOther => 'Another place';

  @override
  String get placeNameLabel => 'Name';

  @override
  String get placeNameHint => 'Gym, for example';

  @override
  String get placeNameInvalid => 'Enter a name with 1 to 40 characters.';

  @override
  String get addressLabel => 'Address';

  @override
  String get addressMissing => 'Choose the address.';

  @override
  String get savePlace => 'Save place';

  @override
  String get saving => 'Saving…';

  @override
  String get deletePlace => 'Delete place';

  @override
  String deletePlaceTitle(String name) {
    return 'Delete $name?';
  }

  @override
  String get deletePlaceBody => 'You can add it again later.';

  @override
  String get keepPlace => 'Keep it';

  @override
  String get errorPlacesTooClose =>
      'Your pickup and destination are almost the same place. Choose a different pickup or destination.';

  @override
  String get errorNoRoute => 'We couldn\'t find a route between these places.';

  @override
  String get errorNoPrices => 'There are no prices for this trip right now.';

  @override
  String get errorPlaceLimit =>
      'You have saved as many places as you can. Delete one first.';

  @override
  String get errorPlaceNotFound => 'This place is no longer saved.';

  @override
  String get errorUnavailable =>
      'This isn\'t working right now. Try again in a moment.';
}
