import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/connectivity.dart';
import '../core/i18n/language.dart';
import '../core/theme.dart';

/// A strip across the top of every screen while the phone has no network.
///
/// Wrapped around the whole app rather than placed on each screen: losing signal is not a
/// property of the catalogue or of the cart, and a customer who walks into a cold store must
/// be told once, wherever they happen to be standing - not left to deduce it from a screen
/// that quietly stops loading.
///
/// It takes the status bar's space while it is there and gives it back when it goes, so the
/// screen underneath never pays for it twice.
class OfflineBanner extends ConsumerWidget {
  const OfflineBanner({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final connection = ref.watch(connectionProvider);
    final showing = connection != Connection.online;

    return Column(
      children: [
        AnimatedSize(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
          alignment: Alignment.topCenter,
          child: showing
              ? _Strip(connection: connection)
              : const SizedBox(width: double.infinity),
        ),
        Expanded(
          // The strip sits in the status bar's padding, so the screens below must not add it
          // again - without this every page jumps down by the height of the notch.
          child: MediaQuery.removePadding(
            context: context,
            removeTop: showing,
            child: child,
          ),
        ),
      ],
    );
  }
}

class _Strip extends StatelessWidget {
  const _Strip({required this.connection});

  final Connection connection;

  @override
  Widget build(BuildContext context) {
    // Two different problems, said differently. Telling somebody on full signal that they are
    // offline sends them to reset a router that is working perfectly.
    final offline = connection == Connection.offline;

    return Material(
      color: AppTheme.ink,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                offline ? Icons.wifi_off_rounded : Icons.cloud_off_outlined,
                size: 16,
                color: AppTheme.brassLight,
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  offline
                      ? context.l10n.offlineBanner
                      : context.l10n.unreachableBanner,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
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
