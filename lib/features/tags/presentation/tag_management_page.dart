import 'dart:async';
import 'package:material_ui/material_ui.dart';
import '../../../app/app_theme.dart';
import '../../../app/widgets/app_feedback.dart';
import '../../../app/widgets/infinite_scroll_view.dart';
import '../../../app/widgets/listing_widgets.dart';
import '../../../app/widgets/workspace_scaffold.dart';
import '../../../core/network/api_failure.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../nfc/domain/nfc_service.dart';
import '../../nfc/presentation/nfc_sheet_route.dart';
import '../../nfc/presentation/scan_sheet.dart';
import '../data/tags_repository.dart';
import '../domain/managed_tag.dart';
import 'tag_editor_sheet.dart';
import 'tags_controller.dart';

class TagManagementPage extends StatefulWidget {
  const TagManagementPage({
    required this.repository,
    required this.onBack,
    required this.onLogout,
    this.service,
    this.pageSize = 10,
    super.key,
  });
  final TagsRepository repository;
  final NfcService? service;
  final VoidCallback onBack;
  final VoidCallback onLogout;
  final int pageSize;
  @override
  State<TagManagementPage> createState() => _TagManagementPageState();
}

class _TagManagementPageState extends State<TagManagementPage> {
  late final TagsController _controller;
  final _search = TextEditingController();
  final _routes = <ModalRoute<dynamic>>[];
  bool _acting = false;

  @override
  void initState() {
    super.initState();
    _controller = TagsController(widget.repository, pageSize: widget.pageSize);
    unawaited(_controller.refresh());
  }

  Future<T?> _push<T>(ModalRoute<T> route) async {
    _routes.add(route);
    try {
      final value = await Navigator.of(context).push(route);
      await route.completed;
      return value;
    } finally {
      _routes.remove(route);
    }
  }

  Future<String?> _scan() async {
    final service = widget.service;
    if (service == null || !mounted) return null;
    FocusScope.of(context).unfocus();
    return _push(
      nfcSheetRoute<String>(
        builder: (sheetContext) => Theme(
          data: AppTheme.standard,
          child: ScanSheet(
            service: service,
            autoStart: true,
            title: AppLocalizations.of(context).scanTagToRegister,
            processResult: (scan) async {
              // Unregistered UIDs cannot use /nfc/resolve; registration is the next step.
              if (sheetContext.mounted) {
                Navigator.pop(sheetContext, scan.identifier);
              }
              return '';
            },
          ),
        ),
      ),
    );
  }

  Future<void> _run(Future<void> Function() operation) async {
    if (_acting) return;
    setState(() => _acting = true);
    try {
      await operation();
    } on Exception catch (error) {
      if (mounted) {
        showAppFeedback(
          context,
          error is ApiFailure && error.message != null
              ? error.message!
              : AppLocalizations.of(context).tagRequestFailed,
          isError: true,
        );
      }
    } finally {
      if (mounted) setState(() => _acting = false);
    }
  }

  Future<void> _edit([ManagedTag? selected]) => _run(() async {
    final tag = selected == null
        ? null
        : await widget.repository.get(selected.id);
    if (!mounted) return;
    final uid = tag?.uid ?? await _scan();
    if (!mounted || uid == null) return;
    final result = await _push(
      ModalBottomSheetRoute<ManagedTag>(
        isScrollControlled: true,
        useSafeArea: true,
        showDragHandle: true,
        isDismissible: false,
        enableDrag: false,
        backgroundColor: AppColors.background,
        builder: (_) => Theme(
          data: AppTheme.standard,
          child: TagEditorSheet(
            repository: widget.repository,
            uid: uid,
            initial: tag,
            onScan: widget.service == null ? () async => null : _scan,
          ),
        ),
      ),
    );
    if (mounted && result != null) {
      showAppFeedback(context, AppLocalizations.of(context).tagSaved);
      await _controller.refresh();
    }
  });

