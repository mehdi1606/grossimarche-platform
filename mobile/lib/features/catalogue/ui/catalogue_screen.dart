import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/i18n/language.dart';
import '../../../core/i18n/tr_text.dart';
import '../../../core/providers.dart';
import '../../../core/search_history.dart';
import '../../../core/theme.dart';
import '../../../shared/cart_button.dart';
import '../../../shared/load_more_footer.dart';
import '../../../shared/money.dart';
import '../../../shared/product_image.dart';
import '../../../shared/scroll_to_top.dart';
import '../../../shared/skeleton.dart';
import '../../../shared/status_message.dart';
import '../../home/home_shell.dart';
import '../../offers/data/offer_models.dart';
import '../../alerts/ui/alerts_card.dart';
import '../../offers/ui/offer_providers.dart';
import '../../offers/ui/offer_screen.dart';
import '../../orders/ui/usuals.dart';
import '../data/catalogue_models.dart';
import 'catalogue_providers.dart';
import 'filter_sheet.dart';
import 'product_screen.dart';
import 'widgets/category_visual.dart';
import 'widgets/product_card.dart';

/// The shop's front: who is buying, what is on offer this week, what they always buy, the
/// categories, the products.
class CatalogueScreen extends ConsumerStatefulWidget {
  const CatalogueScreen({super.key});

  @override
  ConsumerState<CatalogueScreen> createState() => _CatalogueScreenState();
}

class _CatalogueScreenState extends ConsumerState<CatalogueScreen> {
  final _search = TextEditingController();
  final _focus = FocusNode();
  final _scroll = ScrollController();
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    // The recent searches appear and disappear with the field's focus, so the frame has to be
    // rebuilt when it changes.
    _focus.addListener(_onFocusChanged);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _focus.removeListener(_onFocusChanged);
    _focus.dispose();
    _search.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _onFocusChanged() {
    if (mounted) setState(() {});
  }

