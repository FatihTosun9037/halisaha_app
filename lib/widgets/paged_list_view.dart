import 'package:material_ui/material_ui.dart';

import 'rise_in.dart';

class PagedListView extends StatefulWidget {
  const PagedListView({
    super.key,
    required this.itemCount,
    required this.itemBuilder,
    required this.onRefresh,
    required this.onLoadMore,
    required this.hasMore,
    required this.loadingMore,
    this.padding = const EdgeInsets.all(16),
    this.motion = MotionKind.rise,
  });

  final int itemCount;
  final Widget Function(BuildContext context, int index) itemBuilder;
  final Future<void> Function() onRefresh;
  final VoidCallback onLoadMore;
  final bool hasMore;
  final bool loadingMore;
  final EdgeInsets padding;
  final MotionKind motion;

  @override
  State<PagedListView> createState() => _PagedListViewState();
}

class _PagedListViewState extends State<PagedListView> {
  final _controller = ScrollController();

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) => _fillViewport());
  }

  @override
  void didUpdateWidget(covariant PagedListView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.itemCount != widget.itemCount ||
        oldWidget.hasMore != widget.hasMore ||
        oldWidget.loadingMore != widget.loadingMore) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _fillViewport());
    }
  }

  @override
  void dispose() {
    _controller.removeListener(_onScroll);
    _controller.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_controller.hasClients || widget.loadingMore || !widget.hasMore) {
      return;
    }
    final position = _controller.position;
    if (position.pixels >= position.maxScrollExtent - 240) {
      widget.onLoadMore();
    }
  }

  void _fillViewport() {
    if (!mounted || !widget.hasMore || widget.loadingMore) return;
    if (!_controller.hasClients) return;
    if (_controller.position.maxScrollExtent <= 0) {
      widget.onLoadMore();
    }
  }

  @override
  Widget build(BuildContext context) {
    final extra = widget.hasMore ? 1 : 0;
    return RefreshIndicator(
      onRefresh: widget.onRefresh,
      child: ListView.builder(
        controller: _controller,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: widget.padding,
        itemCount: widget.itemCount + extra,
        itemBuilder: (context, index) {
          if (index >= widget.itemCount) {
            return const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Center(child: CircularProgressIndicator()),
            );
          }
          return RiseIn(
            index: index,
            kind: widget.motion,
            child: widget.itemBuilder(context, index),
          );
        },
      ),
    );
  }
}
