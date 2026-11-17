import 'dart:async';
import 'package:material_ui/material_ui.dart';

/// Triggers paging from scroll position; controllers own requests and errors.
class InfiniteScrollView extends StatefulWidget {
  const InfiniteScrollView({
    required this.slivers,
    required this.canLoadMore,
    required this.onLoadMore,
    this.active = true,
    super.key,
  });
  final List<Widget> slivers;
  final bool canLoadMore;
  final Future<void> Function() onLoadMore;
  final bool active;

  @override
  State<InfiniteScrollView> createState() => _InfiniteScrollViewState();
}

class _InfiniteScrollViewState extends State<InfiniteScrollView> {
  final _scroll = ScrollController();
  bool _scheduled = false;
  bool _requestInFlight = false;
  bool _routeIsCurrent = true;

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
      if (mounted) unawaited(_loadIfNeeded());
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
    if (!position.hasContentDimensions || position.extentAfter > 240) return;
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
    return NotificationListener<ScrollMetricsNotification>(
      onNotification: (notification) {
        if (notification.depth == 0) _scheduleCheck();
        return false;
      },
      child: CustomScrollView(controller: _scroll, slivers: widget.slivers),
    );
  }
}
