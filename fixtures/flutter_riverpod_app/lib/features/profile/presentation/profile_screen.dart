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
