enum TrolleyLinkFailureKind { unknownTag, wrongAsset, unconfirmed, request }

class TrolleyLinkFailure implements Exception {
  const TrolleyLinkFailure(this.kind);
  final TrolleyLinkFailureKind kind;
}
