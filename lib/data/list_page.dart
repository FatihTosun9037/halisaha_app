class ListPage<T> {
  const ListPage({required this.items, required this.hasMore});

  static const pageSize = 20;

  final List<T> items;
  final bool hasMore;

  /// Sorgu `pageSize + 1` satır ister. Fazla satır bir sonraki sayfanın olduğunu gösterir.
  static ListPage<E> fromFetched<E>(
    List<E> fetched, {
    int pageSize = pageSize,
  }) {
    if (fetched.length <= pageSize) {
      return ListPage(items: fetched, hasMore: false);
    }
    return ListPage(items: fetched.sublist(0, pageSize), hasMore: true);
  }
}

int inclusiveRangeEnd(int offset, {int pageSize = ListPage.pageSize}) {
  return offset + pageSize;
}

List<T> mapRows<T>(
  Object? rows,
  T Function(Map<String, dynamic> json) fromJson,
) {
  return (rows as List<dynamic>)
      .whereType<Map<String, dynamic>>()
      .map(fromJson)
      .toList();
}

class PagedSnapshot<T> {
  PagedSnapshot({
    List<T>? items,
    this.loading = false,
    this.loadingMore = false,
    this.hasMore = false,
    this.error,
    this.generation = 0,
  }) : items = items ?? <T>[];

  factory PagedSnapshot.initial() => PagedSnapshot(loading: true);

  final List<T> items;
  final bool loading;
  final bool loadingMore;
  final bool hasMore;
  final String? error;
  final int generation;

  bool get canLoadMore => !loading && !loadingMore && hasMore && error == null;

  PagedSnapshot<T> startReload() {
    return PagedSnapshot(
      items: items,
      loading: items.isEmpty,
      hasMore: hasMore,
      generation: generation + 1,
    );
  }

  PagedSnapshot<T> startLoadMore() {
    return PagedSnapshot(
      items: items,
      loadingMore: true,
      hasMore: true,
      generation: generation,
    );
  }

  PagedSnapshot<T> replace(ListPage<T> page) {
    return PagedSnapshot(
      items: page.items,
      hasMore: page.hasMore,
      generation: generation,
    );
  }

  PagedSnapshot<T> append(ListPage<T> page) {
    return PagedSnapshot(
      items: [...items, ...page.items],
      hasMore: page.hasMore,
      generation: generation,
    );
  }

  PagedSnapshot<T> fail(String message, {required bool more}) {
    return PagedSnapshot(
      items: items,
      error: more || items.isNotEmpty ? null : message,
      hasMore: hasMore,
      generation: generation,
    );
  }
}
