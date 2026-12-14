import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/construction_service.dart';
import 'auth_provider.dart';

final constructionServiceProvider = Provider<ConstructionService>((ref) => ConstructionService(ref.read(apiClientProvider)));
