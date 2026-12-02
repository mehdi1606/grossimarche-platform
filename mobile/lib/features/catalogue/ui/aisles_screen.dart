import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/i18n/language.dart';
import '../../../core/i18n/tr_text.dart';
import '../../../core/theme.dart';
import '../../../shared/cart_button.dart';
import '../../../shared/skeleton.dart';
import '../../../shared/status_message.dart';
import '../data/catalogue_models.dart';
import 'catalogue_providers.dart';
import 'widgets/aisle_body.dart';
import 'widgets/aisle_toolbar.dart';
import 'widgets/category_visual.dart';

/// The shop by aisle: every category down one side, its products beside it.
///
/// This replaces a grid of category cards that pushed a screen per aisle. The difference is
/// what it costs to change your mind: there, two taps and a lost scroll position; here, one
/// tap, and the aisle you came from is still on screen. It is the layout a market app has
/// trained everyone on - Jumia, Carrefour, Marjane all put the aisles in a rail - and for a
/// buyer restocking forty references it is the difference between walking the shop and
/// repeatedly leaving it.
///
/// In Arabic the whole thing mirrors: the rail moves to the right edge, where a right-handed
/// reader starts, because the [Row] is laid out start-to-end rather than left-to-right.
class AislesScreen extends ConsumerStatefulWidget {
  const AislesScreen({super.key});

  @override
  ConsumerState<AislesScreen> createState() => _AislesScreenState();
}

class _AislesScreenState extends ConsumerState<AislesScreen> {
  final _search = TextEditingController();
  Timer? _debounce;

  /// The aisle the customer chose, or null until they have chosen one - the first category
  /// then stands in, resolved at build time so a reordered catalogue cannot leave this
  /// pointing at an aisle that is no longer there.
  String? _selected;

