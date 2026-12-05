import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import '../test/core/models_test.dart' as models;
import '../test/features/lots/lot_receiving_repository_test.dart' as receiving;
import '../test/features/lots/storage_retrieval_repository_test.dart'
    as retrieval;
import '../test/features/lots/storage_workflow_test.dart' as workflow;

/// Runs the same BDD contracts and widget scenarios on a native test device.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  group('Storage location models', models.main);
  group('Storage receiving contract', receiving.main);
  group('Storage retrieval contract', retrieval.main);
  group('Storage operator workflow', workflow.main);
}
