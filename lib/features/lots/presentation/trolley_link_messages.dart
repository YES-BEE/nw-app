import '../../../l10n/generated/app_localizations.dart';
import '../domain/trolley_link_failure.dart';

extension TrolleyLinkMessages on TrolleyLinkFailure {
  String localize(AppLocalizations strings) => switch (kind) {
    TrolleyLinkFailureKind.unknownTag => strings.tagNotFound,
    TrolleyLinkFailureKind.wrongAsset => strings.tagNotTrolley,
    TrolleyLinkFailureKind.unconfirmed => strings.trolleyLinkUnconfirmed,
    TrolleyLinkFailureKind.request => strings.trolleyLinkFailed,
  };
}
