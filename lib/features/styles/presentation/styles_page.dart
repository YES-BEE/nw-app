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
    this.active = true,
    super.key,
  });
  final StylesController controller;
  final ValueChanged<Map<String, Object?>> onViewLots;
  final VoidCallback onLogout;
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
                    title: 'My styles',
                    description:
                        'Select a style to view lots and perform actions.',
                    onRefresh: state.busy ? null : state.refresh,
                    refreshing: state.loading == StylesLoading.refresh,
                  ),
                  ListingSearchField(
                    controller: _search,
                    hint: 'Search styles',
                    loadingLabel: 'Searching styles',
                    onChanged: state.searchStyles,
                    searching: state.loading == StylesLoading.search,
                  ),
                  if (state.error != null)
                    ListingMessage(state.error!, isError: true),
                  if (!state.busy && state.error == null && styles.isEmpty)
                    ListingMessage(
                      state.search.isEmpty
                          ? 'No styles available.'
                          : 'No styles match your search.',
                    ),
                ],
              ),
            ),
            if (state.loading == StylesLoading.initial)
              const InitialListLoader(label: 'Loading styles'),
            SliverPadding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppTheme.listHorizontalPadding,
              ),
              sliver: SliverList.builder(
                itemCount: styles.length,
                itemBuilder: (context, index) {
                  final style = styles[index];
                  return StyleOverviewCard(
                    title: style['style_number']?.toString() ?? '—',
                    releasedAt: style['released_at']?.toString(),
                    description: style['description']?.toString().trim() ?? '',
                    lotCount: style['lot_count']?.toString() ?? '—',
                    quantityPerLot: style['lot_quantity']?.toString() ?? '—',
                    status: statusLabel(style['status']),
                    statusColor:
                        {
                          'IN_PRODUCTION',
                          'READY',
                          'COMPLETED',
                        }.contains(style['status'])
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
                  error: state.loadMoreError,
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
