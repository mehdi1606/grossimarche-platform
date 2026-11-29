import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/i18n/language.dart';
import '../../../core/i18n/tr_text.dart';
import '../../../core/theme.dart';
import '../../../shared/dates.dart';
import '../../../shared/money.dart';
import '../../account/data/account_repository.dart';
import '../../account/ui/account_screen.dart';
import '../../info/ui/info_screens.dart';
import '../data/order_models.dart';
import 'invoice_actions.dart';
import 'order_status_chip.dart';

/// The invoice, laid out the way the website lays it out.
///
/// Same document, same order of information: what it is and who issued it, then when / which
/// number / for whom, then the lines, then the totals in their own box. A merchant comparing
/// the copy on their phone with the copy a customer opened in a browser has to be reading the
/// same page - two designs for one invoice is how an argument about an amount starts.
///
/// The PDF the server generates stays the document of record; this is the same thing on
/// screen, and the buttons at the bottom are the ones that fetch and send it.
class InvoiceScreen extends ConsumerWidget {
  const InvoiceScreen({super.key, required this.order});

  final OrderDetail order;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    // Best effort: the invoice is readable without the customer block, so a profile that has
    // not loaded yet must not hold up the document.
    final profile = ref.watch(profileProvider).value;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.invoiceTitle)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: AppTheme.card(radius: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _Header(order: order),
                const Divider(height: 28, color: AppTheme.line),
                _Meta(order: order, profile: profile),
                const SizedBox(height: 20),
                _Lines(order: order),
                const SizedBox(height: 18),
                _Totals(order: order),
              ],
            ),
          ),
          const SizedBox(height: 16),
          InvoiceActions(order: order),
        ],
      ),
    );
  }
}

/// What the document is, and who issued it.
class _Header extends StatelessWidget {
  const _Header({required this.order});

  final OrderDetail order;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.invoiceTitle.toUpperCase(),
                style: AppTheme.display(context, size: 22),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Text(
                    l10n.invoiceStatusLabel,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppTheme.muted,
                    ),
                  ),
                  const SizedBox(width: 6),
                  OrderStatusChip(status: order.status),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        // The stacked mark, as on the website's invoice: this is the one page that leaves the
        // shop, so it carries the full logo rather than a wordmark.
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Image.asset(
                'assets/icon/app_icon.png',
                width: 46,
                height: 46,
                cacheWidth: 138,
                filterQuality: FilterQuality.medium,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              [
                l10n.contactAddressLine1,
                l10n.contactAddressLine2,
                ShopContact.phone,
                ShopContact.email,
              ].join('\n'),
              textAlign: TextAlign.end,
              style: const TextStyle(
                fontSize: 10.5,
                height: 1.45,
                color: AppTheme.muted,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// When, which number, and for whom.
class _Meta extends StatelessWidget {
  const _Meta({required this.order, required this.profile});

  final OrderDetail order;
  final Profile? profile;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;

    Widget block(String label, Widget value, {CrossAxisAlignment? align}) =>
        Column(
          crossAxisAlignment: align ?? CrossAxisAlignment.start,
          children: [
            Text(label.toUpperCase(), style: AppTheme.eyebrow),
            const SizedBox(height: 4),
            value,
          ],
        );

    const small = TextStyle(fontSize: 12, height: 1.45, color: AppTheme.ink700);

    final customer = [
      if (profile?.businessName case final String name when name.isNotEmpty)
        name,
      if (profile?.fullName case final String name when name.isNotEmpty) name,
      if (profile?.phone case final String phone when phone.isNotEmpty) phone,
      if (profile?.email case final String mail when mail.isNotEmpty) mail,
      if (order.address case final String address) address,
    ].join('\n');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: block(
                l10n.invoiceDate,
                Text(Dates.day(context, order.createdAt), style: small),
              ),
            ),
            Expanded(
              child: block(
                l10n.invoiceNumber,
                Text(
                  order.number,
                  textDirection: TextDirection.ltr,
                  style: small.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ],
        ),
        if (customer.isNotEmpty) ...[
          const SizedBox(height: 14),
          block(l10n.invoiceBillTo, Text(customer, style: small)),
        ],
      ],
    );
  }
}

