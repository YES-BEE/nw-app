import 'package:material_ui/material_ui.dart';
import '../../../app/app_theme.dart';
import '../../../core/network/api_failure.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../data/tags_repository.dart';
import '../domain/managed_tag.dart';

class TagEditorSheet extends StatefulWidget {
  const TagEditorSheet({
    required this.repository,
    required this.uid,
    required this.onScan,
    this.initial,
    super.key,
  });
  final TagsRepository repository;
  final String uid;
  final ManagedTag? initial;
  final Future<String?> Function() onScan;

  @override
  State<TagEditorSheet> createState() => _TagEditorSheetState();
}

class _TagEditorSheetState extends State<TagEditorSheet> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _name;
  late String _uid;
  bool _busy = false;
  ApiFailure? _error;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.initial?.name ?? '');
    _uid = widget.uid;
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final tag = await widget.repository.save(
        id: widget.initial?.id,
        name: _name.text,
        uid: _uid,
      );
      if (mounted) Navigator.pop(context, tag);
    } on Exception catch (error) {
      if (mounted) {
        setState(
          () => _error = error is ApiFailure
              ? error
              : const ApiFailure(ApiFailureKind.invalidResponse),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _scan() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final uid = await widget.onScan();
      if (mounted && uid != null) {
        setState(() {
          _uid = uid;
          _error = null;
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final labels = AppLocalizations.of(context);
    final base = Theme.of(context);
    final textTheme = base.textTheme.apply(
      bodyColor: AppColors.paper,
      displayColor: AppColors.paper,
    );
    const border = OutlineInputBorder(
      borderRadius: AppTheme.radius,
      borderSide: BorderSide(color: AppColors.styleCardBorder),
    );
    final theme = base.copyWith(
      textTheme: textTheme,
      colorScheme: base.colorScheme.copyWith(
        primary: AppColors.styleCardAccent,
        surface: AppColors.background,
        onSurface: AppColors.paper,
        onSurfaceVariant: AppColors.styleCardLabel,
        error: const Color(0xFFFFB4AB),
      ),
      inputDecorationTheme: base.inputDecorationTheme.copyWith(
        fillColor: AppColors.secondaryActionBackground,
        labelStyle: const TextStyle(color: AppColors.styleCardLabel),
        floatingLabelStyle: const TextStyle(color: AppColors.styleCardAccent),
        hintStyle: const TextStyle(color: AppColors.styleCardLabel),
        counterStyle: textTheme.bodySmall?.copyWith(
          color: AppColors.styleCardLabel,
        ),
        border: border,
        enabledBorder: border,
        disabledBorder: border,
        focusedBorder: const OutlineInputBorder(
          borderRadius: AppTheme.radius,
          borderSide: BorderSide(color: AppColors.styleCardAccent, width: 1.5),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: base.textButtonTheme.style?.copyWith(
          foregroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.disabled)
                ? AppColors.styleCardLabel
                : AppColors.styleCardAccent,
          ),
        ),
      ),
    );
    return Theme(
      data: theme,
      child: PopScope(
        canPop: !_busy,
        child: SafeArea(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              20,
              8,
              20,
              20 + MediaQuery.viewInsetsOf(context).bottom,
            ),
            child: Form(
              key: _form,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    widget.initial == null ? labels.saveTag : labels.editTag,
                    style: theme.textTheme.titleLarge,
                  ),
                  const SizedBox(height: 20),
                  if (_error case final error?) ...[
                    Text(
                      error.message ?? labels.tagRequestFailed,
                      style: TextStyle(color: theme.colorScheme.error),
                    ),
                    const SizedBox(height: 16),
                  ],
                  TextFormField(
                    controller: _name,
                    autofocus: true,
                    enabled: !_busy,
                    style: theme.textTheme.bodyLarge,
                    cursorColor: AppColors.styleCardAccent,
                    maxLength: 150,
                    textCapitalization: TextCapitalization.words,
                    decoration: InputDecoration(
                      labelText: labels.tagName,
                      errorText: _error?.fieldErrors['name'],
                    ),
                    validator: (value) => value == null || value.trim().isEmpty
                        ? labels.tagNameRequired
                        : null,
                  ),
                  const SizedBox(height: 8),
                  InputDecorator(
                    decoration: InputDecoration(
                      labelText: labels.tagUid,
                      floatingLabelBehavior: FloatingLabelBehavior.always,
                      errorText: _error?.fieldErrors['uid'],
                    ),
                    child: SelectableText(
                      _uid,
                      style: theme.textTheme.bodyLarge,
                    ),
                  ),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: _busy ? null : _scan,
                      icon: const Icon(Icons.nfc),
                      label: Text(labels.tagScanAgain),
                    ),
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: _busy ? null : _save,
                    style: AppTheme.navyButtonStyle,
                    icon: _busy
                        ? const SizedBox.square(
                            dimension: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppColors.styleCardAccent,
                            ),
                          )
                        : const Icon(Icons.check),
                    label: Text(labels.saveTag),
                  ),
                  TextButton(
                    onPressed: _busy ? null : () => Navigator.pop(context),
                    child: Text(labels.tagCancel),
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
