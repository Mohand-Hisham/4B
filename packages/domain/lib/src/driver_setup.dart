import 'dart:typed_data';

import 'account.dart';

/// Where a driver's application stands.
enum DriverStatus { draft, submitted, approved, rejected, suspended }

enum VehicleType { economy, comfort, motorbike }

/// What staff decided about a vehicle.
enum ReviewStatus { pending, approved, rejected }

/// The documents every driver needs, in the order the app shows them.
enum DocumentKind {
  nationalId('national_id', twoSides: true),
  drivingLicence('driving_licence', twoSides: true),
  vehicleLicence('vehicle_licence', twoSides: true),
  criminalRecord('criminal_record', date: DocumentDate.issued),
  photo('photo', date: DocumentDate.none);

  const DocumentKind(
    this.code, {
    this.twoSides = false,
    this.date = DocumentDate.expires,
  });

  /// The name the server uses.
  final String code;
  final bool twoSides;
  final DocumentDate date;
}

/// Which date the driver copies from a document.
enum DocumentDate { expires, issued, none }

enum DocumentState { missing, pending, rejected, approved, expiring, expired }

/// Where a driver lives, from a fixed list.
enum DriverArea {
  ainShams('ain_shams'),
  dokki('dokki'),
  downtown('downtown'),
  faisal('faisal'),
  giza('giza'),
  haram('haram'),
  heliopolis('heliopolis'),
  helwan('helwan'),
  maadi('maadi'),
  mohandessin('mohandessin'),
  mokattam('mokattam'),
  nasrCity('nasr_city'),
  newCairo('new_cairo'),
  obour('obour'),
  october('october'),
  sheikhZayed('sheikh_zayed'),
  shorouk('shorouk'),
  shubra('shubra'),
  zamalek('zamalek'),
  other('other');

  const DriverArea(this.code);

  /// The name the server uses.
  final String code;
}

class DriverDetails {
  const DriverDetails({
    required this.fullName,
    required this.dateOfBirth,
    required this.area,
  });

  final String fullName;

  /// A date at midnight UTC, like every other date here.
  final DateTime dateOfBirth;
  final DriverArea area;
}

/// What a driver tells us about a vehicle.
class VehicleDetails {
  const VehicleDetails({
    required this.type,
    required this.makeModel,
    required this.year,
    required this.colour,
    required this.plate,
  });

  final VehicleType type;
  final String makeModel;
  final int year;
  final String colour;
  final String plate;
}

class DriverVehicle {
  const DriverVehicle({
    required this.details,
    required this.status,
    this.rejectReason,
  });

  final VehicleDetails details;
  final ReviewStatus status;
  final String? rejectReason;
}

class DriverDocument {
  const DriverDocument({
    required this.kind,
    required this.state,
    this.rejectReason,
    this.expiresOn,
    this.changedOn,
    this.daysLeft,
  });

  final DocumentKind kind;
  final DocumentState state;
  final String? rejectReason;
  final DateTime? expiresOn;

  /// The day it was sent, or checked once staff decided.
  final DateTime? changedOn;
  final int? daysLeft;

  /// The driver has to do something before they can drive.
  bool get isProblem => switch (state) {
    DocumentState.missing ||
    DocumentState.rejected ||
    DocumentState.expired => true,
    DocumentState.pending ||
    DocumentState.approved ||
    DocumentState.expiring => false,
  };
}

/// The three steps before a driver can apply.
enum SetupStep { details, vehicle, documents }

/// What the driver app shows on its home screen.
enum DriverStage {
  setup,
  inReview,
  rejected,
  suspended,
  approved,
  vehicleInReview,
  vehicleProblem,
  documentProblem,

  /// An approved driver's document no longer counts, and its replacement waits.
  documentInReview,
}

/// Everything a driver filled in, and what staff decided, as the server says it.
class DriverSetup {
  const DriverSetup({
    required this.status,
    required this.details,
    required this.vehicle,
    required this.documents,
    required this.readyToSubmit,
    required this.documentsInForce,
    required this.today,
    required this.minAge,
    required this.criminalRecordMonths,
    this.reviewNote,
    this.approvedAt,
  });

  final DriverStatus status;
  final DriverDetails? details;
  final DriverVehicle? vehicle;

  /// One for each [DocumentKind], in that order.
  final List<DriverDocument> documents;
  final bool readyToSubmit;

  /// Whether every document has an approved version that hasn't expired, even
  /// while a newer one waits for review.
  final bool documentsInForce;

