import '../models/user_profile.dart';
import 'sample_service.dart';

abstract interface class ProfileService implements DataSource {
  Future<UserProfile> loadProfile();
}

class SampleProfileService implements ProfileService {
  const SampleProfileService({this.delay = const Duration(milliseconds: 200)});

  final Duration delay;

  @override
  bool get isSample => true;

  @override
  Future<UserProfile> loadProfile() async {
    await Future<void>.delayed(delay);
    return const UserProfile(firstName: 'Aina');
  }
}
