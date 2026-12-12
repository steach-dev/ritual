import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recipes_app/features/favorites/application/favorites_notifier.dart';

void main() {
  test('toggle adds and removes', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final favorites = container.read(favoritesProvider.notifier)
      ..toggle('r1')
      ..toggle('r2')
      ..toggle('r1');
    expect(favorites.state, {'r2'});
  });
}
