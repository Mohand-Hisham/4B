import 'package:flutter/widgets.dart';
import 'package:fourb_design_system/fourb_design_system.dart';
import 'package:fourb_domain/fourb_domain.dart';
import 'package:fourb_l10n/fourb_l10n.dart';

String dayText(BuildContext context, DateTime day) =>
    formatDay(day, Localizations.localeOf(context).languageCode);

extension DriverFailureText on DriverFailure {
  /// [minAge] comes from the server, so the message matches its rule.
  String describe(AppLocalizations text, DriverSetup setup) => switch (this) {
    DriverFailure.nameInvalid => text.fullNameInvalid,
    DriverFailure.tooYoung => text.birthDateHelper(setup.minAge),
    DriverFailure.dateInvalid => text.errorDateInvalid,
    DriverFailure.yearInvalid => text.yearInvalid('${setup.today.year + 1}'),
    DriverFailure.plateInvalid => text.plateInvalid,
    DriverFailure.documentExpired => text.errorDocumentExpired,
    DriverFailure.fileMissing => text.errorFileMissing,
    DriverFailure.setupIncomplete => text.errorSetupIncomplete,
    DriverFailure.outOfDate => text.errorOutOfDate,
    DriverFailure.rateLimited => text.errorRateLimited,
    DriverFailure.suspended => text.suspendedTitle,
    DriverFailure.network => text.errorNetwork,
    DriverFailure.sessionEnded || DriverFailure.unknown => text.errorUnknown,
  };
}

extension DocumentKindText on DocumentKind {
  String title(AppLocalizations text) => switch (this) {
    DocumentKind.nationalId => text.documentNationalId,
    DocumentKind.drivingLicence => text.documentDrivingLicence,
    DocumentKind.vehicleLicence => text.documentVehicleLicence,
    DocumentKind.criminalRecord => text.documentCriminalRecord,
    DocumentKind.photo => text.documentPhoto,
  };

  /// The title inside an English sentence: "driving licence".
  String inSentence(AppLocalizations text) {
    final title = this.title(text);
    return title[0].toLowerCase() + title.substring(1);
  }

  String needed(AppLocalizations text) => switch (this) {
    DocumentKind.criminalRecord => text.certificate,
    DocumentKind.photo => text.faceAndShoulders,
    _ => text.bothSides,
  };
}

extension DriverDocumentText on DriverDocument {
  /// The line below the title on the documents screen.
  String subtitle(BuildContext context, DriverSetup setup) {
    final text = AppLocalizations.of(context);
    String day(DateTime? day) => day == null ? '' : dayText(context, day);
    final today = changedOn == setup.today;
    switch (state) {
      case DocumentState.missing:
        return kind.needed(text);
      case DocumentState.pending:
        if (setup.status == DriverStatus.draft) return text.readyToSend;
        return today ? text.sentToday : text.sentOn(day(changedOn));
      case DocumentState.rejected:
        return rejectReason ?? '';
      case DocumentState.approved:
        if (setup.status == DriverStatus.approved && expiresOn != null) {
          return text.validUntil(day(expiresOn));
        }
        return today ? text.checkedToday : text.checkedOn(day(changedOn));
      case DocumentState.expiring:
        return text.endsOn(day(expiresOn));
      case DocumentState.expired:
        return text.endedOn(day(expiresOn));
    }
  }

  StatusChip chip(AppLocalizations text, DriverSetup setup) => switch (state) {
    DocumentState.missing => StatusChip(text.addPhoto),
    // Nobody checks a document before the application is sent.
    DocumentState.pending =>
      setup.status == DriverStatus.draft
          ? StatusChip(text.statusAdded, tone: Tone.success)
          : StatusChip(text.statusInReview, tone: Tone.info),
    DocumentState.approved => StatusChip(
      text.statusApproved,
      tone: Tone.success,
    ),
    DocumentState.rejected => StatusChip(
      text.statusRejected,
      tone: Tone.danger,
    ),
    DocumentState.expiring => StatusChip(
      text.statusExpiring,
      tone: Tone.warning,
    ),
    DocumentState.expired => StatusChip(text.statusExpired, tone: Tone.danger),
  };
}

extension DriverAreaText on DriverArea {
  String title(AppLocalizations text) => switch (this) {
    DriverArea.ainShams => text.areaAinShams,
    DriverArea.dokki => text.areaDokki,
    DriverArea.downtown => text.areaDowntown,
    DriverArea.faisal => text.areaFaisal,
    DriverArea.giza => text.areaGiza,
    DriverArea.haram => text.areaHaram,
    DriverArea.heliopolis => text.areaHeliopolis,
    DriverArea.helwan => text.areaHelwan,
    DriverArea.maadi => text.areaMaadi,
    DriverArea.mohandessin => text.areaMohandessin,
    DriverArea.mokattam => text.areaMokattam,
    DriverArea.nasrCity => text.areaNasrCity,
    DriverArea.newCairo => text.areaNewCairo,
    DriverArea.obour => text.areaObour,
    DriverArea.october => text.areaOctober,
    DriverArea.sheikhZayed => text.areaSheikhZayed,
    DriverArea.shorouk => text.areaShorouk,
    DriverArea.shubra => text.areaShubra,
    DriverArea.zamalek => text.areaZamalek,
    DriverArea.other => text.areaOther,
  };
}
