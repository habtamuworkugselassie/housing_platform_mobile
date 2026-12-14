import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:housing_platform_mobile/core/models/seller_model.dart';
import 'package:housing_platform_mobile/core/network/api_exceptions.dart';
import 'package:housing_platform_mobile/features/workspace/banking/banking_dashboard_screen.dart';
import 'package:housing_platform_mobile/features/workspace/banking/credit_products_screen.dart';
import 'package:housing_platform_mobile/features/workspace/banking/financing_offers_screen.dart';
import 'package:housing_platform_mobile/features/workspace/banking/loan_applications_screen.dart';
import 'package:housing_platform_mobile/features/workspace/screens/workspace_screen.dart';

import 'banking_fakes.dart';
import 'seller_fakes.dart';

Future<void> tapKey(WidgetTester tester, String key) async {
  await tester.ensureVisible(find.byKey(Key(key)));
  await tester.tap(find.byKey(Key(key)));
  await settle(tester);
}

const bankOrg = MyOrganization(id: 'bank-1', name: 'Abyssinia Bank', type: 'BANK', status: 'APPROVED');

void main() {
  testWidgets('a banker gets the Banking group with the dashboard and loan applications', (tester) async {
    await pumpBanking(tester, const WorkspaceScreen(), FakeBankingService(), organization: bankOrg);
    expect(find.text('Banking'), findsOneWidget);
    expect(find.byKey(const Key('ws-banking')), findsOneWidget);
    expect(find.byKey(const Key('ws-loanApplications')), findsOneWidget);
    await tapKey(tester, 'ws-loanApplications');
    expect(find.byType(LoanApplicationsScreen), findsOneWidget);
  });

  group('banking dashboard', () {
    testWidgets('shows the bank and its counts, and opens credit products', (tester) async {
      await pumpBanking(tester, const BankingDashboardScreen(), FakeBankingService());
      expect(find.byKey(const Key('bank-name')), findsOneWidget);
      expect(find.text('Approved'), findsOneWidget);
      expect(find.descendant(of: find.byKey(const Key('kpi-credit-products')), matching: find.text('1')), findsOneWidget);
      expect(find.descendant(of: find.byKey(const Key('kpi-active-offers')), matching: find.text('1')), findsOneWidget);
      expect(find.descendant(of: find.byKey(const Key('kpi-pending-offers')), matching: find.text('1')), findsOneWidget);
      await tapKey(tester, 'bank-go-products');
      expect(find.byType(CreditProductsScreen), findsOneWidget);
    });
  });

  group('loan applications', () {
    testWidgets('tabs carry counts and filter the list', (tester) async {
      await pumpBanking(tester, const LoanApplicationsScreen(), FakeBankingService());
      expect(find.text('All (3)'), findsOneWidget);
      expect(find.text('Submitted (1)'), findsOneWidget);
      expect(find.text('Under review (1)'), findsOneWidget);
      expect(find.text('Rejected (0)'), findsOneWidget);
      await tester.ensureVisible(find.text('Under review (1)'));
      await settle(tester);
      await tester.tap(find.text('Under review (1)'));
      await settle(tester);
      expect(find.byKey(const Key('loan-a2')), findsOneWidget);
      expect(find.byKey(const Key('loan-a3')), findsNothing);
    });

    testWidgets('a submitted application is moved to review', (tester) async {
      final bank = FakeBankingService();
      await pumpBanking(tester, const LoanApplicationsScreen(), bank);
      await tapKey(tester, 'loan-a1000000-0000');
      await tapKey(tester, 'loan-start-review');
      await tapKey(tester, 'action-sheet-submit');
      expect(bank.calls, ['review:a1000000-0000']);
      expect(find.text('The application is now under review.'), findsOneWidget);
      expect(find.byKey(const Key('loan-approve')), findsOneWidget);
    });

    testWidgets('approves with the typed terms; a failure stays in the sheet', (tester) async {
      final bank = FakeBankingService()..failure = const ValidationException('Approved amount exceeds the product maximum');
      await pumpBanking(tester, const LoanApplicationsScreen(), bank);
      await tapKey(tester, 'loan-a2');
      await tapKey(tester, 'loan-approve');
      // Prefilled from the request.
      expect(find.text('2500000'), findsOneWidget);
      await tapKey(tester, 'approve-submit');
      expect(find.text('Enter a rate from 0 to 100.'), findsOneWidget);
      await tester.enterText(find.byKey(const Key('approve-rate')), '13.5');
      await tapKey(tester, 'approve-submit');
      expect(find.text('Approved amount exceeds the product maximum'), findsOneWidget);
      expect(find.text('13.5'), findsOneWidget);

      bank.failure = null;
      await tapKey(tester, 'approve-submit');
      expect(bank.bodies.single, {'approvedAmount': 2500000.0, 'approvedInterestRate': 13.5, 'approvedTenureMonths': 240, 'approvalNotes': ''});
      expect(find.text('Loan approved. The applicant has been told.'), findsOneWidget);
      expect(find.text('13.5%'), findsOneWidget);
    });

    testWidgets('rejecting needs a reason', (tester) async {
      final bank = FakeBankingService();
      await pumpBanking(tester, const LoanApplicationsScreen(), bank);
      await tapKey(tester, 'loan-a2');
      await tapKey(tester, 'loan-reject');
      await tapKey(tester, 'action-sheet-submit');
      expect(find.text('Please fill this in.'), findsOneWidget);
      await tester.enterText(find.byKey(const Key('action-sheet-text')), 'Income too low');
      await tapKey(tester, 'action-sheet-submit');
      expect(bank.calls, ['reject:a2:Income too low']);
      expect(find.text('Income too low'), findsOneWidget);
    });
  });

  group('credit products', () {
    testWidgets('adds a product with the website fields', (tester) async {
      final bank = FakeBankingService();
      await pumpBanking(tester, const CreditProductsScreen(bankId: 'bank-1'), bank);
      expect(find.text('Home loan'), findsOneWidget);
      await tapKey(tester, 'credit-product-add');
      await tapKey(tester, 'cp-save');
      expect(find.text('Enter a name.'), findsOneWidget);
      await tester.enterText(find.byKey(const Key('cp-name')), 'Material loan');
      await tester.enterText(find.byKey(const Key('cp-rate')), '14');
      await tester.enterText(find.byKey(const Key('cp-minAmount')), '50000');
      await tester.enterText(find.byKey(const Key('cp-maxAmount')), '1,000,000');
      await tapKey(tester, 'cp-save');
      expect(bank.calls, ['createProduct:bank-1']);
      expect(bank.bodies.single, {
        'name': 'Material loan',
        'description': '',
        'productType': 'HOME_PURCHASE',
        'interestRate': 14.0,
        'minTenureMonths': 12,
        'maxTenureMonths': 360,
        'maxLoanToValueRatio': 0.8,
        'minLoanAmount': 50000.0,
        'maxLoanAmount': 1000000.0,
        'currency': 'ETB',
        'processingFee': 0.0,
        'prepaymentPenalty': 0.0,
        'eligibilityCriteria': '',
      });
      expect(find.text('Credit product added.'), findsOneWidget);
    });

    testWidgets('a failed save keeps the form; delete asks first', (tester) async {
      final bank = FakeBankingService()..failure = const ValidationException('Interest rate cannot exceed 100%');
      await pumpBanking(tester, const CreditProductsScreen(bankId: 'bank-1'), bank);
      await tapKey(tester, 'credit-product-edit-p1');
      await tester.enterText(find.byKey(const Key('cp-name')), 'Home loan plus');
      await tapKey(tester, 'cp-save');
      expect(find.text('Interest rate cannot exceed 100%'), findsOneWidget);
      expect(find.text('Home loan plus'), findsOneWidget);
      bank.failure = null;
      await tapKey(tester, 'cp-save');
      expect(bank.calls, ['updateProduct:p1']);

      await tapKey(tester, 'credit-product-delete-p1');
      expect(bank.calls, ['updateProduct:p1']);
      await tapKey(tester, 'action-sheet-submit');
      expect(bank.calls.last, 'deleteProduct:p1');
      expect(find.text('Credit product deleted.'), findsOneWidget);
    });
  });

  group('financing offers', () {
    testWidgets('lists offers with their product', (tester) async {
      await pumpBanking(tester, const FinancingOffersScreen(bankId: 'bank-1'), FakeBankingService());
      expect(find.text('Offer #f1000000'), findsOneWidget);
      expect(find.text('Waiting for approval'), findsOneWidget);
      expect(find.text('11%'), findsNWidgets(2));
    });

    testWidgets('several picked properties make one offer each; a failure keeps the rest picked', (tester) async {
      final bank = FakeBankingService()..failCreateAfter = 1;
      await pumpBanking(tester, const FinancingOffersScreen(bankId: 'bank-1'), bank);
      await tapKey(tester, 'offer-add');
      await tapKey(tester, 'offer-link-properties');
      await tapKey(tester, 'offer-save');
      expect(find.text('Please pick at least one property.'), findsOneWidget);
      await tester.enterText(find.byType(TextField).first, 'Bole');
      await tester.pump(const Duration(milliseconds: 600));
      await settle(tester);
      expect(bank.calls, ['searchProperties:Bole']);
      await tapKey(tester, 'offer-result-prop-1');
      await tapKey(tester, 'offer-result-prop-2');
      await tester.enterText(find.byKey(const Key('offer-rate')), '10.5');
      expect(find.text('Add 2 offers'), findsOneWidget);
      await tapKey(tester, 'offer-save');
      expect(bank.calls.where((c) => c.startsWith('createOffer')), ['createOffer:prop-1']);
      expect(bank.bodies.single['specialInterestRate'], 10.5);
      expect(bank.bodies.single['creditProductId'], 'p1');
      expect(find.text('Added 1 of 2 offers. The rest are still picked: Could not save the financing offer. Please try again.'), findsOneWidget);
      expect(find.byKey(const Key('offer-picked-prop-1')), findsNothing);
      expect(find.byKey(const Key('offer-picked-prop-2')), findsOneWidget);

      bank.failCreateAfter = null;
      await tapKey(tester, 'offer-save');
      expect(bank.calls.where((c) => c.startsWith('createOffer')), ['createOffer:prop-1', 'createOffer:prop-2']);
      expect(find.text('2 financing offers added.'), findsOneWidget);
    });
  });
}
