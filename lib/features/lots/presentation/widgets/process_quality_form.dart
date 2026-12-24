import 'package:material_ui/material_ui.dart';
import '../../../../app/app_theme.dart';
import '../../../../l10n/generated/app_localizations.dart';

class ProcessQualityForm extends StatefulWidget {
  const ProcessQualityForm({
    required this.busy,
    required this.onComplete,
    this.quantityUnit,
    super.key,
  });
  final bool busy;
  final String? quantityUnit;
  final Future<bool> Function(Map<String, Object?> body) onComplete;
  @override
  State<ProcessQualityForm> createState() => _ProcessQualityFormState();
}

class _ProcessQualityFormState extends State<ProcessQualityForm> {
  bool _submitted = false;
  num? amount(String text) {
    final value = text.trim();
    if (!(widget.quantityUnit == 'KG'
            ? RegExp(r'^\d+(?:\.\d{1,2})?$')
            : RegExp(r'^\d+$'))
        .hasMatch(value)) {
      return null;
    }
    return num.tryParse(value);
  }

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
                  keyboardType: TextInputType.numberWithOptions(
                    decimal: widget.quantityUnit == 'KG',
                  ),
                  decoration: InputDecoration(
                    labelText: labels.passedQuantity,
                    helperText: widget.quantityUnit == 'KG'
                        ? 'kg · up to two decimals'
                        : widget.quantityUnit == 'PIECES'
                        ? 'pieces · whole numbers'
                        : 'Unit not recorded · whole quantities',
                    errorText: _submitted && amount(passed.text) == null
                        ? 'Enter a valid quantity'
                        : null,
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: rejected,
                  enabled: !widget.busy,
                  keyboardType: TextInputType.numberWithOptions(
                    decimal: widget.quantityUnit == 'KG',
                  ),
                  decoration: InputDecoration(
                    labelText: labels.rejectedQuantity,
                    helperText: widget.quantityUnit == 'KG'
                        ? 'kg · up to two decimals'
                        : widget.quantityUnit == 'PIECES'
                        ? 'pieces · whole numbers'
                        : 'Unit not recorded · whole quantities',
                    errorText: _submitted && amount(rejected.text) == null
                        ? 'Enter a valid quantity'
                        : null,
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
              : () {
                  setState(() => _submitted = true);
                  final good = amount(passed.text), bad = amount(rejected.text);
                  if (good == null || bad == null) return;
                  widget.onComplete({
                    'passedQuantity': good,
                    'rejectedQuantity': bad,
                    'remarks': remarks.text.trim(),
                  });
                },
          icon: const Icon(Icons.check_circle_outline),
          label: Text(labels.completeProcess),
        ),
      ],
    );
  }
}
