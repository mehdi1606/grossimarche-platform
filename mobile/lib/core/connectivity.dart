import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Why the app cannot reach the shop, when it cannot.
enum Connection {
  /// A network, and the server answering on it.
  online,

  /// No network at all. The customer can act on this: move, turn wifi on, wait for a bar.
  offline,

  /// A perfectly good connection, and nothing at the other end. Not the customer's problem,
  /// and telling them to check their wifi would send them to reset a router for nothing.
  unreachable,
}

/// Whether the shop can be reached, and if not, whose problem it is.
///
/// Two sources, because one is not enough. The radio says whether a network exists -
/// instantly, and without asking anyone. It does not say whether Market Food answers over it:
/// a phone can sit on five bars of wifi while the server is down, the DNS is wrong, or the
/// captive portal has not been accepted, and a banner that reads "you are offline" then is a
/// lie that sends the customer to the router. So the API's own successes and transport
/// failures are folded in: any answer at all proves the shop is there, and a request that
/// never reaches it proves it is not.
///
/// [offline] outranks [unreachable]: with no network, nothing can be said about the server,
/// and the simpler explanation is the true one.
///
/// Optimistic at start-up. The first answer from the platform takes a moment, and accusing a
/// working phone of being offline for that moment is worse than being briefly wrong the
/// other way.
class ConnectionNotifier extends Notifier<Connection> {
  bool _hasNetwork = true;
  bool _serverAnswers = true;

  @override
  Connection build() {
    final connectivity = Connectivity();
    try {
      final subscription = connectivity.onConnectivityChanged.listen(
        (results) => _setNetwork(_online(results)),
        onError: (_) {},
      );
      ref.onDispose(subscription.cancel);
    } on Object {
      // No platform channel - a widget test, or a platform the plugin does not cover. The
      // app then behaves exactly as it did before any of this existed.
    }
    unawaited(_ask(connectivity));
    return Connection.online;
  }

  /// The stream reports changes; it does not open with the state at start-up.
  Future<void> _ask(Connectivity connectivity) async {
    try {
      _setNetwork(_online(await connectivity.checkConnectivity()));
    } on Object {
      // Unanswerable: keep the optimistic default rather than inventing an outage.
    }
  }

  void _setNetwork(bool hasNetwork) {
    _hasNetwork = hasNetwork;
    // A network coming back says nothing about the server yet, and the first request over it
    // will say so in a moment. Assuming the best avoids a stale "injoignable" on a phone that
    // has just walked back into wifi.
    if (hasNetwork) _serverAnswers = true;
    _publish();
  }

  /// A request reached the server and it answered - whatever it answered, including a refusal.
  /// Called from [ApiClient] on every response.
  void serverAnswered() {
    if (_serverAnswers) return;
    _serverAnswers = true;
    _publish();
  }

  /// A request never got an answer: no route, a dead host, a timeout. Called from [ApiClient]
  /// on transport failures only - a 500 means the server is there and broken, which is its
  /// own message on the screen rather than a banner about connections.
  void serverUnreachable() {
    if (!_serverAnswers) return;
    _serverAnswers = false;
    _publish();
  }

  /// Ask the platform again - what the button on a failed screen does, so the banner clears
  /// at the same moment the screen reloads rather than on the next request.
  Future<void> refresh() => _ask(Connectivity());

  void _publish() {
    final next = !_hasNetwork
        ? Connection.offline
        : (_serverAnswers ? Connection.online : Connection.unreachable);
    if (state != next) state = next;
  }

  static bool _online(List<ConnectivityResult> results) =>
      results.isNotEmpty &&
      results.any((result) => result != ConnectivityResult.none);
}

final connectionProvider = NotifierProvider<ConnectionNotifier, Connection>(
  ConnectionNotifier.new,
);
