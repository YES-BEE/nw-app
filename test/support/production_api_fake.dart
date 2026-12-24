import 'package:nw_pad/core/network/authenticated_api_client.dart';

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:nw_pad/features/auth/domain/auth_models.dart';

import 'auth_fakes.dart';

class ProductionApiFake extends FakeAuthApi implements ResourceApi {
  bool paginateLots = false;
  bool variedCards = false;
  bool paginated = false;
  bool failNextPage = false;
  final styleRequests = <String>[];
  final resourceRequests = <String>[];
  Completer<Map<String, Object?>>? delayedSearch;
  final pendingResponses = <String, Completer<Map<String, Object?>>>{};
  @override
  Future<AuthProfile> profile(String token) async => const AuthProfile(
    username: 'creator',
    displayName: 'Creator',
    mustChangePassword: false,
    role: 'STYLE_CONFIGURATOR',
    moduleKeys: {'lots', 'tags'},
  );
  @override
  Future<Map<String, Object?>> request(
    String token,
    String path, {
    String method = 'GET',
    Map<String, Object?>? body,
  }) async {
    expect(token, 'test-access');
    expect(method, 'GET');
    resourceRequests.add(path);
    if (path.startsWith('styles?page=')) styleRequests.add(path);
    if (pendingResponses[path] case final pending?) return pending.future;
    final uri = Uri.parse(path);
    final status = uri.queryParameters['status'];
    final queryParameters = {...uri.queryParameters}..remove('status');
    final response = await _response(
      uri.replace(queryParameters: queryParameters).toString(),
    );
    if (status == null || !uri.path.endsWith('/lots')) return response;
    final rows = response['items'] as List;
    final matching = rows.where((row) => row['status'] == status).toList();
    return {
      ...response,
      'items': matching,
      'totalElements': rows.length == response['totalElements']
          ? matching.length
          : matching.isEmpty
          ? 0
          : response['totalElements'],
    };
  }

  Future<Map<String, Object?>> _response(String path) async {
    final query = Uri.parse(path).queryParameters['search'];
    if (query != null && path.startsWith('styles?page=')) {
      if (query == 'slow') return delayedSearch!.future;
      if (query == 'missing') {
        return {'items': [], 'page': 0, 'size': 20, 'totalElements': 0};
      }
      final page = Uri.parse(path).queryParameters['page'];
      return {
        'items': [
          {
            'id': 'result-$page',
            'style_number': 'FOUND-$page',
            'quantity_unit': 'KG',
            'total_quantity': 0,
            'status': 'RELEASED',
            'released_at': '2026-11-12T12:00:00Z',
          },
        ],
        'page': 0,
        'size': 20,
        'totalElements': 2,
      };
    }
    if (path == 'styles?page=1&size=10' && paginated) {
      if (failNextPage) {
        failNextPage = false;
        throw Exception('Network unavailable');
      }
      return {
        'items': [
          {
            'id': 'style-2',
            'style_number': 'STYLE-02',
            'status': 'RELEASED',
            'quantity_unit': 'KG',
            'total_quantity': 0,
          },
        ],
        'page': 0,
        'size': 20,
        'totalElements': 2,
      };
    }
    if (path == 'styles?page=0&size=10') {
      return {
        'items': [
          {
            'id': 'style-1',
            'style_number': 'STYLE-01',
            'released_at': '2026-11-12T12:00:00Z',
            'status': 'IN_PRODUCTION',
            'lot_count': 20,
            'lot_quantity': 100,
            'quantity_unit': 'KG',
            'total_quantity': 1775,
          },
          if (variedCards)
            {
              'id': 'style-2',
              'style_number': 'STYLE-02',
              'quantity_unit': 'KG',
              'total_quantity': 0,
              'description':
                  'A longer style description that uses the reserved description area without changing the card height.',
              'status': 'READY',
              'lot_count': 12,
            },
        ],
        'page': 0,
        'size': 20,
        'totalElements': paginated || variedCards ? 2 : 1,
      };
    }
    if (path.startsWith('styles/style-1/lots?') && query != null) {
      if (query == 'missing') {
        return {'items': [], 'page': 0, 'size': 20, 'totalElements': 0};
      }
      final page = Uri.parse(path).queryParameters['page'];
      return {
        'items': [
          {
            'id': 'filtered-lot-$page',
            'lot_number': 'MATCH-$page',
            'current_route_sequence': 1,
            'status': 'READY',
            'current_location_type': 'STORAGE',
            'storage_unit_code': 'SU-001',
          },
        ],
        'page': 0,
        'size': 20,
        'totalElements': 2,
      };
    }
    if (RegExp(
      r'^styles/(style-2|result-[01])/lots\?page=0&size=10$',
    ).hasMatch(path)) {
      return {
        'items': [
          {
            'id': 'other-lot',
            'lot_number': 'OTHER-LOT',
            'current_route_sequence': 1,
            'status': 'READY',
            'current_location_type': 'STORAGE',
            'storage_unit_code': 'SU-001',
          },
        ],
        'page': 0,
        'size': 20,
        'totalElements': 1,
      };
    }
    if (path == 'styles/style-1/lots?page=1&size=10' && paginateLots) {
      return {
        'items': [
          {
            'id': 'lot-2',
            'lot_number': 'LOT-02',
            'current_route_sequence': 1,
            'quantity_unit': 'KG',
            'quantity': 50,
            'status': 'READY',
            'current_location_type': 'TROLLEY',
          },
        ],
        'page': 0,
        'size': 20,
        'totalElements': 2,
      };
    }
    expect(path, 'styles/style-1/lots?page=0&size=10');
    return {
      'items': [
        {
          'id': 'lot-1',
          'lot_number': 'LOT-01',
          'current_route_sequence': 1,
          'style_number': 'STYLE-01',
          'status': 'READY',
          'quantity_unit': 'KG',
          'quantity': 100,
          'current_location_type': 'PROCESS_AREA',
        },
        if (variedCards) ...[
          {
            'id': 'lot-2',
            'lot_number': 'LOT-02',
            'current_route_sequence': 1,
            'status': 'DISPATCHED',
            'trolley_id': 'trolley-2',
            'trolley_code': 'T-02',
            'current_location_type': 'STORAGE',
            'storage_unit_code': 'SU-001',
          },
          {
            'id': 'lot-3',
            'lot_number': 'LOT-03',
            'current_route_sequence': 1,
            'status': 'READY',
            'current_location_type': 'COMPLETED',
          },
        ],
      ],
      'page': 0,
      'size': 20,
      'totalElements': paginateLots
          ? 2
          : variedCards
          ? 3
          : 1,
    };
  }
}
