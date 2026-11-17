import 'package:material_ui/material_ui.dart';
import '../../../app/app_theme.dart';
import '../../../app/widgets/listing_widgets.dart';
import '../../../app/widgets/workspace_scaffold.dart';
import 'lots_controller.dart';
import 'widgets/lot_list_item.dart';

class LotsPage extends StatefulWidget {
  const LotsPage({
    required this.controller,
    required this.onBack,
    required this.onLogout,
    super.key,
  });
  final LotsController controller;
  final VoidCallback onBack;
  final VoidCallback onLogout;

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
        body: CustomScrollView(
          key: PageStorageKey('lots-${state.styleId}'),
          slivers: [
            SliverToBoxAdapter(
              child: Column(
                children: [
                  ListingHeader(
                    title: '${state.styleNumber} lots',
                    description: 'Lots for this style',
                    onRefresh: state.busy ? null : state.refresh,
                    refreshing: state.loading == LotsLoading.refresh,
                  ),
                  ListingSearchField(
                    controller: _search,
                    hint: 'Search lots',
                    loadingLabel: 'Searching lots',
                    onChanged: state.searchLots,
                    searching: state.loading == LotsLoading.search,
                  ),
                  if (state.error != null)
                    ListingMessage(state.error!, isError: true),
                  if (!state.busy && state.error == null && lots.isEmpty)
                    ListingMessage(
                      state.search.isEmpty
                          ? 'No lots available for this style.'
                          : 'No lots match your search.',
                    ),
                ],
              ),
            ),
            if (state.initialLoading)
              const InitialListLoader(label: 'Loading lots'),
            SliverPadding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppTheme.listHorizontalPadding,
              ),
              sliver: SliverList.builder(
                itemCount: lots.length,
                itemBuilder: (context, index) => LotListItem(lot: lots[index]),
              ),
            ),
            if (state.hasMore)
              SliverToBoxAdapter(
                child: ListingLoadMore(
                  onLoadMore: state.busy ? null : state.loadMore,
                  loading: state.loading == LotsLoading.more,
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