  /// Wait for the typing to stop before asking the server.
  ///
  /// Without this, "riz basmati" is eleven searches, ten of them thrown away - and on a 3G
  /// connection the answers arrive out of order, so the list flickers between results for
  /// "ri" and "riz b".
  void _onSearchChanged(String value) {
    setState(() {}); // the clear button
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      if (!mounted || _search.text != value) return; // typed on meanwhile
      unawaited(_applySearch(value));
    });
  }

  /// Search for [typed], and remember that it was searched for.
  ///
  /// The catalogue is written in French, so "أرز" finds nothing as typed: an Arabic search is
  /// put into French first, and the words are searched as they are if that fails. What is
  /// remembered is what the customer typed, not the translation - their own words are what
  /// they will recognise in the list next time.
  Future<void> _applySearch(String typed) async {
    final query = await ref.read(contentTranslatorProvider).toFrench(typed);
    if (!mounted) return;
    ref.read(catalogueFilterProvider.notifier).search(query);
    if (typed.trim().isNotEmpty) {
      await ref.read(searchHistoryProvider.notifier).remember(typed);
    }
  }

  /// A term tapped in the recent searches: put it back in the field and run it at once.
  void _useTerm(String term) {
    _debounce?.cancel();
    _search.value = TextEditingValue(
      text: term,
      selection: TextSelection.collapsed(offset: term.length),
    );
    _focus.unfocus();
    setState(() {});
    unawaited(_applySearch(term));
  }

  void _clearSearch() {
    _debounce?.cancel();
    _search.clear();
    ref.read(catalogueFilterProvider.notifier).search('');
    setState(() {});
  }

  void _clearFilters() {
    _debounce?.cancel();
    _search.clear();
    ref.read(catalogueFilterProvider.notifier).clear();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider);
    final filter = ref.watch(catalogueFilterProvider);
    final products = ref.watch(productsProvider);
    final categories =
        ref.watch(categoriesProvider).value ?? const <Category>[];
    final history = ref.watch(searchHistoryProvider).value ?? const <String>[];
    final l10n = context.l10n;
    final browsing = filter.isBrowsing;
    final awaitingApproval = session.user?.clientType == null;

    // Offered when the field is live and empty: a list of past searches over the results the
    // customer is reading would be in the way, not in reach.
    final showHistory =
        _focus.hasFocus && _search.text.isEmpty && history.isNotEmpty;

    final selected = categories
        .where((c) => c.id == filter.categoryId)
        .firstOrNull;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(categoriesProvider);
            ref.invalidate(productsProvider);
            ref.invalidate(offersProvider);
            ref.invalidate(usualProductsProvider);
            await ref.read(productsProvider.future);
          },
          child: ScrollToTop(
            controller: _scroll,
            child: CustomScrollView(
              controller: _scroll,
              slivers: [
                SliverToBoxAdapter(
                  child: _Header(name: session.user?.fullName),
                ),

                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
                    child: Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _search,
                            focusNode: _focus,
                            onChanged: _onSearchChanged,
                            onSubmitted: (value) {
                              _debounce?.cancel();
                              unawaited(_applySearch(value));
                            },
                            textInputAction: TextInputAction.search,
                            decoration: InputDecoration(
                              hintText: l10n.searchHint,
                              prefixIcon: const Icon(Icons.search),
                              suffixIcon: _search.text.isEmpty
                                  ? null
                                  : IconButton(
                                      icon: const Icon(Icons.close),
                                      onPressed: _clearSearch,
                                    ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        _FilterButton(active: filter.refinementCount),
                      ],
                    ),
                  ),
                ),

                if (showHistory)
                  SliverToBoxAdapter(
                    child: _RecentSearches(
                      terms: history,
                      onPick: _useTerm,
                      onClear: () =>
                          ref.read(searchHistoryProvider.notifier).clear(),
                    ),
                  ),

                // Said once, at the top, rather than repeated under every price: an account
                // waiting for approval sees no prices anywhere, and needs to know why once.
                if (awaitingApproval)
                  const SliverToBoxAdapter(child: _PendingApprovalBanner()),

                // What moved since the last visit - an order, a new basket. Above the shop
                // window because it is addressed to this customer and the window is not.
                if (browsing) const SliverToBoxAdapter(child: AlertsCard()),

                // The shop window, only while browsing: in the middle of a search it would
                // push the results down for nothing.
                if (browsing) const SliverToBoxAdapter(child: _Showcase()),

                // What this customer always buys, read from their own orders. Silent for a
                // customer who has not ordered yet.
                if (browsing) const SliverToBoxAdapter(child: UsualsSection()),

                // The aisles, held under the search field as the grid scrolls past: changing
                // category used to mean scrolling all the way back to the top to find them.
                if (categories.isNotEmpty)
                  _StickyCategories(
                    categories: categories,
                    selected: filter.categoryId,
                  ),

                SliverToBoxAdapter(
                  child: _GridHeading(
                    category: selected,
                    total: products.value?.total,
                  ),
                ),

                products.when(
                  loading: () => const SliverToBoxAdapter(
                    child: ProductGridSkeleton(rows: 3),
                  ),
                  error: (e, _) => SliverFillRemaining(
                    hasScrollBody: false,
                    child: LoadFailureMessage(
                      title: l10n.catalogueUnavailable,
                      detail: '$e',
                      onRetry: () => ref.invalidate(productsProvider),
                    ),
                  ),
                  data: (page) => page.items.isEmpty
                      ? SliverFillRemaining(
                          hasScrollBody: false,
                          child: StatusMessage(
                            icon: browsing
                                ? Icons.inventory_2_outlined
                                : Icons.search_off,
                            title: l10n.noProducts,
                            detail: awaitingApproval
                                ? l10n.pendingApprovalBanner
                                : browsing
                                ? l10n.catalogueEmpty
                                : l10n.noProductsFiltered,
                            onRetry: browsing ? null : _clearFilters,
                            retryLabel: l10n.showAll,
                          ),
                        )
                      : SliverMainAxisGroup(
                          slivers: [
                            SliverPadding(
                              padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
                              sliver: SliverGrid(
                                gridDelegate:
                                    const SliverGridDelegateWithFixedCrossAxisCount(
                                      crossAxisCount: 2,
                                      mainAxisSpacing: 14,
                                      crossAxisSpacing: 14,
                                      childAspectRatio: 0.62,
                                    ),
                                delegate: SliverChildBuilderDelegate(
                                  childCount: page.items.length,
                                  (context, i) {
                                    final product = page.items[i];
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
                            // Below the grid, the footer that fetches the next page.
                            SliverToBoxAdapter(
                              child: LoadMoreFooter(
                                hasMore: !page.last,
                                loading: page.loadingMore,
                                error: page.moreError,
                                onLoadMore: () => ref
                                    .read(productsProvider.notifier)
                                    .loadMore(),
                              ),
                            ),
                          ],
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The brand, a greeting by name, and the basket.
class _Header extends StatelessWidget {
  const _Header({required this.name});

  final String? name;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final first = (name ?? '').trim().split(RegExp(r'\s+')).first;
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(16, 12, 8, 10),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            // cacheWidth: the source is 1024 px for the store; shown at 44, decoded at 132.
            child: Image.asset(
              'assets/icon/app_icon.png',
              width: 44,
              height: 44,
              cacheWidth: 132,
              filterQuality: FilterQuality.medium,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  first.isEmpty ? l10n.greetingAnonymous : l10n.greeting(first),
                  style: const TextStyle(fontSize: 12.5, color: AppTheme.muted),
                ),
                Text('Market Food', style: AppTheme.display(context, size: 22)),
              ],
            ),
          ),
          const CartButton(),
        ],
      ),
    );
  }
}

