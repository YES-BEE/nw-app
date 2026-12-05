import 'package:flutter_test/flutter_test.dart';
import 'package:nw_pad/features/lots/domain/placement_scan.dart';

void main() {
  const processScan = PlacementScan(
    lotId: 'lot',
    visitId: 'visit-1',
    executionId: 'execution-1',
    assetType: 'PROCESS',
    uid: 'process-uid',
  );
  test('process placement UID becomes the backend process start body', () {
    expect(
      processScan.startRequest(
        visit: 'visit-1',
        execution: 'execution-1',
        nfcMode: 'PROCESS',
      ),
      {'processNfcUid': 'process-uid'},
    );
  });
  test('device placement UID becomes the backend device start body', () {
    const scan = PlacementScan(
      lotId: 'lot',
      visitId: 'visit-1',
      executionId: 'execution-1',
      assetType: 'MACHINE',
      uid: 'machine-uid',
    );
    expect(
      scan.startRequest(
        visit: 'visit-1',
        execution: 'execution-1',
        nfcMode: 'DEVICES',
      ),
      {
        'machineNfcUids': ['machine-uid'],
      },
    );
  });
  test(
    'placement evidence cannot be reused for another visit, execution or NFC mode',
    () {
      expect(
        processScan.startRequest(
          visit: 'visit-2',
          execution: 'execution-1',
          nfcMode: 'PROCESS',
        ),
        isNull,
      );
      expect(
        processScan.startRequest(
          visit: 'visit-1',
          execution: 'execution-2',
          nfcMode: 'PROCESS',
        ),
        isNull,
      );
      expect(
        processScan.startRequest(
          visit: 'visit-1',
          execution: 'execution-1',
          nfcMode: 'DEVICES',
        ),
        isNull,
      );
    },
  );
}
