import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/reservation_service.dart';
import 'auth_provider.dart';

final reservationServiceProvider = Provider<ReservationService>((ref) => ReservationService(ref.read(apiClientProvider)));

final reservationStoreProvider = Provider<ReservationStore>((ref) => ReservationStore(ref.read(secureStorageProvider)));
