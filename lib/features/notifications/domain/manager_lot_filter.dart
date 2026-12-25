/// Lot states available in the Process Manager listing, including read-only cancellations.
enum ManagerLotFilter {
  all,
  incoming,
  atStation,
  inProcess,
  paused,
  inStorage,
  atQc,
  readyToDispatch,
  cancelled;

  List<String> get statuses => switch (this) {
    all => const [
      'DISPATCHED',
      'AT_STATION',
      'IN_PROCESS',
      'IN_STORAGE',
      'AT_QC',
      'READY_FOR_DISPATCH',
      'CANCELLED',
    ],
    incoming => const ['DISPATCHED'],
    atStation => const ['AT_STATION'],
    inProcess => const ['IN_PROCESS'],
    paused => const ['AT_STATION', 'IN_PROCESS', 'IN_STORAGE', 'AT_QC'],
    inStorage => const ['IN_STORAGE'],
    atQc => const ['AT_QC'],
    readyToDispatch => const ['READY_FOR_DISPATCH'],
    cancelled => const ['CANCELLED'],
  };

  String? get processStatus => this == paused ? 'PAUSED' : null;
}
