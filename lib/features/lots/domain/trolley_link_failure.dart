enum TrolleyLinkFailureKind {
  unknownTag,
  wrongAsset,
  inactiveTag,
  occupied,
  alreadyLinked,
  access,
  network,
  unconfirmed,
  request,
}

class TrolleyLinkFailure implements Exception {
  const TrolleyLinkFailure(this.kind);
  final TrolleyLinkFailureKind kind;
}
