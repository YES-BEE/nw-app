import '../../../core/data/page.dart';
import '../../../core/network/authenticated_api_client.dart';
import '../domain/managed_tag.dart';

/// Uses the same tag lifecycle and request bodies as NW Track.
class TagsRepository {
  const TagsRepository(this.client);
  final AuthenticatedApiClient client;

  Future<Page<ManagedTag>> fetchPage({
    required int page,
    required int size,
    String search = '',
    String status = 'ACTIVE',
  }) async {
    final query = Uri(
      queryParameters: {
        'page': '$page',
        'size': '$size',
        'search': search,
        'status': status,
      },
    ).query;
    return Page.fromJson(
      await client.get('nfc-tags?$query'),
      ManagedTag.fromJson,
    );
  }

  String _path(String id) => 'nfc-tags/${Uri.encodeComponent(id)}';
  Future<ManagedTag> get(String id) async =>
      _decode(await client.get(_path(id)), id);

  Future<ManagedTag> save({
    String? id,
    required String name,
    required String uid,
  }) async => _decode(
    await client.request(
      id == null ? 'nfc-tags' : _path(id),
      method: id == null ? 'POST' : 'PUT',
      body: {'name': name.trim(), 'uid': uid.trim()},
    ),
    id,
  );

  Future<ManagedTag> delete(String id) async =>
      _decode(await client.request(_path(id), method: 'DELETE'), id);

  Future<ManagedTag> restore(String id) async => _decode(
    await client.request(
      '${_path(id)}/status',
      method: 'PATCH',
      body: {'status': 'ACTIVE'},
    ),
    id,
  );

  ManagedTag _decode(Map<String, Object?> json, String? id) {
    final tag = ManagedTag.fromJson(json);
    if (id != null && tag.id != id) {
      throw const FormatException('Tag ID mismatch');
    }
    return tag;
  }
}