/// What the grid below is showing, and how much of it there is.
///
/// It used to say "Tous les produits" even with a category chosen, which is the one moment a
/// buyer needs telling what they are looking at - a list that came back shorter than expected
/// should say why.
class _GridHeading extends StatelessWidget {
  const _GridHeading({required this.category, required this.total});

  final Category? category;
  final int? total;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Flexible(
          child: TrText(
            category?.name ?? context.l10n.allProducts,
            arabic: category?.nameAr,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTheme.display(context, size: 20),
          ),
        ),
        if (total != null) ...[
          const SizedBox(width: 8),
          Padding(
            padding: const EdgeInsets.only(bottom: 2),
            child: Text(
              context.l10n.productCount(total!),
              style: const TextStyle(fontSize: 12, color: AppTheme.muted),
            ),
          ),
        ],
      ],
    ),
  );
}

/// The last few searches, offered under a field that is waiting to be typed in.
class _RecentSearches extends StatelessWidget {
  const _RecentSearches({
    required this.terms,
    required this.onPick,
    required this.onClear,
  });

  final List<String> terms;
  final ValueChanged<String> onPick;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(16, 0, 8, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(l10n.recentSearches, style: AppTheme.eyebrow),
              ),
              TextButton(
                onPressed: onClear,
                child: Text(
                  l10n.clearHistory,
                  style: const TextStyle(fontSize: 13),
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final term in terms)
                ActionChip(
                  avatar: const Icon(
                    Icons.history,
                    size: 15,
                    color: AppTheme.muted,
                  ),
                  label: Text(term),
                  onPressed: () => onPick(term),
                  visualDensity: VisualDensity.compact,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// The way into the filter sheet, beside the search field.
///
/// A badge rather than a filled icon: "something is filtering this list" is the thing a buyer
/// needs to notice when the grid comes back shorter than they expected, and a number also
/// says how much of it there is to undo.
class _FilterButton extends StatelessWidget {
  const _FilterButton({required this.active});

  final int active;

  @override
  Widget build(BuildContext context) => Stack(
    alignment: Alignment.center,
    children: [
      Container(
        width: 52,
        height: 52,
        decoration: AppTheme.card(radius: 14),
        child: IconButton(
          tooltip: context.l10n.filterSort,
          icon: Icon(
            Icons.tune,
            color: active > 0 ? AppTheme.emeraldDark : AppTheme.ink,
          ),
          onPressed: () => showCatalogueFilterSheet(context),
        ),
      ),
      if (active > 0)
        PositionedDirectional(
          top: 0,
          end: 0,
          child: Container(
            width: 18,
            height: 18,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppTheme.brass,
              shape: BoxShape.circle,
              border: Border.all(color: AppTheme.cream, width: 2),
            ),
            child: Text(
              '$active',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 10,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ),
    ],
  );
}

/// The shop window: this week's basket offers if there are any, otherwise the brand's promise.
class _Showcase extends ConsumerWidget {
  const _Showcase();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final offers = ref.watch(offersProvider).value ?? const <Offer>[];
    final priced = offers.where((o) => o.price != null).toList();
    if (priced.isEmpty) return const _BrandBanner();

    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(16, 4, 8, 8),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  l10n.offersOfMoment,
                  style: AppTheme.display(context, size: 20),
                ),
              ),
              TextButton(
                onPressed: () =>
                    ref.read(homeTabProvider.notifier).go(Tabs.offers),
                child: Text(l10n.seeAll),
              ),
            ],
          ),
        ),
        SizedBox(
          height: 168,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: priced.length,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (context, i) => _OfferBanner(offer: priced[i]),
          ),
        ),
      ],
    );
  }
}

