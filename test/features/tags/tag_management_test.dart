import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nw_pad/core/network/authenticated_api_client.dart';
import 'package:nw_pad/features/nfc/domain/nfc_service.dart';
import 'package:nw_pad/features/tags/data/tags_repository.dart';
import 'package:nw_pad/features/tags/presentation/tags_controller.dart';
import 'package:nw_pad/features/tags/presentation/tag_management_page.dart';
import 'package:nw_pad/features/tags/presentation/tag_editor_sheet.dart';
import '../../support/test_app.dart';
import '../../support/auth_fakes.dart';
import '../../support/production_api_fake.dart';
import 'package:nw_pad/app/production_workspace.dart';
import 'package:nw_pad/features/auth/presentation/auth_controller.dart';
import 'package:nw_pad/features/auth/domain/auth_models.dart';

Map<String, Object?> tagJson({
  String id = 'tag-1',
  String uid = '04AB12',
  String name = 'Trolley tag',
  String status = 'ACTIVE',
  bool assigned = false,
}) => {
  'id': id,
  'uid': uid,
  'name': name,
  'status': status,
  'assigned': assigned,
  'asset_type': assigned ? 'TROLLEY' : null,
  'trolley_id': assigned ? 'trolley-1' : null,
};

class Session implements RequestAuthorizer {
  @override
  Future<T> authorize<T>(Future<T> Function(String) operation) =>
      operation('access');
}

class TagsApi implements ResourceApi {
  final calls = <({String path, String method, Map<String, Object?>? body})>[];
  final tags = <Map<String, Object?>>[];
  ApiFailure? saveFailure;
  Completer<Map<String, Object?>>? oldSearch;
  bool failNextPage = false;
  TagsRepository get repository => TagsRepository(
    AuthenticatedApiClient(transport: this, session: Session()),
  );
  @override
  Future<Map<String, Object?>> request(
    String token,
    String path, {
    String method = 'GET',
    Map<String, Object?>? body,
  }) async {
    expect(token, 'access');
    calls.add((path: path, method: method, body: body));
    final uri = Uri.parse(path);
    if (uri.path == 'nfc-tags' && method == 'GET') {
      final query = uri.queryParameters;
      if (query['search'] == 'slow') return oldSearch!.future;
      final page = int.parse(query['page']!);
      if (page > 0 && failNextPage) {
        failNextPage = false;
        throw const ApiFailure(
          ApiFailureKind.network,
          message: 'Page unavailable',
        );
      }
      final size = int.parse(query['size']!);
      final filtered = tags
          .where(
            (tag) =>
                tag['status'] == query['status'] &&
                tag['name'].toString().toLowerCase().contains(
                  (query['search'] ?? '').toLowerCase(),
                ),
          )
          .toList();
      return {
        'items': filtered.skip(page * size).take(size).toList(),
        'page': 0,
        'size': 20,
        'totalElements': filtered.length,
      };
    }
    if (method == 'POST') {
      if (saveFailure != null) throw saveFailure!;
      final tag = tagJson(
        uid: body!['uid'] as String,
        name: body['name'] as String,
      );
      tags.add(tag);
      return tag;
    }
    final id = uri.path.split('/')[1];
    final tag = tags.firstWhere((tag) => tag['id'] == id);
    if (method == 'PUT') {
      if (saveFailure != null) throw saveFailure!;
      tag.addAll(body!);
    }
    if (method == 'DELETE') {
      if (tag['assigned'] == true) {
        throw const ApiFailure(
          ApiFailureKind.request,
          message: 'Unassign the tag before deleting it',
        );
      }
      tag['status'] = 'DELETED';
    }
    if (method == 'PATCH') tag['status'] = body!['status'];
    return Map.of(tag);
  }
}

class TapNfc implements NfcService {
  final result = Completer<ScanResult>();
  bool scanning = false;
  @override
  Future<NfcStatus> availability() async => NfcStatus.enabled;
  @override
  Future<ScanResult> scan({required String readerMessage}) {
    scanning = true;
    return result.future;
  }

  @override
  Future<void> cancel() async {
    scanning = false;
  }
}

