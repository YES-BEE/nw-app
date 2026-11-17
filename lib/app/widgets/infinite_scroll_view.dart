import '../../l10n/generated/app_localizations.dart';

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../app_theme.dart';

/// Triggers paging from scroll position; controllers own requests and errors.
class InfiniteScrollView extends StatefulWidget {
  const InfiniteScrollView({
    required this.slivers,
    required this.canLoadMore,
    required this.onLoadMore,
    this.active = true,
    this.showScrollToTop = false,
    this.prefetchExtent = 240,
    super.key,
  }) : assert(prefetchExtent >= 0);
  final List<Widget> slivers;
  final bool canLoadMore;
  final Future<void> Function() onLoadMore;
  final bool active;
  final bool showScrollToTop;
  final double prefetchExtent;

  @override
  State<InfiniteScrollView> createState() => _InfiniteScrollViewState();
}

class _InfiniteScrollViewState extends State<InfiniteScrollView> {
  final _scroll = ScrollController();
  bool _scheduled = false;
  bool _requestInFlight = false;
  bool _routeIsCurrent = true;
  bool _showTopButton = false;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_scheduleCheck);
  }

  void _scheduleCheck() {
    if (!mounted || _scheduled) return;
    _scheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scheduled = false;
      if (mounted) {
        final showTop =
            widget.showScrollToTop &&
            widget.active &&
            _routeIsCurrent &&
            _scroll.hasClients &&
            _scroll.position.pixels > 300;
        if (showTop != _showTopButton) setState(() => _showTopButton = showTop);
        unawaited(_loadIfNeeded());
      }
    });
  }

  Future<void> _loadIfNeeded() async {
    if (!widget.active ||
        !_routeIsCurrent ||
        !widget.canLoadMore ||
        _requestInFlight ||
        !_scroll.hasClients) {
      return;
    }
    final position = _scroll.position;
    if (!position.hasContentDimensions ||
        position.extentAfter > widget.prefetchExtent) {
      return;
    }
    _requestInFlight = true;
    try {
      await widget.onLoadMore();
    } finally {
      _requestInFlight = false;
      if (mounted) _scheduleCheck();
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _routeIsCurrent = ModalRoute.of(context)?.isCurrent ?? true;
    _scheduleCheck();
    final scrollView = NotificationListener<ScrollMetricsNotification>(
      onNotification: (notification) {
        if (notification.depth == 0) _scheduleCheck();
        return false;
      },
      child: CustomScrollView(
        controller: _scroll,
        slivers: [
          ...widget.slivers,
          if (_showTopButton)
            const SliverToBoxAdapter(child: SizedBox(height: 64)),
        ],
      ),
    );
    if (!widget.showScrollToTop) return scrollView;
    return Stack(
      fit: StackFit.expand,
      children: [
        scrollView,
        if (_showTopButton)
          Positioned(
            right: 16,
            bottom: 16,
            child: FloatingActionButton(
              heroTag: null,
              tooltip: AppLocalizations.of(context).scrollToTop,
              backgroundColor: AppColors.secondaryActionBackground,
              foregroundColor: AppColors.paper,
              shape: const RoundedRectangleBorder(
                borderRadius: AppTheme.radius,
                side: BorderSide(color: AppColors.styleCardBorder),
              ),
              onPressed: () {
                FocusScope.of(context).unfocus();
                unawaited(
                  _scroll.animateTo(
                    0,
                    duration: const Duration(milliseconds: 350),
                    curve: Curves.easeOutCubic,
                  ),
                );
              },
              child: const Icon(Icons.arrow_upward),
            ),
          ),
      ],
    );
  }
}
