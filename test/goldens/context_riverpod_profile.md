# Ritual context pack

## Goal

show the profile avatar on the profile screen

## Project rules

- Never edit generated files: **/*.g.dart, **/*.freezed.dart, **/*.gr.dart, **/*.mocks.dart
- New public API needs tests.

## Related files

### lib/features/profile/data/profile_repository.dart

```dart
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/profile.dart';

class ProfileRepository {
  Future<Profile> fetch() async => const Profile(name: 'Ada Lovelace');
}

final profileRepositoryProvider = Provider<ProfileRepository>(
  (ref) => ProfileRepository(),
);

final profileProvider = FutureProvider<Profile>(
  (ref) => ref.watch(profileRepositoryProvider).fetch(),
);
```

### lib/features/profile/presentation/profile_screen.dart

```dart
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/profile_repository.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(profileProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: Center(
        child: switch (profile) {
          AsyncData(:final value) => Text(
            value.name,
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          AsyncError() => const Text('Could not load profile'),
          _ => const CircularProgressIndicator(),
        },
      ),
    );
  }
}
```

### lib/features/profile/domain/profile.dart

```dart
import 'package:freezed_annotation/freezed_annotation.dart';

part 'profile.freezed.dart';

@freezed
abstract class Profile with _$Profile {
  const factory Profile({required String name, String? avatarUrl}) = _Profile;
}
```

### test/features/profile/profile_screen_test.dart

```dart
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod_app/features/profile/presentation/profile_screen.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('shows the profile name once loaded', (tester) async {
    await tester.pumpWidget(
      const ProviderScope(child: MaterialApp(home: ProfileScreen())),
    );
    await tester.pumpAndSettle();
    expect(find.text('Ada Lovelace'), findsOneWidget);
  });
}
```