  /// What the toolbar is filtering by, in French and already debounced.
  String _query = '';
  ProductSort _sort = ProductSort.newest;

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  /// Wait for the typing to stop, then translate, then ask - as the home tab does.
  ///
  /// The catalogue is written in French, so "زيت" matches nothing as typed; it goes through
  /// the shop's translator first, and the words are searched as they are if that fails.
  void _onSearchChanged(String value) {
    setState(() {}); // the clear button
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () async {
      final query = await ref.read(contentTranslatorProvider).toFrench(value);
      if (!mounted || _search.text != value) return;
      setState(() => _query = query);
    });
  }

  void _clearSearch() {
    _debounce?.cancel();
    _search.clear();
    setState(() => _query = '');
  }

  void _select(Category category) {
    if (category.id == _selected) return;
    // A search typed for one aisle means nothing in the next, and leaving it on would open
    // the new aisle on an empty result.
    _debounce?.cancel();
    _search.clear();
    setState(() {
      _selected = category.id;
      _query = '';
    });
  }

  @override
  Widget build(BuildContext context) {
    final categories = ref.watch(categoriesProvider);
    final l10n = context.l10n;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: categories.when(
          loading: () => Column(
            children: [
              _Header(title: l10n.tabCatalogue, detail: null),
              Expanded(
                child: Row(
                  children: [
                    const SizedBox(
                      width: _railWidth,
                      child: ColoredBox(
                        color: AppTheme.sand,
                        child: AisleRailSkeleton(),
                      ),
                    ),
                    const Expanded(
                      child: ProductGridSkeleton(
                        padding: EdgeInsets.fromLTRB(12, 16, 12, 0),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          error: (e, _) => Column(
            children: [
              _Header(title: l10n.tabCatalogue, detail: null),
              Expanded(
                child: LoadFailureMessage(
                  title: l10n.catalogueUnavailable,
                  detail: '$e',
                  onRetry: () => ref.invalidate(categoriesProvider),
                ),
              ),
            ],
          ),
          data: (list) {
            if (list.isEmpty) {
              return Column(
                children: [
                  _Header(title: l10n.tabCatalogue, detail: null),
                  Expanded(
                    child: StatusMessage(
                      icon: Icons.category_outlined,
                      title: l10n.noCategories,
                      detail: l10n.catalogueEmpty,
                      onRetry: () => ref.invalidate(categoriesProvider),
                    ),
                  ),
                ],
              );
            }

            final current =
                list.where((c) => c.id == _selected).firstOrNull ?? list.first;

            return Column(
              children: [
                _Header(
                  title: current.name,
                  arabicTitle: current.nameAr,
                  detail: l10n.productCount(current.productCount),
                ),
                Expanded(
                  child: Row(
                    children: [
                      SizedBox(
                        width: _railWidth,
                        child: ColoredBox(
                          color: AppTheme.sand,
                          child: ListView.builder(
                            padding: const EdgeInsets.only(bottom: 20),
                            itemCount: list.length,
                            itemBuilder: (context, i) => _RailItem(
                              category: list[i],
                              selected: list[i].id == current.id,
                              onTap: () => _select(list[i]),
                            ),
                          ),
                        ),
                      ),
                      Expanded(
                        child: Column(
                          children: [
                            AisleToolbar(
                              controller: _search,
                              onChanged: _onSearchChanged,
                              onClear: _clearSearch,
                              sort: _sort,
                              onSort: (sort) => setState(() => _sort = sort),
                              hint: l10n.aisleSearchHint(current.name),
                            ),
                            Expanded(
                              child: AisleBody(
                                // The key is what makes a tap on another aisle a new list
                                // rather than the same one reloading: the search and the
                                // paging start clean instead of carrying over.
                                key: ValueKey(current.id),
                                categoryId: current.id,
                                query: _query,
                                sort: _sort,
                                padding: const EdgeInsets.fromLTRB(
                                  12,
                                  4,
                                  12,
                                  0,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// Wide enough for a 36 px pictogram and two lines of a category's name, narrow enough to
/// leave two product columns beside it on a 360 dp phone.
const double _railWidth = 84;

class _Header extends StatelessWidget {
  const _Header({required this.title, required this.detail, this.arabicTitle});

  final String title;
  final String? arabicTitle;
  final String? detail;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsetsDirectional.fromSTEB(16, 10, 8, 2),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                context.l10n.categoriesSubtitle,
                style: AppTheme.eyebrow.copyWith(fontSize: 10),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 3),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Flexible(
                    child: TrText(
                      title,
                      arabic: arabicTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTheme.display(context, size: 22),
                    ),
                  ),
                  if (detail != null) ...[
                    const SizedBox(width: 8),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 2),
                      child: Text(
                        detail!,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppTheme.muted,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
        const CartButton(),
      ],
    ),
  );
}

/// One aisle in the rail.
///
/// Selected, it takes the page's cream and the right pane's edge disappears, so the aisle and
/// its products read as one surface - the rail's sand is what draws the line, which is why
/// there is no divider between them.
class _RailItem extends StatelessWidget {
  const _RailItem({
    required this.category,
    required this.selected,
    required this.onTap,
  });

  final Category category;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: selected ? AppTheme.cream : Colors.transparent,
    child: InkWell(
      onTap: onTap,
      child: SizedBox(
        height: 86,
        child: Row(
          children: [
            // The marker on the leading edge: in Arabic the rail is on the right, and this
            // moves to the right edge of the tile with it.
            Container(
              width: 3,
              height: double.infinity,
              color: selected ? AppTheme.emeraldDark : Colors.transparent,
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 5,
                  vertical: 10,
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    SizedBox(
                      width: 36,
                      height: 36,
                      child: CategoryVisual(
                        name: category.name,
                        imageUrl: category.imageUrl,
                        icon: category.icon,
                        radius: 11,
                        iconSize: 21,
                        background: selected
                            ? AppTheme.forest100
                            : Colors.white,
                        foreground: selected
                            ? AppTheme.emeraldDark
                            : AppTheme.ink700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    TrText(
                      category.name,
                      arabic: category.nameAr,
                      maxLines: 2,
                      textAlign: TextAlign.center,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10.5,
                        height: 1.15,
                        fontWeight: selected
                            ? FontWeight.w700
                            : FontWeight.w500,
                        color: selected
                            ? AppTheme.emeraldDark
                            : AppTheme.ink700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
