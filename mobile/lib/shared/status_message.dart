import 'package:flutter/material.dart';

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