class TagWorkspaceApi extends ProductionApiFake {
  Set<String> moduleKeys = {'lots', 'tags'};
  int tagRequests = 0;

  @override
  Future<AuthProfile> profile(String token) async => AuthProfile(
    username: 'creator',
    displayName: 'Creator',
    mustChangePassword: false,
    role: 'STYLE_CONFIGURATOR',
    moduleKeys: Set.unmodifiable(moduleKeys),
  );

  @override
  Future<Map<String, Object?>> request(
    String token,
    String path, {
    String method = 'GET',
    Map<String, Object?>? body,
  }) {
    if (path.startsWith('nfc-tags?')) {
      tagRequests++;
      return Future.value({
        'items': [tagJson()],
        'page': 0,
        'size': 20,
        'totalElements': 1,
      });
    }
    if (path == 'nfc-tags/tag-1' && method == 'GET') {
      return Future.value(tagJson());
    }
    return super.request(token, path, method: method, body: body);
  }
}

void main() {
  testWidgets('tag entry is hidden in both headers without the tags module', (
    tester,
  ) async {
    final api = TagWorkspaceApi()..moduleKeys = {'lots'};
    final auth = AuthController(api: api, store: MemorySessionStore());
    await auth.signIn('creator', 'secret');
    await tester.pumpWidget(
      TestApp(
        home: ProductionWorkspace(
          auth: auth,
          client: AuthenticatedApiClient(transport: api, session: auth),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(auth.canManageTags, isFalse);
    expect(find.byTooltip('Tag management'), findsNothing);
    await tester.tap(find.text('View lots'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Tag management'), findsNothing);
    expect(api.tagRequests, 0);
    await tester.pumpWidget(const SizedBox());
    auth.dispose();
  });

  testWidgets('updated profile grants close tag management and its editor', (
    tester,
  ) async {
    final api = TagWorkspaceApi();
    final auth = AuthController(api: api, store: MemorySessionStore());
    await auth.signIn('creator', 'secret');
    await tester.pumpWidget(
      TestApp(
        home: ProductionWorkspace(
          auth: auth,
          client: AuthenticatedApiClient(transport: api, session: auth),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Tag management'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Edit tag'));
    await tester.pumpAndSettle();
    expect(find.byType(TagEditorSheet), findsOneWidget);
    api.moduleKeys = {'lots'};
    await auth.signIn('creator', 'secret');
    await tester.pumpAndSettle();
    expect(find.byType(TagEditorSheet), findsNothing);
    expect(find.byType(TagManagementPage), findsNothing);
    expect(find.byTooltip('Tag management'), findsNothing);
    expect(find.text('My styles'), findsOneWidget);
    api.moduleKeys = {'lots', 'tags'};
    await auth.signIn('creator', 'secret');
    await tester.pumpAndSettle();
    expect(find.byTooltip('Tag management'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    auth.dispose();
  });
  testWidgets('header access preserves styles and lots navigation', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final api = TagWorkspaceApi();
    final auth = AuthController(api: api, store: MemorySessionStore());
    await auth.signIn('creator', 'secret');
    await tester.pumpWidget(
      TestApp(
        home: ProductionWorkspace(
          auth: auth,
          client: AuthenticatedApiClient(transport: api, session: auth),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Tag management'));
    await tester.pumpAndSettle();
    expect(find.text('Trolley tag'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();
    expect(find.text('My styles'), findsOneWidget);
    await tester.tap(find.text('View lots'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Tag management'));
    await tester.pumpAndSettle();
    expect(find.text('Trolley tag'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();
    expect(find.text('LOT-01'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    auth.dispose();
  });
  test(
    'CRUD uses NW Track request bodies and keeps backend failures',
    () async {
      final api = TagsApi();
      final repository = api.repository;
      final tag = await repository.save(name: ' New tag ', uid: ' 04AB12 ');
      expect(api.calls.last.body, {'name': 'New tag', 'uid': '04AB12'});
      expect(tag.assigned, isFalse);
      await repository.save(id: tag.id, name: 'Renamed', uid: tag.uid);
      expect(api.calls.last.method, 'PUT');
      expect((await repository.get(tag.id)).name, 'Renamed');
      expect((await repository.delete(tag.id)).status, 'DELETED');
      expect((await repository.restore(tag.id)).status, 'ACTIVE');
      expect(api.calls.last.body, {'status': 'ACTIVE'});
      api.saveFailure = const ApiFailure(
        ApiFailureKind.request,
        message: 'Physical UID already registered',
      );
      await expectLater(
        repository.save(name: 'Duplicate', uid: tag.uid),
        throwsA(same(api.saveFailure)),
      );
    },
  );

  test(
    'paging retries the same page and ignores stale search responses',
    () async {
      final api = TagsApi()
        ..tags.addAll(List.generate(3, (i) => tagJson(id: 'tag-$i')));
      final controller = TagsController(api.repository, pageSize: 2);
      addTearDown(controller.dispose);
      await controller.refresh();
      expect(controller.tags.length, 2);
      api.failNextPage = true;
      await controller.loadMore();
      expect(controller.tags.length, 2);
      expect(controller.moreError?.message, 'Page unavailable');
      await controller.loadMore();
      expect(controller.tags.length, 3);
      expect(controller.hasMore, isFalse);
      api.oldSearch = Completer();
      controller.search = 'slow';
      final slow = controller.refresh();
      controller.search = 'Trolley';
      await controller.refresh();
      api.oldSearch!.complete({
        'items': [],
        'page': 0,
        'size': 20,
        'totalElements': 0,
      });
      await slow;
      expect(controller.tags.length, 2);
      controller.setStatus('DELETED');
      await Future<void>.delayed(Duration.zero);
      expect(controller.tags, isEmpty);
    },
  );

  testWidgets(
    'physical UID is captured before naming; backend errors remain in form',
    (tester) async {
      final api = TagsApi();
      final nfc = TapNfc();
      await tester.pumpWidget(
        TestApp(
          home: TagManagementPage(
            repository: api.repository,
            service: nfc,
            onBack: () {},
            onLogout: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Scan a tag to register'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(nfc.scanning, isTrue);
      nfc.result.complete(
        ScanResult(identifier: '04AB12', scannedAt: DateTime.now()),
      );
      await tester.pumpAndSettle();
      expect(find.byType(TagEditorSheet), findsOneWidget);
      expect(find.text('04AB12'), findsOneWidget);
      expect(api.calls.any((call) => call.path.contains('resolve')), isFalse);
      await tester.enterText(find.byType(TextFormField), '  New NFC tag  ');
      api.saveFailure = const ApiFailure(
        ApiFailureKind.request,
        message: 'This physical UID is already registered',
      );
      await tester.ensureVisible(find.widgetWithText(FilledButton, 'Save tag'));
      await tester.tap(find.widgetWithText(FilledButton, 'Save tag'));
      await tester.pumpAndSettle();
      expect(
        find.text('This physical UID is already registered'),
        findsOneWidget,
      );
      expect(find.byType(TagEditorSheet), findsOneWidget);
      api.saveFailure = null;
      await tester.ensureVisible(find.widgetWithText(FilledButton, 'Save tag'));
      await tester.tap(find.widgetWithText(FilledButton, 'Save tag'));
      await tester.pumpAndSettle();
      expect(find.byType(TagEditorSheet), findsNothing);
      expect(find.text('New NFC tag'), findsOneWidget);
      expect(api.tags.single['uid'], '04AB12');
      expect(api.tags.single['name'], 'New NFC tag');
      expect(nfc.scanning, isFalse);
    },
  );

  testWidgets(
    'assigned tag deletion displays the backend rule without removing the card',
    (tester) async {
      final api = TagsApi()..tags.add(tagJson(assigned: true));
      await tester.pumpWidget(
        TestApp(
          home: TagManagementPage(
            repository: api.repository,
            onBack: () {},
            onLogout: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Delete tag'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.widgetWithText(FilledButton, 'Delete tag'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Unassign the tag before deleting it'), findsOneWidget);
      expect(find.text('Trolley tag'), findsOneWidget);
      expect(api.tags.single['status'], 'ACTIVE');
    },
  );
}
