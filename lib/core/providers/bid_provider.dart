import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/bid_service.dart';
import 'auth_provider.dart';

final bidServiceProvider = Provider<BidService>((ref) => BidService(ref.read(apiClientProvider)));