  /// The date in Cairo, so a wrong clock on the phone doesn't matter.
  final DateTime today;
  final int minAge;
  final int criminalRecordMonths;

  /// Why staff rejected the application or sent it back.
  final String? reviewNote;

  /// Identifies one approval, so the app congratulates the driver once.
  final String? approvedAt;

  DriverDocument document(DocumentKind kind) =>
      documents.firstWhere((document) => document.kind == kind);

  SetupStep get nextStep {
    if (details == null) return SetupStep.details;
    final vehicle = this.vehicle;
    return vehicle == null || vehicle.status == ReviewStatus.rejected
        ? SetupStep.vehicle
        : SetupStep.documents;
  }

  DriverStage get stage {
    switch (status) {
      case DriverStatus.draft:
        return DriverStage.setup;
      case DriverStatus.rejected:
        return DriverStage.rejected;
      case DriverStatus.suspended:
        return DriverStage.suspended;
      case DriverStatus.submitted || DriverStatus.approved:
        if (vehicle?.status == ReviewStatus.rejected) {
          return DriverStage.vehicleProblem;
        }
        if (documents.any((document) => document.isProblem)) {
          return DriverStage.documentProblem;
        }
        if (status == DriverStatus.submitted) return DriverStage.inReview;
        if (vehicle?.status != ReviewStatus.approved) {
          return DriverStage.vehicleInReview;
        }
        return documentsInForce
            ? DriverStage.approved
            : DriverStage.documentInReview;
    }
  }
}

/// Why a driver setup request failed. The app translates each one.
enum DriverFailure implements Exception {
  nameInvalid,
  tooYoung,
  dateInvalid,
  yearInvalid,
  plateInvalid,
  documentExpired,

  /// The upload is gone or was used before. Taking the photos again fixes it.
  fileMissing,
  setupIncomplete,

  /// Staff changed the application in the meantime.
  outOfDate,
  rateLimited,
  suspended,
  sessionEnded,
  network,
  unknown,
}

/// The signed-in driver's application.
///
/// Every method throws a [DriverFailure] when it fails. Methods that change
/// something return the new state.
abstract interface class DriverRepository {
  Future<DriverSetup> loadSetup();
  Future<DriverSetup> saveDetails(DriverDetails details);
  Future<DriverSetup> saveVehicle(VehicleDetails vehicle);

  /// Uploads one side of a document and returns its path, for [saveDocument].
  Future<String> uploadPhoto(DocumentKind kind, Uint8List jpeg);

  /// Sends the document for review. [date] is the one [DocumentKind.date] names.
  Future<DriverSetup> saveDocument({
    required DocumentKind kind,
    required String frontPath,
    String? backPath,
    DateTime? date,
  });

  /// Sends the whole application for review.
  Future<DriverSetup> submit();
}

/// Tidies a full name, or returns null if the server would refuse it.
String? tidyFullName(String text) {
  final name = tidyText(text, minLength: 5, maxLength: 100);
  return name != null && name.contains(' ') ? name : null;
}

/// One spelling for each Egyptian plate: 1 to 3 Arabic letters, then 1 to 4
/// digits. Null if [text] isn't a plate. The server reads plates the same way.
String? tidyPlate(String text) {
  const variants = {'أ': 'ا', 'إ': 'ا', 'آ': 'ا', 'ى': 'ي', 'ة': 'ه'};
  final compact = westernDigits(text)
      .replaceAll(RegExp(r'[\s-]'), '')
      .replaceAllMapped(RegExp('[أإآىة]'), (match) => variants[match[0]]!);
  final match = RegExp(
    r'^(?:([ء-غف-ي]{1,3})([0-9]{1,4})|([0-9]{1,4})([ء-غف-ي]{1,3}))$',
  ).firstMatch(compact);
  if (match == null) return null;
  final letters = match[1] ?? match[4]!;
  return '${letters.split('').join(' ')} ${match[2] ?? match[3]}';
}

/// The latest birth date of someone who is [age] on [today].
DateTime latestBirthDate(DateTime today, int age) =>
    monthsBefore(today, age * 12);

/// The same day [months] earlier, or the last day of a shorter month.
DateTime monthsBefore(DateTime date, int months) {
  final lastDay = DateTime.utc(date.year, date.month - months + 1, 0);
  return date.day < lastDay.day
      ? DateTime.utc(lastDay.year, lastDay.month, date.day)
      : lastDay;
}

/// Only the date, as the server writes it.
String isoDate(DateTime date) => date.toIso8601String().substring(0, 10);
