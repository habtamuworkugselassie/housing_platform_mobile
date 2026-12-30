import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/join_request_service.dart';
import 'auth_provider.dart';

final joinRequestServiceProvider = Provider<JoinRequestService>((ref) => JoinRequestService(ref.read(apiClientProvider)));

/// The signed-in user's own pending request to join a company, or null when there is none.
/// Someone with a pending request is read-only across the workspace until a company admin approves.
final myJoinRequestProvider = FutureProvider<JoinRequest?>((ref) async {
  final userId = ref.watch(authProvider.select((s) => s.user?.userId));
  if (userId == null) return null;
  try {
    return await ref.read(joinRequestServiceProvider).mine();
  } catch (_) {
    return null;
  }
});