class _OfferBanner extends StatelessWidget {
  const _OfferBanner({required this.offer});

  final Offer offer;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width * 0.78;
    return GestureDetector(
      onTap: () => Navigator.of(
        context,
      ).push(MaterialPageRoute(builder: (_) => OfferScreen(slug: offer.slug))),
      child: Container(
        width: width,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          boxShadow: AppTheme.shadow,
          gradient: AppTheme.forestGradient,
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (offer.imageUrl != null)
              ProductImage(url: offer.imageUrl, name: offer.name, radius: 0),
            // The words must stay readable over any photo.
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x10172C21), Color(0xE6172C21)],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (offer.savingsPercent > 0)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.brass,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        Money.percentOff(offer.savingsPercent),
                        textDirection: TextDirection.ltr,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  const Spacer(),
                  TrText(
                    offer.name,
                    arabic: offer.nameAr,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.display(
                      context,
                      size: 20,
                      colour: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Text(
                        Money.of(offer.price!),
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                        ),
                      ),
                      if (offer.componentsTotal != null &&
                          offer.componentsTotal! > offer.price!) ...[
                        const SizedBox(width: 8),
                        Text(
                          Money.of(offer.componentsTotal!),
                          style: const TextStyle(
                            color: Colors.white60,
                            decoration: TextDecoration.lineThrough,
                            decorationColor: Colors.white60,
                            fontSize: 12.5,
                          ),
                        ),
                      ],
                      const Spacer(),
                      Text(
                        context.l10n.productCount(offer.items.length),
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// When there is no offer to show: what Market Food is, in one forest-green card.
class _BrandBanner extends StatelessWidget {
  const _BrandBanner();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    Widget perk(IconData icon, String text) => Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        children: [
          Icon(icon, size: 16, color: AppTheme.brassLight),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 4),
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
      decoration: BoxDecoration(
        gradient: AppTheme.forestGradient,
        borderRadius: BorderRadius.circular(20),
        boxShadow: AppTheme.shadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.heroTitle,
            style: AppTheme.display(context, size: 22, colour: Colors.white),
          ),
          const SizedBox(height: 6),
          perk(Icons.local_shipping_outlined, l10n.perkDelivery),
          perk(Icons.payments_outlined, l10n.cashOnDelivery),
          perk(Icons.trending_down, l10n.perkTiers),
        ],
      ),
    );
  }
}

