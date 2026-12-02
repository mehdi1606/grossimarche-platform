/// A list loaded a page at a time.
///
/// The catalogue used to show the first 40 products and the order history the first 50,
/// silently: with a real wholesale catalogue everything past that was unreachable except by
/// search. Pages are now appended as the customer reaches the end of what is shown.
class PagedList<T> {
  const PagedList({
    required this.items,
    required this.page,
    required this.last,
    this.total,
    this.loadingMore = false,
    this.moreError,
  });

  final List<T> items;
  final int page;

  /// No page after this one.
  final bool last;

  /// How many there are in all, as the first page reported it - not how many are loaded.
  /// Null when the endpoint does not say. A list that admits "23 articles" while showing 20
  /// of them is the difference between a short aisle and a half-loaded one.
  final int? total;

  final bool loadingMore;

  /// Why the last "load more" failed - shown at the foot of the list with a retry, without
  /// throwing away the pages already loaded.
  final String? moreError;

  bool get canLoadMore => !last && !loadingMore;

  PagedList<T> copyWith({
    List<T>? items,
    int? page,
    bool? last,
    int? total,
    bool? loadingMore,
    String? moreError,
  }) => PagedList(
    items: items ?? this.items,
    page: page ?? this.page,
    last: last ?? this.last,
    total: total ?? this.total,
    loadingMore: loadingMore ?? this.loadingMore,
    moreError: moreError,
  );
}
