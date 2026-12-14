import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/company_profile_service.dart';
import 'auth_provider.dart';

final companyProfileServiceProvider = Provider<CompanyProfileService>((ref) => CompanyProfileService(ref.read(apiClientProvider)));