/// The lines, as the website's table: number, product, quantity, unit price, amount.
class _Lines extends StatelessWidget {
  const _Lines({required this.order});

  final OrderDetail order;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    const head = TextStyle(
      fontSize: 10.5,
      fontWeight: FontWeight.w700,
      letterSpacing: 0.4,
      color: AppTheme.muted,
    );
    const cell = TextStyle(fontSize: 12, color: AppTheme.ink700);

    Widget pad(
      Widget child, {
      AlignmentGeometry align = AlignmentDirectional.centerStart,
    }) => Align(
          alignment: align,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 9),
            child: child,
          ),
        );

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        border: Border.all(color: AppTheme.line),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Table(
        // The product name takes what the numbers do not: on a phone the amounts must never
        // wrap, and a long name wrapping onto two lines is normal.
        columnWidths: const {
          0: FixedColumnWidth(30),
          1: FlexColumnWidth(),
          2: IntrinsicColumnWidth(),
          3: IntrinsicColumnWidth(),
          4: IntrinsicColumnWidth(),
        },
        defaultVerticalAlignment: TableCellVerticalAlignment.middle,
        children: [
          TableRow(
            decoration: const BoxDecoration(color: AppTheme.sand),
            children: [
              pad(Text(l10n.invoiceColNum.toUpperCase(), style: head)),
              pad(Text(l10n.invoiceColProduct.toUpperCase(), style: head)),
              pad(
                Text(l10n.invoiceColQty.toUpperCase(), style: head),
                align: Alignment.center,
              ),
              pad(
                Text(l10n.invoiceColPrice.toUpperCase(), style: head),
                align: Alignment.center,
              ),
              pad(
                Text(l10n.invoiceColAmount.toUpperCase(), style: head),
                align: AlignmentDirectional.centerEnd,
              ),
            ],
          ),
          for (final (i, line) in order.lines.indexed)
            TableRow(
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: AppTheme.line)),
              ),
              children: [
                pad(Text('${i + 1}', style: cell)),
                pad(TrText(line.name, style: cell)),
                pad(
                  Text(
                    '${line.quantity}',
                    style: cell.copyWith(fontWeight: FontWeight.w700),
                  ),
                  align: Alignment.center,
                ),
                pad(
                  Text(Money.of(line.unitPrice), style: cell),
                  align: Alignment.center,
                ),
                pad(
                  Text(
                    Money.of(line.lineTotal),
                    style: cell.copyWith(fontWeight: FontWeight.w800),
                  ),
                  align: AlignmentDirectional.centerEnd,
                ),
              ],
            ),
        ],
      ),
    );
  }
}

/// The totals, in their own box - the same four facts the website prints.
class _Totals extends StatelessWidget {
  const _Totals({required this.order});

  final OrderDetail order;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final discount = order.discountTotal + order.couponDiscount;

    Widget entry(String label, Widget value) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label.toUpperCase(), style: AppTheme.eyebrow),
        const SizedBox(height: 3),
        value,
      ],
    );

    const value = TextStyle(
      fontSize: 13,
      fontWeight: FontWeight.w600,
      color: AppTheme.ink700,
    );

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.sand,
        border: Border.all(color: AppTheme.line),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: entry(
                  l10n.invoicePaymentMethod,
                  Text(order.paymentMethod.text(l10n), style: value),
                ),
              ),
              Expanded(
                child: entry(
                  l10n.delivery,
                  order.deliveryFee > 0
                      ? Text(Money.of(order.deliveryFee), style: value)
                      : Text(
                          l10n.free,
                          style: value.copyWith(color: AppTheme.emeraldDark),
                        ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: entry(
                  l10n.invoiceDiscount,
                  Text(
                    discount > 0 ? '- ${Money.of(discount)}' : Money.of(0),
                    style: value,
                  ),
                ),
              ),
              Expanded(
                child: entry(
                  l10n.total,
                  Text(
                    Money.of(order.total),
                    style: const TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.emeraldDark,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
