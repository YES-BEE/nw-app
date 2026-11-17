import 'package:material_ui/material_ui.dart';
import '../../../app/app_theme.dart';
import '../../../app/widgets/listing_widgets.dart';
import '../../../app/widgets/infinite_scroll_view.dart';
import 'styles_controller.dart';

class StylePickerSheet extends StatefulWidget {
  const StylePickerSheet({
    required this.controller,
    required this.selectedStyleId,
    super.key,
  });
  final StylesController controller;
  final String selectedStyleId;

  @override
  State<StylePickerSheet> createState() => _StylePickerSheetState();
}

class _StylePickerSheetState extends State<StylePickerSheet> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Theme(
    data: AppTheme.standard,
    child: AnimatedPadding(
      duration: const Duration(milliseconds: 150),
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: FractionallySizedBox(
        heightFactor: 0.85,
        child: SafeArea(
          top: false,
          child: ListenableBuilder(
            listenable: widget.controller,
            builder: (context, _) {
              final state = widget.controller;
              final styles = state.styles;
              return Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 8, 12),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Select style',
                            style: Theme.of(context).textTheme.headlineSmall
                                ?.copyWith(color: AppColors.paper),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Close style filter',
                          color: AppColors.paper,
                          icon: const Icon(Icons.close),
                          onPressed: () => Navigator.pop(context),
                        ),
                      ],
                    ),
                  ),
                  ListingSearchField(
                    controller: _search,
                    hint: 'Search styles',
                    loadingLabel: 'Searching styles',
                    onChanged: state.searchStyles,
                    searching: state.loading == StylesLoading.search,
                  ),
                  Expanded(
                    child: ClipRect(
                      child: Material(
                        color: AppColors.background,
                        child: InfiniteScrollView(
                          canLoadMore:
                              state.hasMore &&
                              !state.busy &&
                              state.error == null &&
                              state.loadMoreError == null,
                          onLoadMore: state.loadMore,
                          slivers: [
                            if (state.loading == StylesLoading.initial)
                              const InitialListLoader(label: 'Loading styles'),
                            if (state.error != null)
                              SliverToBoxAdapter(
                                child: Column(
                                  children: [
                                    ListingMessage(state.error!, isError: true),
                                    TextButton.icon(
                                      onPressed: state.busy
                                          ? null
                                          : state.refresh,
                                      icon: const Icon(Icons.refresh),
                                      label: const Text('Retry'),
                                    ),
                                  ],
                                ),
                              ),
                            if (!state.busy &&
                                state.error == null &&
                                styles.isEmpty)
                              const SliverToBoxAdapter(
                                child: ListingMessage(
                                  'No styles match your search.',
                                ),
                              ),
                            SliverList.builder(
                              itemCount: styles.length,
                              itemBuilder: (context, index) {
                                final style = styles[index];
                                final selected =
                                    style['id'] == widget.selectedStyleId;
                                final description =
                                    style['description']?.toString().trim() ??
                                    '';
                                return Semantics(
                                  selected: selected,
                                  child: ListTile(
                                    title: Text(
                                      style['style_number']?.toString() ?? '—',
                                      style: const TextStyle(
                                        color: AppColors.paper,
                                      ),
                                    ),
                                    subtitle: description.isEmpty
                                        ? null
                                        : Text(
                                            description,
                                            style: const TextStyle(
                                              color: AppColors.styleCardLabel,
                                            ),
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                    selected: selected,
                                    selectedTileColor:
                                        AppColors.secondaryActionBackground,
                                    trailing: selected
                                        ? const Icon(
                                            Icons.check_circle,
                                            color: AppColors.styleCardAccent,
                                          )
                                        : null,
                                    onTap: () => Navigator.pop(context, style),
                                  ),
                                );
                              },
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
                              child: SizedBox(
                                height: AppTheme.listBottomSpacing,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    ),
  );
}
