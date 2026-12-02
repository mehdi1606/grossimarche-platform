import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:market_food/core/connectivity.dart';

/// The radio half of this cannot be driven from a test - there is no platform channel here,
/// which the notifier handles by assuming the best. What can be driven, and is what the two
/// banners hang off, is what the API reports back.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  ProviderContainer container() {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    return c;
  }

  test('starts optimistic, with no platform to ask', () {
    expect(container().read(connectionProvider), Connection.online);
  });

  test('a request that never arrives makes the shop unreachable', () {
    final c = container();
    c.read(connectionProvider.notifier).serverUnreachable();
    expect(c.read(connectionProvider), Connection.unreachable);
  });

  test('any answer at all brings it back', () {
    final c = container();
    c.read(connectionProvider.notifier)
      ..serverUnreachable()
      ..serverAnswered();
    expect(c.read(connectionProvider), Connection.online);
  });

  test('repeating itself does not churn the state', () {
    final c = container();
    var changes = 0;
    c.listen(connectionProvider, (_, _) => changes++);
    final notifier = c.read(connectionProvider.notifier)
      ..serverUnreachable()
      ..serverUnreachable()
      ..serverUnreachable();
    notifier.serverAnswered();
    // Down once, up once - not six rebuilds of every screen watching this.
    expect(changes, 2);
  });
}
