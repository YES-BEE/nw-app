import 'dart:async';
import 'package:flutter/material.dart';
import '../../../app/app_theme.dart' show AppColors;
import '../../auth/presentation/auth_controller.dart';

class LotsPage extends StatefulWidget {
  const LotsPage({required this.auth, super.key});
  final AuthController auth;
  @override
  State<LotsPage> createState() => _LotsPageState();
}

class _LotsPageState extends State<LotsPage> {
  List<Map<String, Object?>> _lots = [];
  bool _busy = true;
  String? _error;
  String? _message;
  List<Map<String, Object?>> _styles = [];
  Map<String, Object?>? _selectedStyle;
  DialogRoute<String>? _dialog;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void dispose() {
    final dialog = _dialog;
    if (dialog != null && dialog.isActive) {
      scheduleMicrotask(() {
        if (dialog.isActive) dialog.navigator?.removeRoute(dialog);
      });
    }
    super.dispose();
  }

  Future<List<Map<String, Object?>>> _all(String path) async {
    final result = <Map<String, Object?>>[];
    for (var page = 0; ; page++) {
      final response = await widget.auth.lotRequest(
        '$path?page=$page&size=100',
      );
      final items = (response['items'] as List)
          .map((item) => Map<String, Object?>.from(item as Map))
          .toList();
      result.addAll(items);
      if (result.length >= (response['totalElements'] as num) ||
          items.isEmpty) {
        return result;
      }
    }
  }

