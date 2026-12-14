import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/property_workspace_service.dart';
import '../services/seller_purchase_service.dart';
import 'auth_provider.dart';

final sellerPurchaseServiceProvider = Provider<SellerPurchaseService>((ref) => SellerPurchaseService(ref.read(apiClientProvider)));

final propertyWorkspaceServiceProvider = Provider<PropertyWorkspaceService>((ref) => PropertyWorkspaceService(ref.read(apiClientProvider)));
