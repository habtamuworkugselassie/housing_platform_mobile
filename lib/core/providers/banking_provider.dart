import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/banking_service.dart';
import 'auth_provider.dart';

final bankingServiceProvider = Provider<BankingService>((ref) => BankingService(ref.read(apiClientProvider)));
