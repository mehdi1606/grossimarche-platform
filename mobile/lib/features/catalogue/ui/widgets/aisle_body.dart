import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/i18n/language.dart';
import '../../../../core/providers.dart';
import '../../../../shared/load_more_footer.dart';
import '../../../../shared/scroll_to_top.dart';
import '../../../../shared/skeleton.dart';
import '../../../../shared/status_message.dart';
import '../../data/catalogue_models.dart';
import '../../data/catalogue_repository.dart';
import '../catalogue_providers.dart';
import '../product_screen.dart';
import 'product_card.dart';

/// The products of one aisle, searchable and sortable, a page at a time.
///
/// Its own state rather than a provider, on purpose. A provider keyed by (category, search,
/// sort) would make a new one on every keystroke and keep every abandoned combination alive
/// for as long as the screen is; this holds exactly one list, the one on screen, and lets go
/// of it when the screen goes. It reloads itself whenever the aisle, the search or the sort
/// changes, so a host only has to hand it three values and own the controls.
class AisleBody extends ConsumerStatefulWidget {
  const AisleBody({
    super.key,
    required this.categoryId,
    this.query = '',
    this.sort = ProductSort.newest,
    this.padding = const EdgeInsets.fromLTRB(16, 12, 16, 0),
    this.minCellWidth = 132,
  });

  final String categoryId;

  /// Already in French: an Arabic search is translated by the host, which owns the field.
  final String query;

  final ProductSort sort;
  final EdgeInsets padding;

  /// How narrow a product card may get before the grid drops a column. The aisle rail eats
  /// about eighty pixels, so on a small phone this is what decides two columns rather than
  /// three squeezed ones.
  final double minCellWidth;

  @override
  ConsumerState<AisleBody> createState() => _AisleBodyState();
}

class _AisleBodyState extends ConsumerState<AisleBody> {
  static const _pageSize = 30;

  final _scroll = ScrollController();
  final List<ProductSummary> _items = [];
  int _page = 0;
  bool _last = true;
  bool _loading = true;
  bool _loadingMore = false;
  String? _error;
  String? _moreError;

  /// Which request the answers on their way belong to. A buyer who taps three aisles in a
  /// second gets three replies in an order nobody controls; without this the slowest one
  /// wins and the screen ends up showing the wrong aisle's products.
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(AisleBody old) {
    super.didUpdateWidget(old);
    if (old.categoryId != widget.categoryId ||
        old.query != widget.query ||
        old.sort != widget.sort) {
      // A new aisle starts at the top: the position two hundred products down belonged to the
      // list that was there a moment ago.
      if (_scroll.hasClients) _scroll.jumpTo(0);
      _load();
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final generation = ++_generation;
    setState(() {
      _loading = true;
      _error = null;
      _moreError = null;
    });
    try {
      final page = await ref
          .read(catalogueRepositoryProvider)
          .products(
            categoryId: widget.categoryId,
            query: widget.query,
            sort: widget.sort,
            size: _pageSize,
          );
      if (!mounted || generation != _generation) return;
      setState(() {
        _items
          ..clear()
          ..addAll(page.items);
        _page = 0;
        _last = page.last;
        _loading = false;
      });
    } on CatalogueFailure catch (e) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    }
  }

  Future<void> _loadMore() async {
    if (_loadingMore || _last) return;
    final generation = _generation;
    setState(() {
      _loadingMore = true;
      _moreError = null;
    });
    try {
      final next = await ref
          .read(catalogueRepositoryProvider)
          .products(
            categoryId: widget.categoryId,
            query: widget.query,
            sort: widget.sort,
            page: _page + 1,
            size: _pageSize,
          );
      if (!mounted || generation != _generation) return;
      setState(() {
        _items.addAll(next.items);
        _page += 1;
        _last = next.last;
        _loadingMore = false;
      });
    } on CatalogueFailure catch (e) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _moreError = e.message;
        _loadingMore = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    // Nothing priced for this account yet is not the same thing as an empty aisle, and the
    // customer can do something about exactly one of the two.
    final awaitingApproval =
        ref.watch(sessionProvider).user?.clientType == null;

    if (_loading) {
      return LayoutBuilder(
        builder: (context, constraints) => ListView(
          children: [
            ProductGridSkeleton(
              padding: widget.padding,
              columns: _columnsFor(constraints.maxWidth),
            ),
          ],
        ),
      );
    }

    if (_error != null) {
      return ListView(
        children: [
          const SizedBox(height: 60),
          LoadFailureMessage(
            title: l10n.catalogueUnavailable,
            detail: _error!,
            onRetry: _load,
          ),
        ],
      );
    }

    if (_items.isEmpty) {
      return RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          children: [
            const SizedBox(height: 50),
            StatusMessage(
              icon: widget.query.isEmpty
                  ? Icons.inventory_2_outlined
                  : Icons.search_off,
              title: l10n.noProducts,
              detail: awaitingApproval
                  ? l10n.pendingApprovalBanner
                  : widget.query.isEmpty
                  ? l10n.categoryEmpty
                  : l10n.noProductsFiltered,
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _load,
      child: ScrollToTop(
        controller: _scroll,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final columns = _columnsFor(constraints.maxWidth);
            final cell =
                (constraints.maxWidth -
                    widget.padding.horizontal -
                    14 * (columns - 1)) /
                columns;
            return CustomScrollView(
              controller: _scroll,
              slivers: [
                SliverPadding(
                  padding: widget.padding,
                  sliver: SliverGrid(
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: columns,
                      mainAxisSpacing: 14,
                      crossAxisSpacing: 14,
                      // A narrow card needs to be relatively taller: the name, the price
                      // and the footnote under it do not shrink with the column.
                      childAspectRatio: cell < 150 ? 0.56 : 0.62,
                    ),
                    delegate: SliverChildBuilderDelegate(
                      childCount: _items.length,
                      (context, i) {
                        final product = _items[i];
                        return ProductCard(
                          product: product,
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => ProductScreen(
                                idOrSlug: product.slug.isEmpty
                                    ? product.id
                                    : product.slug,
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: LoadMoreFooter(
                    hasMore: !_last,
                    loading: _loadingMore,
                    error: _moreError,
                    onLoadMore: _loadMore,
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  int _columnsFor(double width) {
    final usable = width - widget.padding.horizontal;
    return (usable / widget.minCellWidth).floor().clamp(1, 4);
  }
}
