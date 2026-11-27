/// Actionable lot states supported by the Process Manager work queue.
enum ManagerLotFilter {
  all,
  incoming,
  atStation,
  inProcess,
  inStorage,
  atQc,
  readyToDispatch;

  List<String> get statuses => switch (this) {
    all => const [
      'DISPATCHED',
      'AT_STATION',
      'IN_PROCESS',
      'IN_STORAGE',
      'AT_QC',
      'READY_FOR_DISPATCH',
    ],
    incoming => const ['DISPATCHED'],
    atStation => const ['AT_STATION'],
    inProcess => const ['IN_PROCESS'],
    inStorage => const ['IN_STORAGE'],
    atQc => const ['AT_QC'],
    readyToDispatch => const ['READY_FOR_DISPATCH'],
  };
}
