import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/seller_model.dart';
import '../services/my_organization_service.dart';
import '../services/seller_service.dart';
import 'auth_provider.dart';

final sellerServiceProvider = Provider<SellerService>((ref) => SellerService(ref.read(apiClientProvider)));

final myOrganizationServiceProvider = Provider<MyOrganizationService>((ref) => MyOrganizationService(ref.read(apiClientProvider)));

/// The organization the signed-in person manages; null when signed out or when there is none.
/// Read again when someone else signs in.
final myOrganizationProvider = FutureProvider<MyOrganization?>((ref) async {
  final userId = ref.watch(authProvider.select((s) => s.user?.userId));
  if (userId == null) return null;
  return ref.read(myOrganizationServiceProvider).mine();
});
