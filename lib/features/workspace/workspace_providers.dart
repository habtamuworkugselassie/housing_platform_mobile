import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers/auth_provider.dart';
import '../../core/providers/join_request_provider.dart';
import '../../core/providers/seller_provider.dart';
import 'workspace_access.dart';

/// What the signed-in person may see in the company workspace; null when signed out.
///
/// The roles are known at once; the organization arrives with `GET /organizations/mine`. Until
/// it does (or if it cannot be read) the account counts as having none, so a seller still gets
/// the Sell group and a plain buyer gets nothing.
final workspaceAccessProvider = Provider<WorkspaceAccess?>((ref) {
  final user = ref.watch(authProvider).user;
  if (user == null) return null;
  final org = ref.watch(myOrganizationProvider).valueOrNull;
  final pending = ref.watch(myJoinRequestProvider).valueOrNull != null;
  return WorkspaceAccess(roles: user.roles, isAdmin: user.isAdmin, hasOrganization: org != null, orgType: org?.type, pending: pending);
});
