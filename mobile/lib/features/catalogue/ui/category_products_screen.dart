import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/i18n/language.dart';
import '../../../core/i18n/tr_text.dart';
import '../../../shared/cart_button.dart';
import '../../../shared/load_more_footer.dart';
import '../../../shared/status_message.dart';
import '../data/catalogue_models.dart';
import '../data/catalogue_repository.dart';
import 'catalogue_providers.dart';
import 'product_screen.dart';
import 'widgets/product_card.dart';

/// Everything in one category, a page at a time.
///
/// The paging lives in this screen rather than in a provider, unlike the home tab's grid: this
/// one is pushed, used, and popped, so there is nothing to keep alive afterwards and nothing
/// for another screen to read. A provider here would outlive the screen and hold a page of
/// products for a category nobody is looking at any more.
class CategoryProductsScreen extends ConsumerStatefulWidget {
  const CategoryProductsScreen({super.key, required this.category});

  final Category category;

  @override
  ConsumerState<CategoryProductsScreen> createState() =>
      _CategoryProductsScreenState();
}

class _CategoryProductsScreenState
    extends ConsumerState<CategoryProductsScreen> {
  static const _pageSize = 30;

  final List<ProductSummary> _items = [];
  int _page = 0;
  bool _last = true;
  bool _loading = true;
  bool _loadingMore = false;
  String? _error;
  String? _moreError;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final page = await ref
          .read(catalogueRepositoryProvider)
          .products(categoryId: widget.category.id, size: _pageSize);
      if (!mounted) return;
      setState(() {
        _items
          ..clear()
          ..addAll(page.items);
        _page = 0;
        _last = page.last;
        _loading = false;
      });
    } on CatalogueFailure catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    }
  }

  Future<void> _loadMore() async {
    if (_loadingMore || _last) return;
    setState(() {
      _loadingMore = true;
      _moreError = null;
    });
    try {
      final next = await ref
          .read(catalogueRepositoryProvider)
          .products(
            categoryId: widget.category.id,
            page: _page + 1,
            size: _pageSize,
          );
      if (!mounted) return;
      setState(() {
        _items.addAll(next.items);
        _page += 1;
        _last = next.last;
        _loadingMore = false;
      });
    } on CatalogueFailure catch (e) {
      if (!mounted) return;
      setState(() {
        _moreError = e.message;
        _loadingMore = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;

    return Scaffold(
      appBar: AppBar(
        title: TrText(
          widget.category.name,
          arabic: widget.category.nameAr,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: const [CartButton(), SizedBox(width: 4)],
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
            ? ListView(
                children: [
                  const SizedBox(height: 80),
                  StatusMessage(
                    icon: Icons.wifi_off,
                    title: l10n.catalogueUnavailable,
                    detail: _error!,
                    onRetry: _load,
                  ),
                ],
              )
            : _items.isEmpty
            ? ListView(
                children: [
                  const SizedBox(height: 80),
                  StatusMessage(
                    icon: Icons.search_off,
                    title: l10n.noProducts,
                    detail: l10n.categoryEmpty,
                  ),
                ],
              )
            : CustomScrollView(
                slivers: [
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                    sliver: SliverGrid(
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 2,
                            mainAxisSpacing: 14,
                            crossAxisSpacing: 14,
                            childAspectRatio: 0.62,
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
              ),
      ),
    );
  }
}
