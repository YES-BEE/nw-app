import 'package:material_ui/material_ui.dart';
import '../../../app/app_theme.dart';
import '../../../app/widgets/infinite_scroll_view.dart';
import '../../../app/widgets/listing_widgets.dart';
import '../../../l10n/generated/app_localizations.dart';
import 'storage_units_controller.dart';

class StorageUnitPickerSheet extends StatelessWidget {
  const StorageUnitPickerSheet({
    required this.controller,
    this.areaCode,
    super.key,
  });
  final StorageUnitsController controller;
  final String? areaCode;

  @override
  Widget build(BuildContext context) {
    final labels = AppLocalizations.of(context);
    return FractionallySizedBox(
      heightFactor: 0.85,
      child: SafeArea(
        top: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 8, 16),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          labels.selectStorageUnit,
                          style: Theme.of(context).textTheme.headlineSmall
                              ?.copyWith(color: AppColors.paper),
                        ),
                        if (areaCode != null)
                          Text(
                            areaCode!,
                            style: Theme.of(context).textTheme.bodyMedium
                                ?.copyWith(color: AppColors.styleCardLabel),
                          ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    tooltip: labels.tagClose,
                    color: AppColors.paper,
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ClipRect(
                child: ListenableBuilder(
                  listenable: controller,
                  builder: (context, _) {
                    final units = controller.units;
                    return InfiniteScrollView(
                      prefetchExtent: 160,
                      showScrollToTop: true,
                      canLoadMore:
                          controller.hasMore &&
                          !controller.loading &&
                          !controller.failed,
                      onLoadMore: controller.load,
                      slivers: [
                        if (controller.loading && units.isEmpty)
                          InitialListLoader(label: labels.loadingStorageUnits),
                        if (!controller.loading &&
                            !controller.failed &&
                            !controller.hasMore &&
                            units.isEmpty)
                          SliverToBoxAdapter(
                            child: ListingMessage(labels.noActiveStorageUnits),
                          ),
                        SliverList.builder(
                          itemCount: units.length,
                          itemBuilder: (context, index) {
                            final unit = units[index];
                            return ListTile(
                              leading: const Icon(
                                Icons.inventory_2_outlined,
                                color: AppColors.styleCardAccent,
                              ),
                              title: Text(
                                unit.name,
                                style: const TextStyle(color: AppColors.paper),
                              ),
                              subtitle: Text(
                                unit.code,
                                style: const TextStyle(
                                  color: AppColors.styleCardLabel,
                                ),
                              ),
                              trailing: const Icon(
                                Icons.chevron_right,
                                color: AppColors.paper,
                              ),
                              onTap: () => Navigator.pop(context, unit),
                            );
                          },
                        ),
                        if (controller.failed ||
                            (controller.loading && units.isNotEmpty))
                          SliverToBoxAdapter(
                            child: ListingPaginationFooter(
                              loading: controller.loading,
                              error: controller.failed
                                  ? controller.errorMessage ??
                                        labels.storageUnitsLoadFailed
                                  : null,
                              onRetry: controller.load,
                            ),
                          ),
                        const SliverToBoxAdapter(
                          child: SizedBox(height: AppTheme.listBottomSpacing),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
