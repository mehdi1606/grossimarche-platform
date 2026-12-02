import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/i18n/language.dart';
import '../../../core/i18n/tr_text.dart';
import '../../../core/navigation.dart';
import '../../../core/theme.dart';
import '../../orders/ui/order_status_chip.dart';
import '../data/alert_store.dart';
import 'alerts_provider.dart';

/// What moved while the customer was away, at the top of the home screen.
///
/// This app cannot ring a phone lying in a pocket - that needs Google's delivery service, and
/// the shop runs without it. What it can do is notice, the moment the app is opened, that an
/// order moved or a new basket went up, and say so before the customer goes looking. For
/// somebody who opens the shop every morning, that is most of what the notification was for.
///
/// Not drawn at all when there is nothing to say, which is most days.
class AlertsCard extends ConsumerWidget {
  const AlertsCard({super.key});

  /// Beyond this the card stops being a notice and becomes a screen. The tab badges carry
  /// the rest of the count.
  static const _shown = 3;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final alerts = ref.watch(alertsProvider);
    if (alerts.isEmpty) return const SizedBox.shrink();
    final l10n = context.l10n;
    final shown = alerts.take(_shown).toList(growable: false);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 16),
      child: Material(
        color: AppTheme.forest50,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: AppTheme.forest100),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(14, 10, 6, 2),
              child: Row(
                children: [
                  Container(
                    width: 7,
                    height: 7,
                    decoration: const BoxDecoration(
                      color: AppTheme.danger,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      l10n.alertsTitle,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.3,
                        color: AppTheme.emeraldDark,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () =>
                        ref.read(alertsProvider.notifier).allRead(),
                    icon: const Icon(Icons.close, size: 18),
                    color: AppTheme.muted,
                    tooltip: l10n.alertsDismiss,
                    visualDensity: VisualDensity.compact,
                  ),
                ],
              ),
            ),
            for (final alert in shown)
              _Row(
                alert: alert,
                onTap: () {
                  ref.read(alertsProvider.notifier).oneRead(alert);
                  switch (alert.kind) {
                    case AlertKind.order:
                      openOrder(alert.id);
                    case AlertKind.offer:
                      openOffer(alert.id);
                  }
                },
              ),
            if (alerts.length > _shown)
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 2, 14, 12),
                child: Text(
                  l10n.alertsMore(alerts.length - _shown),
                  style: const TextStyle(fontSize: 12, color: AppTheme.muted),
                ),
              )
            else
              const SizedBox(height: 6),
          ],
        ),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.alert, required this.onTap});

  final Alert alert;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final isOrder = alert.kind == AlertKind.order;

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(14, 8, 10, 8),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: const BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
              ),
              child: Icon(
                isOrder
                    ? Icons.receipt_long_outlined
                    : Icons.local_offer_outlined,
                size: 18,
                color: AppTheme.emeraldDark,
              ),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isOrder
                        ? l10n.alertOrderMoved(alert.title)
                        : l10n.alertNewOffer,
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.ink,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 1),
                  // The order's new standing, or the basket's name as the shop wrote it -
                  // its own Arabic where there is one, the translator otherwise.
                  if (isOrder)
                    Text(
                      alert.status?.text(l10n) ?? '',
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppTheme.muted,
                      ),
                    )
                  else
                    TrText(
                      alert.title,
                      arabic: alert.titleAr,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppTheme.muted,
                      ),
                    ),
                ],
              ),
            ),
            const Icon(
              Icons.chevron_right,
              size: 20,
              color: AppTheme.emeraldDark,
            ),
          ],
        ),
      ),
    );
  }
}
