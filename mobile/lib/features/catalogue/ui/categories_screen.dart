import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/i18n/language.dart';
import '../../../core/i18n/tr_text.dart';
import '../../../core/theme.dart';
import '../../../shared/cart_button.dart';
import '../../../shared/product_image.dart';
import '../../../shared/status_message.dart';
import '../data/catalogue_models.dart';
import 'catalogue_providers.dart';
import 'category_products_screen.dart';

/// The catalogue, by aisle: every category the shop sells, each one opening onto its own
/// products.
///
/// The home tab already shows everything at once, which is how somebody shops when they know
/// what they want. This is the other way round - a buyer restocking walks the aisles, and a
/// flat grid of two hundred references is not an aisle. Tapping a category opens only what is
/// in it, so the decision at each step stays small.
class CategoriesScreen extends ConsumerWidget {
  const CategoriesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final categories = ref.watch(categoriesProvider);
    final l10n = context.l10n;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(categoriesProvider);
            await ref.read(categoriesProvider.future);
          },
          child: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(16, 14, 8, 6),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l10n.tabCatalogue,
                              style: AppTheme.display(context, size: 26),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              l10n.categoriesSubtitle,
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: AppTheme.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const CartButton(),
                    ],
                  ),
                ),
              ),

              categories.when(
                loading: () => const SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(child: CircularProgressIndicator()),
                ),
                error: (e, _) => SliverFillRemaining(
                  hasScrollBody: false,
                  child: StatusMessage(
                    icon: Icons.wifi_off,
                    title: l10n.catalogueUnavailable,
                    detail: '$e',
                    onRetry: () => ref.invalidate(categoriesProvider),
                  ),
                ),
                data: (list) => list.isEmpty
                    ? SliverFillRemaining(
                        hasScrollBody: false,
                        child: StatusMessage(
                          icon: Icons.category_outlined,
                          title: l10n.noCategories,
                          detail: l10n.catalogueEmpty,
                        ),
                      )
                    : SliverPadding(
                        padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
                        sliver: SliverGrid(
                          gridDelegate:
                              const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 2,
                                mainAxisSpacing: 14,
                                crossAxisSpacing: 14,
                                childAspectRatio: 0.86,
                              ),
                          delegate: SliverChildBuilderDelegate(
                            childCount: list.length,
                            (context, i) => _CategoryCard(category: list[i]),
                          ),
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One aisle: its picture, its name, and how much is in it.
///
/// The count is on the card because it answers the question that decides the tap - a category
/// with four references and one with ninety are different errands.
class _CategoryCard extends StatelessWidget {
  const _CategoryCard({required this.category});

  final Category category;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => CategoryProductsScreen(category: category),
          ),
        ),
        child: Ink(
          decoration: AppTheme.card(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: Container(
                    decoration: BoxDecoration(
                      color: AppTheme.sand,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: ProductImage(
                      url: category.imageUrl,
                      name: category.name,
                      radius: 14,
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(12, 0, 12, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TrText(
                      category.name,
                      arabic: category.nameAr,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14.5,
                        color: AppTheme.ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      context.l10n.productCount(category.productCount),
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: AppTheme.muted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
