import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/developer_tender_service.dart';
import 'auth_provider.dart';

final developerTenderServiceProvider = Provider<DeveloperTenderService>((ref) => DeveloperTenderService(ref.read(apiClientProvider)));

final bidSettingsServiceProvider = Provider<BidSettingsService>((ref) => BidSettingsService(ref.read(apiClientProvider)));
