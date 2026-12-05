import '../../../l10n/generated/app_localizations.dart';
import '../domain/lot_dispatch.dart';

extension LotDispatchMessages on LotDispatchFailure {
  String localize(AppLocalizations labels) => switch (this) {
    LotDispatchFailure.trolleyRequired => labels.dispatchTrolleyRequired,
    LotDispatchFailure.notAllowed => labels.dispatchNotAllowed,
    LotDispatchFailure.access => labels.dispatchAccessDenied,
    LotDispatchFailure.unconfirmed => labels.dispatchUnconfirmed,
    LotDispatchFailure.request => labels.dispatchFailed,
  };
}
