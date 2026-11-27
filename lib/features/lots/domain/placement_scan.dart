/// NFC evidence from a confirmed placement, retained only in the active session.
class PlacementScan {
  const PlacementScan({
    required this.lotId,
    required this.visitId,
    required this.executionId,
    required this.assetType,
    required this.uid,
    this.machineName,
  });
  final String lotId;
  final String visitId;
  final String executionId;
  final String assetType;
  final String uid;
  final String? machineName;

  Map<String, Object?>? startRequest({
    required String visit,
    required String execution,
    required String nfcMode,
  }) {
    if (visit != visitId || execution != executionId) return null;
    if (nfcMode == 'PROCESS' && assetType == 'PROCESS') {
      return {'processNfcUid': uid};
    }
    if (nfcMode == 'DEVICES' && assetType == 'MACHINE') {
      return {
        'machineNfcUids': [uid],
      };
    }
    return null;
  }
}
