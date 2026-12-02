import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/i18n/language.dart';
import '../../../core/i18n/tr_text.dart';
import '../../../shared/cart_button.dart';
import '../data/catalogue_models.dart';
import 'widgets/aisle_body.dart';
import 'widgets/aisle_toolbar.dart';

/// One aisle on its own screen, pushed from somewhere that is already about a category - the
/// name over a product, a notification, a link.
///
/// The rail screen is where a customer walks the shop; this is where they land when they
/// arrive at one aisle in particular, and it carries the same search and sort so the two never
/// feel like different catalogues.
class CategoryProductsScreen extends ConsumerStatefulWidget {
  const CategoryProductsScreen({super.key, required this.category});

  final Category category;

  @override
  ConsumerState<CategoryProductsScreen> createState() =>
      _CategoryProductsScreenState();
}

class _CategoryProductsScreenState
    extends ConsumerState<CategoryProductsScreen> {
  final _search = TextEditingController();
  Timer? _debounce;
  String _query = '';
  ProductSort _sort = ProductSort.newest;

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _onSearchChanged(String value) {
    setState(() {}); // the clear button
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () async {
      // Arabic is searched in French: the catalogue is written in French.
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
      body: Column(
        children: [
          AisleToolbar(
            controller: _search,
            onChanged: _onSearchChanged,
            onClear: _clearSearch,
            sort: _sort,
            onSort: (sort) => setState(() => _sort = sort),
            hint: l10n.aisleSearchHint(widget.category.name),
          ),
          Expanded(
            child: AisleBody(
              categoryId: widget.category.id,
              query: _query,
              sort: _sort,
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
            ),
          ),
        ],
      ),
    );
  }
}