  Future<void> _delete(ManagedTag tag) => _run(() async {
    final labels = AppLocalizations.of(context);
    final confirmed = await _push(
      DialogRoute<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          content: Text(labels.deleteTagDescription),
          actions: [
            OutlinedButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(48, 48),
                foregroundColor: AppColors.secondaryActionBackground,
                side: const BorderSide(
                  color: AppColors.secondaryActionBackground,
                ),
              ),
              child: Text(labels.tagCancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              style: AppTheme.navyButtonStyle.copyWith(
                minimumSize: const WidgetStatePropertyAll(Size(48, 48)),
              ),
              child: Text(labels.deleteTag),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true || !mounted) return;
    await widget.repository.delete(tag.id);
    if (!mounted) return;
    showAppFeedback(context, labels.tagRemoved);
    await _controller.refresh();
  });

  Future<void> _restore(ManagedTag tag) => _run(() async {
    await widget.repository.restore(tag.id);
    if (!mounted) return;
    showAppFeedback(context, AppLocalizations.of(context).tagRestored);
    await _controller.refresh();
  });

  @override
  void dispose() {
    for (final route in _routes.reversed.toList()) {
      scheduleMicrotask(() {
        if (route.isActive) route.navigator?.removeRoute(route);
      });
    }
    _controller.dispose();
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _controller,
    builder: (context, _) {
      final state = _controller;
      final labels = AppLocalizations.of(context);
      return WorkspaceScaffold(
        onLogout: widget.onLogout,
        onBack: widget.onBack,
        body: InfiniteScrollView(
          showScrollToTop: true,
          canLoadMore:
              !_acting &&
              !state.busy &&
              !state.loadingMore &&
              state.error == null &&
              state.moreError == null &&
              state.hasMore,
          onLoadMore: state.loadMore,
          slivers: [
            SliverToBoxAdapter(
              child: Column(
                children: [
                  ListingHeader(
                    title: labels.tagManagement,
                    description: labels.tagManagementDescription,
                    onRefresh: state.busy || _acting ? null : state.refresh,
                    refreshing: state.busy && state.tags.isNotEmpty,
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    child: SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        style: AppTheme.navyButtonStyle,
                        onPressed: _acting || widget.service == null
                            ? null
                            : () => _edit(),
                        icon: const Icon(Icons.nfc),
                        label: Text(labels.scanTagToRegister),
                      ),
                    ),
                  ),
                  ListingSearchField(
                    controller: _search,
                    hint: labels.searchTags,
                    loadingLabel: labels.loadingTags,
                    searching: state.busy,
                    onChanged: state.searchTags,
                  ),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: Wrap(
                      spacing: 12,
                      children: [
                        for (final status in ['ACTIVE', 'DELETED'])
                          ChoiceChip(
                            label: Text(
                              status == 'ACTIVE'
                                  ? labels.tagActive
                                  : labels.tagDeleted,
                            ),
                            selected: state.status == status,
                            onSelected: _acting
                                ? null
                                : (_) => state.setStatus(status),
                            backgroundColor:
                                AppColors.secondaryActionBackground,
                            selectedColor: AppColors.styleCardBorder,
                            labelStyle: const TextStyle(color: AppColors.paper),
                            checkmarkColor: AppColors.paper,
                          ),
                      ],
                    ),
                  ),
                  if (state.error case final error?) ...[
                    ListingMessage(
                      error.message ?? labels.tagRequestFailed,
                      isError: true,
                    ),
                    TextButton(
                      onPressed: state.busy ? null : state.refresh,
                      child: Text(labels.retry),
                    ),
                  ],
                  if (!state.busy && state.error == null && state.tags.isEmpty)
                    ListingMessage(labels.noTags),
                ],
              ),
            ),
            if (state.busy && state.tags.isEmpty)
              InitialListLoader(label: labels.loadingTags),
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              sliver: SliverList.builder(
                itemCount: state.tags.length,
                itemBuilder: (context, index) {
                  final tag = state.tags[index];
                  return Card(
                    color: AppColors.cardSurface,
                    surfaceTintColor: Colors.transparent,
                    elevation: 0,
                    shape: const RoundedRectangleBorder(
                      borderRadius: AppTheme.radius,
                    ),
                    margin: const EdgeInsets.only(bottom: AppTheme.listItemGap),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                width: 44,
                                height: 44,
                                decoration: BoxDecoration(
                                  color: AppColors.styleIconSurface,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Icon(
                                  _tagAssetIcon(tag.assetType),
                                  size: 27,
                                  color: AppColors.styleIcon,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      tag.name,
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleMedium
                                          ?.copyWith(
                                            color: AppColors.textPrimary,
                                            fontWeight: FontWeight.w700,
                                            height: 1.25,
                                          ),
                                    ),
                                    const SizedBox(height: 6),
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 6,
                                      crossAxisAlignment:
                                          WrapCrossAlignment.center,
                                      children: [
                                        _TagStatusBadge(
                                          label: tag.status == 'ACTIVE'
                                              ? labels.tagActive
                                              : labels.tagDeleted,
                                          active: tag.status == 'ACTIVE',
                                        ),
                                        Text(
                                          tag.assigned
                                              ? labels.tagAssigned
                                              : labels.tagUnassigned,
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodySmall
                                              ?.copyWith(
                                                color: AppColors.textSecondary,
                                              ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 4),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: tag.status == 'ACTIVE'
                                    ? [
                                        IconButton(
                                          tooltip: labels.editTag,
                                          onPressed: _acting
                                              ? null
                                              : () => _edit(tag),
                                          color: AppColors
                                              .secondaryActionBackground,
                                          icon: const Icon(
                                            Icons.edit_outlined,
                                            size: 20,
                                          ),
                                        ),
                                        IconButton(
                                          tooltip: labels.deleteTag,
                                          onPressed: _acting
                                              ? null
                                              : () => _delete(tag),
                                          color: Theme.of(
                                            context,
                                          ).colorScheme.error,
                                          icon: const Icon(
                                            Icons.delete_outline,
                                            size: 20,
                                          ),
                                        ),
                                      ]
                                    : [
                                        IconButton(
                                          tooltip: labels.restoreTag,
                                          onPressed: _acting
                                              ? null
                                              : () => _restore(tag),
                                          color: AppColors
                                              .secondaryActionBackground,
                                          icon: const Icon(
                                            Icons.restore,
                                            size: 20,
                                          ),
                                        ),
                                      ],
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Text(
                            labels.tagUid,
                            style: Theme.of(context).textTheme.labelMedium
                                ?.copyWith(color: AppColors.textSecondary),
                          ),
                          const SizedBox(height: 2),
                          SelectableText(
                            tag.uid,
                            style: Theme.of(context).textTheme.bodyMedium
                                ?.copyWith(
                                  color: AppColors.textPrimary,
                                  fontWeight: FontWeight.w600,
                                ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            '${labels.tagAssetType}: ${tag.assetType?.replaceAll('_', ' ') ?? labels.tagNotAssigned}',
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(color: AppColors.textSecondary),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            SliverToBoxAdapter(
              child: ListingPaginationFooter(
                loading: state.loadingMore,
                error: state.moreError == null
                    ? null
                    : state.moreError!.message ?? labels.tagRequestFailed,
                onRetry: _acting ? null : state.loadMore,
              ),
            ),
          ],
        ),
      );
    },
  );
}

IconData _tagAssetIcon(String? assetType) =>
    switch (assetType?.trim().toUpperCase()) {
      'TROLLEY' => Icons.shopping_cart_outlined,
      'STATION' => Icons.factory_outlined,
      'PROCESS' => Icons.account_tree_outlined,
      'MACHINE' => Icons.precision_manufacturing_outlined,
      'STORAGE_AREA' => Icons.warehouse_outlined,
      'STORAGE_UNIT' => Icons.inventory_2_outlined,
      _ => Icons.nfc,
    };

class _TagStatusBadge extends StatelessWidget {
  const _TagStatusBadge({required this.label, required this.active});
  final String label;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final color = active
        ? AppColors.dispatchBackground
        : Theme.of(context).colorScheme.error;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 5,
            height: 5,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 4),
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: color,
              fontWeight: FontWeight.w600,
              height: 1.3,
            ),
          ),
        ],
      ),
    );
  }
}
