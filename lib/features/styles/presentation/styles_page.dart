import '../../../core/data/quantity.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../domain/production_style.dart';

import 'package:material_ui/material_ui.dart';

import '../../../app/app_theme.dart';
import '../../../app/formatters/status_label.dart';
import '../../../app/widgets/listing_widgets.dart';
import '../../../app/widgets/infinite_scroll_view.dart';

import '../../../app/widgets/workspace_scaffold.dart';
import 'styles_controller.dart';
import 'widgets/style_overview_card.dart';

class StylesPage extends StatefulWidget {
  const StylesPage({
    required this.controller,
    required this.onViewLots,
    required this.onLogout,
    this.headerActions = const [],
    this.active = true,
    super.key,
  });
  final StylesController controller;
  final ValueChanged<ProductionStyle> onViewLots;
  final VoidCallback onLogout;
  final List<Widget> headerActions;
  final bool active;

  @override
  State<StylesPage> createState() => _StylesPageState();
}

class _StylesPageState extends State<StylesPage> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.controller,
    builder: (context, _) {
      final state = widget.controller;
      final styles = state.styles;
      return WorkspaceScaffold(
        onLogout: widget.onLogout,
        headerActions: widget.headerActions,
        body: InfiniteScrollView(
          key: const PageStorageKey('styles'),
          active: widget.active,
          showScrollToTop: true,
          canLoadMore:
              state.hasMore &&
              !state.busy &&
              state.error == null &&
              state.loadMoreError == null,
          onLoadMore: state.loadMore,
          slivers: [
            SliverToBoxAdapter(
              child: Column(
                children: [
                  ListingHeader(
                    title: AppLocalizations.of(context).myStyles,
                    description: AppLocalizations.of(context).stylesDescription,
                    onRefresh: state.busy ? null : state.refresh,
                    refreshing: state.loading == StylesLoading.refresh,
                  ),
                  ListingSearchField(
                    controller: _search,
                    hint: AppLocalizations.of(context).searchStyles,
                    loadingLabel: AppLocalizations.of(context).searchingStyles,
                    onChanged: state.searchStyles,
                    searching: state.loading == StylesLoading.search,
                  ),
                  if (state.error != null)
                    ListingMessage(
                      AppLocalizations.of(context).loadStylesFailed,
                      isError: true,
                    ),
                  if (!state.busy && state.error == null && styles.isEmpty)
                    ListingMessage(
                      state.search.isEmpty
                          ? AppLocalizations.of(context).noStyles
                          : AppLocalizations.of(context).noStylesMatch,
                    ),
                ],
              ),
            ),
            if (state.loading == StylesLoading.initial)
              InitialListLoader(
                label: AppLocalizations.of(context).loadingStyles,
              ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppTheme.listHorizontalPadding,
              ),
              sliver: SliverList.builder(
                itemCount: styles.length,
                itemBuilder: (context, index) {
                  final style = styles[index];
                  return StyleOverviewCard(
                    title: style.number,
                    releasedAt: style.releasedAt,
                    hasReleaseDate: style.hasReleaseDate,
                    lotCount: style.lotCount?.toString() ?? '—',
                    totalQuantity: style.totalQuantity == null
                        ? '—'
                        : quantityLabel(
                            style.totalQuantity,
                            style.quantityUnit,
                          ),
                    status: statusLabel(
                      style.status,
                      AppLocalizations.of(context),
                    ),
                    statusColor:
                        {
                          'IN_PRODUCTION',
                          'READY',
                          'COMPLETED',
                        }.contains(style.status)
                        ? const Color(0xFF256D32)
                        : AppColors.primary,
                    onTap: state.busy ? null : () => widget.onViewLots(style),
                  );
                },
              ),
            ),
            if (state.hasMore)
              SliverToBoxAdapter(
                child: ListingPaginationFooter(
                  onRetry: state.busy ? null : state.loadMore,
                  loading: state.loading == StylesLoading.more,
                  error: state.loadMoreError == null
                      ? null
                      : AppLocalizations.of(context).loadMoreStylesFailed,
                ),
              ),
            const SliverToBoxAdapter(
              child: SizedBox(height: AppTheme.listBottomSpacing),
            ),
          ],
        ),
      );
    },
  );
}
