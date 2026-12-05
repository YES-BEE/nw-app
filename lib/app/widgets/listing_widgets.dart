import '../../l10n/generated/app_localizations.dart';

import 'package:material_ui/material_ui.dart';

import '../app_theme.dart';

class ListingFilterChip extends StatelessWidget {
  const ListingFilterChip({
    required this.label,
    required this.selected,
    required this.onSelected,
    super.key,
  });

  final String label;
  final bool selected;
  final VoidCallback? onSelected;

  @override
  Widget build(BuildContext context) => ChoiceChip(
    label: Text(label),
    selected: selected,
    onSelected: onSelected == null ? null : (_) => onSelected!(),
    visualDensity: VisualDensity.compact,
    labelPadding: const EdgeInsets.symmetric(horizontal: 4),
    materialTapTargetSize: MaterialTapTargetSize.padded,
    backgroundColor: AppColors.secondaryActionBackground,
    selectedColor: AppColors.styleCardBorder,
    labelStyle: const TextStyle(color: AppColors.paper),
    checkmarkColor: AppColors.paper,
    side: const BorderSide(color: AppColors.styleCardBorder),
  );
}

class ListingSearchField extends StatelessWidget {
  const ListingSearchField({
    required this.controller,
    required this.hint,
    required this.loadingLabel,
    required this.onChanged,
    this.searching = false,
    this.padding = const EdgeInsets.fromLTRB(16, 0, 16, 16),
    super.key,
  });
  final TextEditingController controller;
  final String hint;
  final String loadingLabel;
  final ValueChanged<String> onChanged;
  final bool searching;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => Padding(
    padding: padding,
    child: TextField(
      controller: controller,
      onChanged: onChanged,
      textInputAction: TextInputAction.search,
      style: Theme.of(
        context,
      ).textTheme.bodyLarge?.copyWith(color: AppColors.paper),
      cursorColor: AppColors.styleCardAccent,
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(color: AppColors.styleCardLabel),
        filled: true,
        fillColor: AppColors.secondaryActionBackground,
        border: const OutlineInputBorder(
          borderRadius: AppTheme.radius,
          borderSide: BorderSide(color: AppColors.styleCardBorder),
        ),
        enabledBorder: const OutlineInputBorder(
          borderRadius: AppTheme.radius,
          borderSide: BorderSide(color: AppColors.styleCardBorder),
        ),
        focusedBorder: const OutlineInputBorder(
          borderRadius: AppTheme.radius,
          borderSide: BorderSide(color: AppColors.styleCardAccent, width: 1.5),
        ),
        prefixIcon: const Icon(Icons.search, color: AppColors.styleCardLabel),
        suffixIcon: searching
            ? Padding(
                padding: const EdgeInsets.all(14),
                child: ListLoadingIndicator(
                  label: loadingLabel,
                  color: AppColors.styleCardAccent,
                ),
              )
            : controller.text.trim().isEmpty
            ? null
            : IconButton(
                tooltip: AppLocalizations.of(context).clearSearch,
                color: AppColors.styleCardLabel,
                icon: const Icon(Icons.close),
                onPressed: () {
                  controller.clear();
                  onChanged('');
                },
              ),
      ),
    ),
  );
}

class ListingPaginationFooter extends StatelessWidget {
  const ListingPaginationFooter({
    required this.onRetry,
    this.loading = false,
    this.error,
    super.key,
  });
  final VoidCallback? onRetry;
  final bool loading;
  final String? error;

  @override
  Widget build(BuildContext context) => !loading && error == null
      ? const SizedBox.shrink()
      : Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, AppTheme.listItemGap),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (error != null) ListingMessage(error!, isError: true),
              if (loading)
                Center(
                  child: Padding(
                    padding: EdgeInsets.all(12),
                    child: ListLoadingIndicator(
                      label: AppLocalizations.of(context).loadingMoreItems,
                    ),
                  ),
                ),
              if (error != null && !loading)
                TextButton.icon(
                  onPressed: onRetry,
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.styleCardAccent,
                  ),
                  icon: const Icon(Icons.refresh),
                  label: Text(AppLocalizations.of(context).retry),
                ),
            ],
          ),
        );
}

class ListLoadingIndicator extends StatelessWidget {
  const ListLoadingIndicator({
    required this.label,
    this.color = AppColors.styleCardAccent,
    this.size = 24,
    super.key,
  });
  final String label;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: CircularProgressIndicator(
      strokeWidth: size > 24 ? 3 : 2,
      color: color,
      backgroundColor: color.withValues(alpha: 0.16),
      semanticsLabel: label,
    ),
  );
}

class ListingHeader extends StatelessWidget {
  const ListingHeader({
    required this.title,
    required this.description,
    required this.onRefresh,
    this.refreshing = false,
    super.key,
  });
  final String title;
  final String description;
  final VoidCallback? onRefresh;
  final bool refreshing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 28, 16, 16),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  color: AppColors.paper,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                description,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: AppColors.styleCardLabel,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
        IconButton(
          tooltip: AppLocalizations.of(context).refresh,
          style: ButtonStyle(
            splashFactory: NoSplash.splashFactory,
            overlayColor: WidgetStateProperty.resolveWith(
              (states) => states.contains(WidgetState.pressed)
                  ? Colors.transparent
                  : null,
            ),
          ),
          color: AppColors.paper,
          alignment: Alignment.topCenter,
          padding: const EdgeInsets.only(top: 2),
          onPressed: onRefresh,
          icon: refreshing
              ? ListLoadingIndicator(
                  label: AppLocalizations.of(context).refreshingTitle(title),
                )
              : const Icon(Icons.refresh),
        ),
      ],
    ),
  );
}

class InitialListLoader extends StatelessWidget {
  const InitialListLoader({required this.label, super.key});
  final String label;

  @override
  Widget build(BuildContext context) => SliverFillRemaining(
    hasScrollBody: false,
    child: Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListLoadingIndicator(size: 36, label: label),
            const SizedBox(height: 16),
            Text(
              '$label…',
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(color: AppColors.styleCardLabel),
            ),
          ],
        ),
      ),
    ),
  );
}

class ListingMessage extends StatelessWidget {
  const ListingMessage(this.message, {this.isError = false, super.key});
  final String message;
  final bool isError;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(16),
    child: Text(
      message,
      style: TextStyle(
        color: isError ? const Color(0xFFFFB4AB) : AppColors.styleCardLabel,
      ),
    ),
  );
}
