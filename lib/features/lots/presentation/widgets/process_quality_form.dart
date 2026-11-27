import 'package:material_ui/material_ui.dart';
import '../../../../app/app_theme.dart';
import '../../../../l10n/generated/app_localizations.dart';

class ProcessQualityForm extends StatefulWidget {
  const ProcessQualityForm({
    required this.busy,
    required this.onComplete,
    super.key,
  });
  final bool busy;
  final Future<bool> Function(Map<String, Object?> body) onComplete;
  @override
  State<ProcessQualityForm> createState() => _ProcessQualityFormState();
}

class _ProcessQualityFormState extends State<ProcessQualityForm> {
  final passed = TextEditingController();
  final rejected = TextEditingController();
  final remarks = TextEditingController();
  @override
  void dispose() {
    passed.dispose();
    rejected.dispose();
    remarks.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final labels = AppLocalizations.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Flexible(
          child: SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: passed,
                  enabled: !widget.busy,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(labelText: labels.passedQuantity),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: rejected,
                  enabled: !widget.busy,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: labels.rejectedQuantity,
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: remarks,
                  enabled: !widget.busy,
                  decoration: InputDecoration(labelText: labels.qualityRemarks),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        FilledButton.icon(
          style: AppTheme.dispatchButtonStyle,
          onPressed: widget.busy
              ? null
              : () => widget.onComplete({
                  'passedQuantity': int.tryParse(passed.text.trim()),
                  'rejectedQuantity': int.tryParse(rejected.text.trim()),
                  'remarks': remarks.text.trim(),
                }),
          icon: const Icon(Icons.check_circle_outline),
          label: Text(labels.completeProcess),
        ),
      ],
    );
  }
}
