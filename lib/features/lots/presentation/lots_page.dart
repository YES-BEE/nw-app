import '../../../l10n/generated/app_localizations.dart';
import '../domain/lot.dart';

import 'package:material_ui/material_ui.dart';

import '../../../app/app_theme.dart';
import '../../../app/widgets/listing_widgets.dart';
import '../../../app/widgets/infinite_scroll_view.dart';
import '../../../app/widgets/workspace_scaffold.dart';
import 'lots_controller.dart';
import 'widgets/lot_list_item.dart';

class LotsPage extends StatefulWidget {
  const LotsPage({
    required this.controller,
    required this.onBack,
    required this.onLogout,
    required this.onChangeStyle,
    this.onLinkTrolley,
    super.key,
  });
  final LotsController controller;
  final VoidCallback onBack;
  final VoidCallback onLogout;
  final VoidCallback onChangeStyle;
  final ValueChanged<Lot>? onLinkTrolley;

  @override
  State<LotsPage> createState() => _LotsPageState();
}

class _LotsPageState extends State<LotsPage> {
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
      final lots = state.lots;
      return WorkspaceScaffold(
        onLogout: widget.onLogout,
        onBack: widget.onBack,
        body: InfiniteScrollView(
          showScrollToTop: true,
          key: PageStorageKey('lots-${state.styleId}'),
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
                    title: AppLocalizations.of(
                      context,
                    ).lotsTitle(state.styleNumber),
                    description: AppLocalizations.of(
                      context,
                    ).unlinkedLotsDescription,
                    onRefresh: state.busy ? null : state.refresh,
                    refreshing: state.loading == LotsLoading.refresh,
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    child: Row(
                      children: [
                        Expanded(
                          child: ListingSearchField(
                            controller: _search,
                            hint: AppLocalizations.of(context).searchLots,
                            loadingLabel: AppLocalizations.of(
                              context,
                            ).searchingLots,
                            onChanged: state.searchLots,
                            searching: state.loading == LotsLoading.search,
                            padding: EdgeInsets.zero,
                          ),
                        ),
                        const SizedBox(width: 8),
                        SizedBox.square(
                          dimension: 56,
                          child: IconButton.outlined(
                            tooltip: AppLocalizations.of(
                              context,
                            ).filterStyles(state.styleNumber),
                            style: AppTheme.navyButtonStyle.copyWith(
                              shape: const WidgetStatePropertyAll(
                                RoundedRectangleBorder(
                                  borderRadius: AppTheme.radius,
                                ),
                              ),
                              padding: const WidgetStatePropertyAll(
                                EdgeInsets.zero,
                              ),
                            ),
                            onPressed: widget.onChangeStyle,
                            icon: const Icon(Icons.filter_list),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (state.error != null)
                    ListingMessage(
                      AppLocalizations.of(context).loadLotsFailed,
                      isError: true,
                    ),
                  if (!state.busy &&
                      !state.hasMore &&
                      state.error == null &&
                      lots.isEmpty)
                    ListingMessage(
                      state.search.isEmpty
                          ? AppLocalizations.of(context).noUnlinkedLots
                          : AppLocalizations.of(context).noUnlinkedLotsMatch,
                    ),
                ],
              ),
            ),
            if (state.initialLoading)
              InitialListLoader(
                label: AppLocalizations.of(context).loadingLots,
              ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppTheme.listHorizontalPadding,
              ),
              sliver: SliverList.builder(
                itemCount: lots.length,
                itemBuilder: (context, index) => LotListItem(
                  lot: lots[index],
                  onLink: widget.onLinkTrolley == null
                      ? null
                      : () => widget.onLinkTrolley!(lots[index]),
                ),
              ),
            ),
            if (state.hasMore)
              SliverToBoxAdapter(
                child: ListingPaginationFooter(
                  onRetry: state.busy ? null : state.loadMore,
                  loading: state.loading == LotsLoading.more,
                  error: state.loadMoreError == null
                      ? null
                      : AppLocalizations.of(context).loadMoreLotsFailed,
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
