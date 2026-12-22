import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:housing_platform_mobile/core/models/purchase_model.dart';
import 'package:housing_platform_mobile/core/network/api_client.dart';
import 'package:housing_platform_mobile/core/network/api_exceptions.dart';
import 'package:housing_platform_mobile/core/providers/purchase_provider.dart';
import 'package:housing_platform_mobile/core/services/purchase_service.dart';
import 'package:housing_platform_mobile/features/purchase/screens/purchase_order_detail_screen.dart';

import '../workspace/property_fakes.dart';

class _Purchases extends PurchaseService {
  _Purchases() : super(ApiClient());

  Object? agreementFailure;

  @override
  Future<PurchaseOrder> getById(String id) async => receivedOrder(id: id, pendingSignatures: 1).order;

  @override
  Future<PurchaseBalance> getBalance(String orderId) async => throw const ApiException('No balance yet.');

  @override
  Future<List<PropertyDocumentItem>> orderDocuments(String orderId) async => const [];

  @override
  Future<PurchaseAgreement> getAgreement(String orderId, String agreementId) async {
    if (agreementFailure != null) throw agreementFailure!;
    return PurchaseAgreement.fromJson({
      'id': agreementId,
      'templateId': 't1',
      'title': 'Promise to purchase',
      'templateVersion': 2,
      'status': 'PENDING_BUYER_SIGNATURE',
      'providerName': 'Sunrise Homes',
      'contentHash': 'abc123',
      'content': '# Promise to purchase\n\nThe buyer promises to buy.',
    });
  }
}

void main() {
  testWidgets('an agreement that cannot be opened says so, and opens once it can', (tester) async {
    tester.view.physicalSize = const Size(1080, 6400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    final purchases = _Purchases()..agreementFailure = const ApiException('The agreement is being prepared.');
    await tester.pumpWidget(ProviderScope(
      overrides: [purchaseServiceProvider.overrideWithValue(purchases)],
      child: const MaterialApp(home: PurchaseOrderDetailScreen(orderId: 'po1')),
    ));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Review & sign'), findsOneWidget);

    await tester.tap(find.text('Review & sign'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(tester.takeException(), isNull);
    expect(find.text('The agreement is being prepared.'), findsOneWidget);

    purchases.agreementFailure = null;
    await tester.tap(find.text('Review & sign'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Sign agreement'), findsWidgets);
  });
}
