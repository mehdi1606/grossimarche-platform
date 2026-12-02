import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/connectivity.dart';
import '../core/i18n/language.dart';
import '../core/i18n/tr_text.dart';
import '../core/theme.dart';

/// Nothing to show, and why - an empty catalogue, a search that found nothing, a server that
/// could not be reached.
///
/// One widget for all three so the app never has two ways of saying "there is nothing here":
/// a disc with an icon, a heading, the reason underneath, and a way out when there is one.
/// [detail] often carries the server's own sentence, which is why it goes through [TrText].
class StatusMessage extends StatelessWidget {
  const StatusMessage({
    super.key,
    required this.icon,
    required this.title,
    required this.detail,
    this.onRetry,
    this.retryLabel,
  });

  final IconData icon;
  final String title;
  final String detail;
  final VoidCallback? onRetry;
  final String? retryLabel;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(32),
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          width: 72,
          height: 72,
          decoration: const BoxDecoration(
            color: AppTheme.sand,
            shape: BoxShape.circle,
          ),
          child: Icon(icon, size: 32, color: AppTheme.muted),
        ),
        const SizedBox(height: 14),
        Text(title, style: AppTheme.display(context, size: 19)),
        const SizedBox(height: 6),
        TrText(
          detail,
          textAlign: TextAlign.center,
          style: const TextStyle(color: AppTheme.muted),
        ),
        if (onRetry != null) ...[
          const SizedBox(height: 18),
          OutlinedButton(
            onPressed: onRetry,
            child: Text(retryLabel ?? context.l10n.retry),
          ),
        ],
      ],
    ),
  );
}

/// A load that failed inside a card, where the centred block below would be out of place:
/// the profile strip, the address list, the picker on the checkout. One line, and a way to
/// try again - but the same rule about whose fault it is.
class InlineFailure extends ConsumerWidget {
  const InlineFailure({super.key, this.onRetry});

  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final offline = ref.watch(connectionProvider) == Connection.offline;
    final l10n = context.l10n;

    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(14, 10, 6, 10),
      child: Row(
        children: [
          Icon(
            offline ? Icons.wifi_off_rounded : Icons.cloud_off_outlined,
            size: 18,
            color: AppTheme.muted,
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              offline ? l10n.offlineTitle : l10n.loadFailed,
              style: const TextStyle(color: AppTheme.muted, fontSize: 13),
            ),
          ),
          if (onRetry != null)
            TextButton(
              onPressed: () {
                ref.read(connectionProvider.notifier).refresh();
                onRetry!();
              },
              child: Text(l10n.refresh),
            ),
        ],
      ),
    );
  }
}

/// What a screen shows when a load failed.
///
/// Which sentence depends on whose problem it is. With no network the phone is at fault and
/// the customer can do something about it - move, turn wifi on, wait for a bar - so it says
/// so plainly. With a network, the connection is theirs and working, and blaming their wifi
/// for a server that will not answer sends them to reset a router for nothing: the server's
/// own sentence is shown instead.
///
/// The button re-asks the platform as well as reloading, so the strip at the top of the app
/// clears in the same breath as the screen fills.
class LoadFailureMessage extends ConsumerWidget {
  const LoadFailureMessage({
    super.key,
    required this.title,
    required this.detail,
    this.onRetry,
  });

  /// Used only when there IS a connection - offline has its own wording.
  final String title;
  final String detail;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Only a missing network gets the "check your wifi" wording. A server that will not
    // answer over a working connection is said plainly on the banner above and left to the
    // server's own sentence here.
    final hasNetwork = ref.watch(connectionProvider) != Connection.offline;

    void retry() {
      ref.read(connectionProvider.notifier).refresh();
      onRetry?.call();
    }

    if (hasNetwork) {
      return StatusMessage(
        icon: Icons.cloud_off_outlined,
        title: title,
        detail: detail,
        onRetry: onRetry == null ? null : retry,
      );
    }

    return StatusMessage(
      icon: Icons.wifi_off_rounded,
      title: context.l10n.offlineTitle,
      detail: context.l10n.offlineDetail,
      onRetry: onRetry == null ? null : retry,
      retryLabel: context.l10n.refresh,
    );
  }
}
