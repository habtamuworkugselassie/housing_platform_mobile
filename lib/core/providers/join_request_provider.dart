import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/join_request_service.dart';
import 'auth_provider.dart';

final joinRequestServiceProvider = Provider<JoinRequestService>((ref) => JoinRequestService(ref.read(apiClientProvider)));

/// The signed-in user's own pending request to join a company, or null when there is none.
/// Someone with a pending request is read-only across the workspace until a company admin approves.
final myJoinRequestProvider = FutureProvider<JoinRequest?>((ref) async {
  // Asked again whenever the app comes back to the front, so an approval given meanwhile opens
  // the workspace without a restart (the workspace's pull-to-refresh asks again too).
  final lifecycle = AppLifecycleListener(onResume: ref.invalidateSelf);
  ref.onDispose(lifecycle.dispose);
  final userId = ref.watch(authProvider.select((s) => s.user?.userId));
  if (userId == null) return null;
  try {
    return await ref.read(joinRequestServiceProvider).mine();
  } catch (_) {
    return null;
  }
});

/// Whether the workspace is read-only for this account: it has a pending join request, or that is
/// not known yet (the first answer has not arrived), so no action shows before the server would
/// refuse it. While it is asked again the last answer stands.
final membershipReadOnlyProvider = Provider<bool>((ref) {
  final pending = ref.watch(myJoinRequestProvider);
  return pending.valueOrNull != null || !pending.hasValue;
});