  Future<void> _load() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final style = _selectedStyle;
      final items = await _all(
        style == null ? 'styles' : 'styles/${style['id']}/lots',
      );
      if (mounted) {
        setState(() {
          if (style == null) {
            _styles = items;
          } else {
            _lots = items;
          }
        });
      }
    } on Exception {
      if (mounted) {
        setState(
          () => _error =
              'Unable to load ${_selectedStyle == null ? 'styles' : 'lots'}. Please retry.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _link(Map<String, Object?> lot) async {
    setState(() {
      _busy = true;
      _error = null;
      _message = null;
    });
    try {
      final trolleys = await _all('trolleys/available');
      if (!mounted) return;
      if (trolleys.isEmpty) {
        setState(() => _message = 'No trolleys are currently available.');
        return;
      }
      final dialog = DialogRoute<String>(
        context: context,
        builder: (context) => SimpleDialog(
          title: Text('Link ${lot['lot_number']} to trolley'),
          children: [
            for (final trolley in trolleys)
              SimpleDialogOption(
                onPressed: () =>
                    Navigator.pop(context, trolley['id'] as String),
                child: Text(trolley['code'] as String),
              ),
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
          ],
        ),
      );
      _dialog = dialog;
      final selected = await Navigator.of(context).push(dialog);
      _dialog = null;
      if (selected == null || !mounted) return;
      await widget.auth.lotRequest(
        'lots/${lot['id']}/trolley',
        method: 'PUT',
        body: {'trolleyId': selected},
      );
      if (!mounted) return;
      setState(() => _message = 'Trolley linked successfully.');
      await _load();
    } on Exception {
      if (mounted) {
        setState(
          () => _error =
              'Unable to link trolley. Refresh the list and retry; the lot or trolley may have changed.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _selectStyle(Map<String, Object?>? style) {
    setState(() {
      _selectedStyle = style;
      _lots = [];
      _message = null;
    });
    unawaited(_load());
  }

  @override
  Widget build(BuildContext context) => Theme(
    data: ThemeData(
      useMaterial3: true,
      fontFamily: 'Inter',
      colorScheme: const ColorScheme.light(
        primary: AppColors.primary,
        onPrimary: AppColors.paper,
        surface: AppColors.paper,
        onSurface: AppColors.textPrimary,
        onSurfaceVariant: AppColors.textSecondary,
        outline: AppColors.inputBorder,
      ),
      scaffoldBackgroundColor: AppColors.background,
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.background,
        foregroundColor: AppColors.paper,
      ),
    ),
    child: Builder(
      builder: (context) => Scaffold(
        appBar: AppBar(
          leading: _selectedStyle == null
              ? null
              : IconButton(
                  tooltip: 'Back to styles',
                  icon: const Icon(Icons.arrow_back),
                  onPressed: _busy ? null : () => _selectStyle(null),
                ),
          title: Text(
            _selectedStyle == null
                ? 'My styles'
                : '${_selectedStyle!['style_number']} lots',
          ),
          actions: [
            IconButton(
              tooltip: 'Change password',
              icon: const Icon(Icons.lock_reset),
              onPressed: _busy ? null : widget.auth.openPasswordChange,
            ),
            IconButton(
              tooltip: 'Log out',
              icon: const Icon(Icons.logout),
              onPressed: () => unawaited(widget.auth.logout()),
            ),
          ],
        ),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      _selectedStyle == null
                          ? '${_styles.length} styles - select a style to view its lots'
                          : 'Lots for ${_selectedStyle!['style_number']}',
                      style: const TextStyle(color: AppColors.paper),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Refresh',
                    color: AppColors.paper,
                    onPressed: _busy ? null : _load,
                    icon: const Icon(Icons.refresh),
                  ),
                ],
              ),
            ),
            if (_busy) const LinearProgressIndicator(),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  _error!,
                  style: const TextStyle(color: AppColors.paper),
                ),
              ),
            if (_message != null)
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  _message!,
                  style: const TextStyle(color: AppColors.paper),
                ),
              ),
            if (!_busy &&
                _error == null &&
                (_selectedStyle == null ? _styles.isEmpty : _lots.isEmpty))
              Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  _selectedStyle == null
                      ? 'No styles available.'
                      : 'No lots available for this style.',
                  style: const TextStyle(color: AppColors.paper),
                ),
              ),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                itemCount: _selectedStyle == null
                    ? _styles.length
                    : _lots.length,
                itemBuilder: (context, index) {
                  if (_selectedStyle == null) {
                    final style = _styles[index];
                    final description =
                        style['description']?.toString().trim() ?? '';
                    final status = (style['status']?.toString() ?? '')
                        .split('_')
                        .map(
                          (word) => word.isEmpty
                              ? ''
                              : '${word[0]}${word.substring(1).toLowerCase()}',
                        )
                        .join(' ');
                    return Card(
                      color: AppColors.cardSurface,
                      surfaceTintColor: Colors.transparent,
                      margin: const EdgeInsets.only(bottom: 24),
                      clipBehavior: Clip.antiAlias,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(6),
                        side: const BorderSide(
                          color: Color(0xFF3869AA),
                          width: 1.2,
                        ),
                      ),
                      child: InkWell(
                        onTap: _busy ? null : () => _selectStyle(style),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'STYLE',
                                style: Theme.of(context).textTheme.labelSmall
                                    ?.copyWith(color: const Color(0xFF65718A)),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${style['style_number']}',
                                style: Theme.of(context).textTheme.titleLarge
                                    ?.copyWith(
                                      fontWeight: FontWeight.bold,
                                      color: AppColors.textPrimary,
                                    ),
                              ),
                              if (description.isNotEmpty) ...[
                                const SizedBox(height: 4),
                                Text(
                                  description,
                                  style: Theme.of(context).textTheme.bodyLarge
                                      ?.copyWith(
                                        color: const Color(0xFF65718A),
                                      ),
                                ),
                              ],
                              const SizedBox(height: 4),
                              Wrap(
                                spacing: 16,
                                runSpacing: 8,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  if (status.isNotEmpty)
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 6,
                                      ),
                                      decoration: BoxDecoration(
                                        color:
                                            style['status'] == 'IN_PRODUCTION'
                                            ? const Color(0xFFE8F5E9)
                                            : const Color(0xFFDCEAFF),
                                        borderRadius: BorderRadius.circular(
                                          999,
                                        ),
                                        border: Border.all(
                                          color:
                                              style['status'] == 'IN_PRODUCTION'
                                              ? const Color(0xFF43A047)
                                              : const Color(0xFF8BB9FF),
                                        ),
                                      ),
                                      child: Text(
                                        status,
                                        style: TextStyle(
                                          color:
                                              style['status'] == 'IN_PRODUCTION'
                                              ? const Color(0xFF256D32)
                                              : const Color(0xFF123F7A),
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  if (style['lot_count'] != null)
                                    Text(
                                      'Planned lots: ${style['lot_count']}',
                                      style: const TextStyle(
                                        color: Color(0xFF65718A),
                                      ),
                                    ),
                                  TextButton.icon(
                                    style: TextButton.styleFrom(
                                      foregroundColor: const Color(0xFF0957F7),
                                    ),
                                    onPressed: _busy
                                        ? null
                                        : () => _selectStyle(style),
                                    icon: const Icon(Icons.arrow_forward),
                                    label: const Text('View lots'),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }
                  final lot = _lots[index];
                  final linked = lot['trolley_id'] != null;
                  final eligible =
                      !linked &&
                      {
                        'READY',
                        'AT_STATION',
                        'READY_FOR_DISPATCH',
                      }.contains(lot['status']);
                  return Card(
                    color: eligible ? AppColors.paper : AppColors.cardSurface,
                    surfaceTintColor: Colors.transparent,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(6),
                      side: BorderSide(
                        color: eligible
                            ? AppColors.primary
                            : const Color(0xFF8BA9D1),
                        width: eligible ? 2 : 1,
                      ),
                    ),
                    margin: const EdgeInsets.only(bottom: 24),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: 12,
                            runSpacing: 8,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                '${lot['lot_number']}',
                                style: const TextStyle(
                                  color: AppColors.textPrimary,
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              if (eligible)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFE8F5E9),
                                    border: Border.all(
                                      color: const Color(0xFF43A047),
                                    ),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: const Text(
                                    'Available',
                                    style: TextStyle(
                                      color: Color(0xFF256D32),
                                      fontWeight: FontWeight.w600,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            '${lot['status']}${linked ? ' - Trolley: ${lot['trolley_code']}' : ''}',
                            style: const TextStyle(
                              color: AppColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 12),
                          if (eligible)
                            FilledButton.icon(
                              onPressed: _busy ? null : () => _link(lot),
                              icon: const Icon(Icons.add_link),
                              label: const Text('Link trolley'),
                            )
                          else
                            Text(
                              linked ? 'Linked' : 'Not available for linking',
                              style: const TextStyle(
                                color: AppColors.textSecondary,
                              ),
                            ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
