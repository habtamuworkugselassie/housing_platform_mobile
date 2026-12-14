import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:housing_platform_mobile/core/models/banking_model.dart';
import 'package:housing_platform_mobile/core/models/seller_model.dart';
import 'package:housing_platform_mobile/core/network/api_client.dart';
import 'package:housing_platform_mobile/core/providers/banking_provider.dart';
import 'package:housing_platform_mobile/core/services/banking_service.dart';

import 'seller_fakes.dart';

LoanApplication loanApp({String id = 'a1000000-0000', String status = 'SUBMITTED', double amount = 2500000}) => LoanApplication.fromJson({
      'id': id,
      'buyerId': 'b9999999-0000',
      'creditProductId': 'p1',
      'requestedAmount': amount,
      'currency': 'ETB',
      'requestedTenureMonths': 240,
      'status': status,
      'purpose': 'Buy a 2-bedroom apartment in Bole',
      'createdAt': '2026-12-10T09:00:00',
    });

CreditProduct creditProduct({String id = 'p1', String name = 'Home loan', String? status = 'ACTIVE'}) => CreditProduct.fromJson({
      'id': id,
      'name': name,
      'description': 'For first homes',
      'productType': 'HOME_PURCHASE',
      'interestRate': 12.5,
      'minTenureMonths': 12,
      'maxTenureMonths': 300,
      'maxLoanToValueRatio': 0.8,
      'minLoanAmount': 100000,
      'maxLoanAmount': 5000000,
      'currency': 'ETB',
      'status': status,
    });

FinancingOffer financingOffer({String id = 'f1000000-0000', String status = 'ACTIVE', String? propertyId}) => FinancingOffer.fromJson({
      'id': id,
      'creditProductId': 'p1',
      'creditProductName': 'Home loan',
      'propertyId': propertyId,
      'specialInterestRate': 11,
      'status': status,
    });

/// Answers from memory and records every call; set [failure] to make the next writes fail.
class FakeBankingService extends BankingService {
  FakeBankingService() : super(ApiClient());

  Object? failure;

  /// Fails only once this many creates have succeeded (to test a partial multi-create).
  int? failCreateAfter;
  List<LoanApplication> loans = [loanApp(), loanApp(id: 'a2', status: 'UNDER_REVIEW'), loanApp(id: 'a3', status: 'APPROVED')];
  List<CreditProduct> products = [creditProduct()];
  List<FinancingOffer> offers = [financingOffer(), financingOffer(id: 'f2', status: 'PENDING_APPROVAL')];
  List<OfferTarget> propertyHits = const [
    OfferTarget(id: 'prop-1', name: 'Bole apartment', place: 'Addis Ababa, Ethiopia'),
    OfferTarget(id: 'prop-2', name: 'CMC villa', place: 'Addis Ababa, Ethiopia'),
  ];
  final List<String> calls = [];
  final List<Map<String, dynamic>> bodies = [];

  void _guard() {
    if (failure != null) throw failure!;
  }

  @override
  Future<BankProfile> myBank() async => const BankProfile(id: 'bank-1', name: 'Abyssinia Bank', status: 'APPROVED', email: 'loans@abyssinia.et');

  @override
  Future<List<LoanApplication>> loanApplications() async => [...loans];

  @override
  Future<LoanApplication?> startReview(String id) async {
    _guard();
    calls.add('review:$id');
    return null;
  }

  @override
  Future<LoanApplication?> approve(String id, LoanApproval body) async {
    _guard();
    calls.add('approve:$id');
    bodies.add(body.toJson());
    return null;
  }

  @override
  Future<LoanApplication?> reject(String id, String reason) async {
    _guard();
    calls.add('reject:$id:$reason');
    return null;
  }

  @override
  Future<List<CreditProduct>> creditProducts(String bankId) async => [...products];

  @override
  Future<void> createCreditProduct(String bankId, CreditProductRequest body) async {
    _guard();
    calls.add('createProduct:$bankId');
    bodies.add(body.toJson());
  }

  @override
  Future<void> updateCreditProduct(String bankId, String id, CreditProductRequest body) async {
    _guard();
    calls.add('updateProduct:$id');
    bodies.add(body.toJson());
  }

  @override
  Future<void> deleteCreditProduct(String bankId, String id) async {
    _guard();
    calls.add('deleteProduct:$id');
  }

  @override
  Future<List<FinancingOffer>> financingOffers(String bankId) async => [...offers];

  @override
  Future<void> createFinancingOffer(String bankId, FinancingOfferRequest body) async {
    _guard();
    final done = calls.where((c) => c.startsWith('createOffer')).length;
    if (failCreateAfter != null && done >= failCreateAfter!) throw Exception('boom');
    calls.add('createOffer:${body.propertyId ?? body.buildingId ?? 'general'}');
    bodies.add(body.toJson());
  }

  @override
  Future<void> updateFinancingOffer(String bankId, String id, FinancingOfferRequest body) async {
    _guard();
    calls.add('updateOffer:$id');
    bodies.add(body.toJson());
  }

  @override
  Future<void> deleteFinancingOffer(String bankId, String id) async {
    _guard();
    calls.add('deleteOffer:$id');
  }

  @override
  Future<List<OfferTarget>> searchProperties(String title) async {
    calls.add('searchProperties:$title');
    return propertyHits;
  }

  @override
  Future<List<OfferTarget>> searchBuildings(String name) async => const [];

  @override
  Future<OfferTarget> property(String id) async => OfferTarget(id: id, name: 'Bole apartment');
}

Future<void> pumpBanking(WidgetTester tester, Widget screen, FakeBankingService bank,
    {List<String> roles = const ['BANKER'], MyOrganization? organization}) async {
  tester.view.physicalSize = const Size(1080, 6400);
  tester.view.devicePixelRatio = 2.5;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      ...sellerOverrides(FakeSellerService(), roles: roles, organization: organization),
      bankingServiceProvider.overrideWithValue(bank),
    ],
    child: MaterialApp(home: screen),
  ));
  await settle(tester);
}
