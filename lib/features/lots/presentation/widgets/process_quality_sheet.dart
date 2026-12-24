import 'package:material_ui/material_ui.dart';
import '../../../../app/app_theme.dart';
import '../../../../l10n/generated/app_localizations.dart';
import 'process_quality_form.dart';

class ProcessQualitySheet extends StatefulWidget {
  const ProcessQualitySheet({
    required this.onComplete,
    required this.errorMessage,
    this.quantityUnit,
    super.key,
  });
  final Future<bool> Function(Map<String, Object?>) onComplete;
  final String? Function() errorMessage;
  final String? quantityUnit;
  @override
  State<ProcessQualitySheet> createState() => _ProcessQualitySheetState();
}

class _ProcessQualitySheetState extends State<ProcessQualitySheet> {
  bool _busy = false;
  String? _error;
  Future<bool> _complete(Map<String, Object?> body) async {
    if (_busy) return false;
    setState(() {
      _busy = true;
      _error = null;
    });
    final success = await widget.onComplete(body);
    if (!mounted) return success;
    if (success) {
      Navigator.pop(context, true);
    } else {
      setState(() {
        _busy = false;
        _error = widget.errorMessage();
      });
    }
    return success;
  }

  @override
  Widget build(BuildContext context) {
    final labels = AppLocalizations.of(context);
    final base = Theme.of(context);
    const border = OutlineInputBorder(
      borderRadius: AppTheme.radius,
      borderSide: BorderSide(color: AppColors.styleCardBorder),
    );
    final theme = base.copyWith(
      textTheme: base.textTheme.apply(
        bodyColor: AppColors.paper,
        displayColor: AppColors.paper,
      ),
      colorScheme: base.colorScheme.copyWith(
        primary: AppColors.styleCardAccent,
        surface: AppColors.background,
        onSurface: AppColors.paper,
        onSurfaceVariant: AppColors.styleCardLabel,
        error: const Color(0xFFFFB4AB),
      ),
      inputDecorationTheme: base.inputDecorationTheme.copyWith(
        filled: true,
        fillColor: AppColors.secondaryActionBackground,
        labelStyle: const TextStyle(color: AppColors.styleCardLabel),
        floatingLabelStyle: const TextStyle(color: AppColors.styleCardAccent),
        border: border,
        enabledBorder: border,
        disabledBorder: border,
        focusedBorder: const OutlineInputBorder(
          borderRadius: AppTheme.radius,
          borderSide: BorderSide(color: AppColors.styleCardAccent, width: 1.5),
        ),
      ),
    );
    return Theme(
      data: theme,
      child: PopScope(
        canPop: !_busy,
        child: Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          labels.completeProcess,
                          style: theme.textTheme.titleLarge,
                        ),
                      ),
                      IconButton(
                        onPressed: _busy ? null : () => Navigator.pop(context),
                        tooltip: labels.tagClose,
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  if (_error != null) ...[
                    Text(
                      _error!,
                      style: TextStyle(color: theme.colorScheme.error),
                    ),
                    const SizedBox(height: 12),
                  ],
                  Flexible(
                    child: ProcessQualityForm(
                      quantityUnit: widget.quantityUnit,
                      busy: _busy,
                      onComplete: _complete,
                    ),
                  ),
                  if (_busy)
                    const Padding(
                      padding: EdgeInsets.only(top: 12),
                      child: LinearProgressIndicator(
                        color: AppColors.dispatchBackground,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
