import 'package:flutter/widgets.dart';
import 'package:fourb_domain/fourb_domain.dart';
import 'package:fourb_l10n/fourb_l10n.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// The language that place names are asked for in.
String languageOf(BuildContext context) =>
    Localizations.localeOf(context).languageCode;

extension PlaceText on Place {
  String title(AppLocalizations text) => name.isEmpty ? text.pinnedPlace : name;

  /// The name with its area, for a field.
  String oneLine(AppLocalizations text) =>
      name.isEmpty ? text.pinnedPlace : fullAddress;
}

extension SavedPlaceText on SavedPlace {
  String title(AppLocalizations text) => name ?? kind.title(text);
}

extension SavedPlaceKindText on SavedPlaceKind {
  String title(AppLocalizations text) => switch (this) {
    SavedPlaceKind.home => text.placeHome,
    SavedPlaceKind.work => text.placeWork,
    SavedPlaceKind.other => text.placeOther,
  };

  IconData get icon => switch (this) {
    SavedPlaceKind.home => LucideIcons.house,
    SavedPlaceKind.work => LucideIcons.briefcase,
    SavedPlaceKind.other => LucideIcons.mapPin,
  };
}

extension RideFailureText on RideFailure {
  String describe(AppLocalizations text) => switch (this) {
    RideFailure.pickupOutsideArea => text.outsidePickupNotice,
    RideFailure.destinationOutsideArea => text.outsideDestinationNotice,
    RideFailure.placesTooClose => text.errorPlacesTooClose,
    RideFailure.noRoute => text.errorNoRoute,
    RideFailure.noPrices => text.errorNoPrices,
    RideFailure.nameInvalid => text.placeNameInvalid,
    RideFailure.placeLimit => text.errorPlaceLimit,
    RideFailure.placeNotFound => text.errorPlaceNotFound,
    RideFailure.rateLimited => text.errorRateLimited,
    RideFailure.suspended => text.suspendedTitle,
    RideFailure.network => text.errorNetwork,
    RideFailure.unavailable => text.errorUnavailable,
    RideFailure.sessionEnded || RideFailure.unknown => text.errorUnknown,
  };
}
