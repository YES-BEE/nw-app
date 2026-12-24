import '../../../core/data/page.dart';
import '../../../core/data/json_fields.dart';
import '../../../core/network/authenticated_api_client.dart';
import '../domain/process_execution.dart';
import '../../nfc/domain/nfc_tag.dart';

class LotWorkRepository {
  const LotWorkRepository(this._client);
  final AuthenticatedApiClient _client;
  Future<NfcTag> resolveTag(String uid) async => NfcTag.fromJson(
    await _client.request('nfc/resolve', method: 'POST', body: {'uid': uid}),
  );
  Future<List<ProcessExecution>> processes(String visitId) async {
    final result = <ProcessExecution>[];
    for (var page = 0; ; page++) {
      final batch = Page.fromJson(
        await _client.get(
          'station-visits/${Uri.encodeComponent(visitId)}/processes?page=$page&size=20',
        ),
        ProcessExecution.fromJson,
      );
      result.addAll(batch.items);
      if (batch.items.isEmpty || result.length >= batch.total) return result;
    }
  }

  Future<void> transition(
    String id,
    String action,
    Map<String, Object?> body,
  ) async {
    if (!const {
          'start',
          'pause',
          'resume',
          'block',
          'unblock',
          'skip',
          'complete',
        }.contains(action) ||
        body.keys.any(
          (key) => !const {
            'reason',
            'processNfcUid',
            'machineNfcUids',
            'passedQuantity',
            'rejectedQuantity',
            'remarks',
          }.contains(key),
        )) {
      throw const FormatException('Invalid process action request');
    }
    for (final key in ['reason', 'processNfcUid', 'remarks']) {
      jsonString(body, key);
    }
    for (final key in ['passedQuantity', 'rejectedQuantity']) {
      jsonNumber(body, key);
    }
    final machines = body['machineNfcUids'];
    if (machines != null &&
        (machines is! List ||
            machines.any(
              (Object? uid) => uid is! String || uid.trim().isEmpty,
            ))) {
      throw const FormatException('Invalid machineNfcUids');
    }
    final response = await _client.request(
      'process-executions/${Uri.encodeComponent(id)}/$action',
      method: 'POST',
      body: body,
    );
    final expectedStatus = switch (action) {
      'start' || 'resume' => 'IN_PROGRESS',
      'unblock' => 'PENDING',
      'pause' => 'PAUSED',
      'block' => 'BLOCKED',
      'skip' => 'SKIPPED',
      'complete' => 'COMPLETED',
      _ => throw const FormatException('Invalid process action'),
    };
    if (response['id'] != id || response['status'] != expectedStatus) {
      throw const FormatException('Unconfirmed process action');
    }
  }
}