/// The category chips, pinned under the search field once the grid starts scrolling past.
class _StickyCategories extends StatelessWidget {
  const _StickyCategories({required this.categories, required this.selected});

  final List<Category> categories;
  final String? selected;

  @override
  Widget build(BuildContext context) => SliverPersistentHeader(
    pinned: true,
    delegate: _CategoriesDelegate(categories: categories, selected: selected),
  );
}

class _CategoriesDelegate extends SliverPersistentHeaderDelegate {
  const _CategoriesDelegate({required this.categories, required this.selected});

  final List<Category> categories;
  final String? selected;

  /// A chip is 42 high, with room to breathe above and below it.
  @override
  double get minExtent => 60;

  @override
  double get maxExtent => 60;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) => DecoratedBox(
    decoration: BoxDecoration(
      // Opaque, or the product grid would scroll through the chips.
      color: AppTheme.cream,
      border: overlapsContent
          ? const Border(bottom: BorderSide(color: AppTheme.line))
          : null,
    ),
    child: Center(
      child: _Categories(categories: categories, selected: selected),
    ),
  );

  @override
  bool shouldRebuild(_CategoriesDelegate old) =>
      old.selected != selected || old.categories != categories;
}

class _Categories extends ConsumerWidget {
  const _Categories({required this.categories, required this.selected});

  final List<Category> categories;
  final String? selected;

  @override
  Widget build(BuildContext context, WidgetRef ref) => SizedBox(
    height: 42,
    child: ListView.separated(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      itemCount: categories.length + 1,
      separatorBuilder: (_, _) => const SizedBox(width: 8),
      itemBuilder: (context, i) {
        if (i == 0) {
          return _Chip(
            label: context.l10n.allCategories,
            icon: Icons.apps,
            selected: selected == null,
            onTap: () =>
                ref.read(catalogueFilterProvider.notifier).category(null),
          );
        }
        final Category c = categories[i - 1];
        return _Chip(
          label: c.name,
          arabic: c.nameAr,
          // The pictogram the back office chose for this aisle, the same one the website
          // draws - a row of chips is read by shape long before it is read by word.
          icon: categoryIcon(c.icon),
          selected: selected == c.id,
          onTap: () => ref
              .read(catalogueFilterProvider.notifier)
              .category(selected == c.id ? null : c.id),
        );
      },
    ),
  );
}

class _Chip extends StatelessWidget {
  const _Chip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.arabic,
    this.icon,
  });

  final String label;

  /// The category's own Arabic name, when the shop has written one. Null for the "Tout" chip,
  /// which is one of the app's own words and is already translated by hand.
  final String? arabic;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final colour = selected ? Colors.white : AppTheme.ink;
    return Material(
      color: selected ? AppTheme.emeraldDark : Colors.white,
      shape: StadiumBorder(
        side: BorderSide(
          color: selected ? AppTheme.emeraldDark : AppTheme.line,
        ),
      ),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 17, color: colour),
                const SizedBox(width: 6),
              ],
              TrText(
                label,
                arabic: arabic,
                style: TextStyle(
                  color: colour,
                  fontWeight: FontWeight.w600,
                  fontSize: 13.5,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PendingApprovalBanner extends StatelessWidget {
  const _PendingApprovalBanner();

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    margin: const EdgeInsets.fromLTRB(16, 0, 16, 14),
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: AppTheme.brass50,
      border: Border.all(color: AppTheme.brass100),
      borderRadius: BorderRadius.circular(16),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(Icons.hourglass_top, color: AppTheme.brass, size: 20),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            context.l10n.pendingApprovalBanner,
            style: const TextStyle(
              fontSize: 13,
              color: AppTheme.ink700,
              height: 1.4,
            ),
          ),
        ),
      ],
    ),
  );
}
