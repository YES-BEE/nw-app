import '../../../core/data/page.dart';
import '../../../core/network/authenticated_api_client.dart';
import '../domain/process_execution.dart';

class LotWorkRepository {
  const LotWorkRepository(this._client);
  final AuthenticatedApiClient _client;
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
    final response = await _client.request(
      'process-executions/${Uri.encodeComponent(id)}/$action',
      method: 'POST',
      body: body,
    );
    if (response['id'] != id || response['status'] is! String) {
      throw const FormatException('Unconfirmed process action');
    }
  }
}
