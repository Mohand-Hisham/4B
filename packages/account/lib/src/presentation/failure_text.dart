import 'package:fourb_domain/fourb_domain.dart';
import 'package:fourb_l10n/fourb_l10n.dart';

extension AccountFailureText on AccountFailure {
  String describe(AppLocalizations text) => switch (this) {
    AccountFailure.codeInvalid => text.errorCodeInvalid,
    AccountFailure.codeExpired => text.errorCodeExpired,
    AccountFailure.rateLimited => text.errorRateLimited,
    AccountFailure.phoneNotSupported => text.phoneInvalid,
    AccountFailure.deliveryFailed => text.errorDelivery,
    AccountFailure.nameInvalid => text.nameInvalid,
    AccountFailure.documentsOutdated => text.errorDocuments,
    AccountFailure.suspended => text.suspendedTitle,
    AccountFailure.network => text.errorNetwork,
    AccountFailure.sessionEnded || AccountFailure.unknown => text.errorUnknown,
  };
}
