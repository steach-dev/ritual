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
