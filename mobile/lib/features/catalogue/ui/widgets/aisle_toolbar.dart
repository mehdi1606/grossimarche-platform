import 'package:flutter/material.dart';

import '../../../../core/i18n/language.dart';
import '../../../../core/theme.dart';
import '../../data/catalogue_models.dart';

/// Search and sort, for one aisle.
///
/// The home tab has had both since the beginning and the aisles had neither, which made
/// walking the shop the weaker of the two ways to find something - a buyer in a category of
/// ninety references could not ask for the cheapest, or look for "basmati" among them. These
/// controls act on the aisle alone and leave the home tab's own filter untouched.
class AisleToolbar extends StatelessWidget {
  const AisleToolbar({
    super.key,
    required this.controller,
    required this.onChanged,
    required this.onClear,
    required this.sort,
    required this.onSort,
    required this.hint,
  });

  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;
  final ProductSort sort;
  final ValueChanged<ProductSort> onSort;

  /// Names the aisle being searched: "Chercher dans Huiles". A hint that says where it looks
  /// is worth more than one that says "search".
  final String hint;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(12, 10, 12, 6),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: controller,
              onChanged: onChanged,
              textInputAction: TextInputAction.search,
              style: const TextStyle(fontSize: 14),
              decoration: InputDecoration(
                hintText: hint,
                hintStyle: const TextStyle(fontSize: 13, color: AppTheme.muted),
                isDense: true,
                prefixIcon: const Icon(Icons.search, size: 20),
                prefixIconConstraints: const BoxConstraints(
                  minWidth: 38,
                  minHeight: 38,
                ),
                suffixIcon: controller.text.isEmpty
                    ? null
                    : IconButton(
                        iconSize: 18,
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(Icons.close),
                        onPressed: onClear,
                      ),
                contentPadding: const EdgeInsets.symmetric(vertical: 12),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Container(
            width: 44,
            height: 44,
            decoration: AppTheme.card(radius: 12),
            child: PopupMenuButton<ProductSort>(
              tooltip: l10n.sortLabel,
              icon: Icon(
                Icons.swap_vert,
                size: 21,
                // The icon turns brass once the aisle is no longer in its natural order, so a
                // short list is never a mystery.
                color: sort == ProductSort.newest
                    ? AppTheme.ink
                    : AppTheme.brass,
              ),
              onSelected: onSort,
              itemBuilder: (context) => [
                for (final option in ProductSort.values)
                  CheckedPopupMenuItem(
                    value: option,
                    checked: option == sort,
                    child: Text(_label(l10n, option)),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static String _label(AppLocalizations l10n, ProductSort sort) =>
      switch (sort) {
        ProductSort.newest => l10n.sortNewest,
        ProductSort.priceAsc => l10n.sortPriceAsc,
        ProductSort.priceDesc => l10n.sortPriceDesc,
        ProductSort.alphabetical => l10n.sortName,
      };
}
