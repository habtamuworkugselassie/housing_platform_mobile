import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:housing_platform_mobile/core/models/reservation_model.dart';
import 'package:housing_platform_mobile/core/network/api_client.dart';
import 'package:housing_platform_mobile/core/network/api_exceptions.dart';
import 'package:housing_platform_mobile/core/providers/reservation_provider.dart';
import 'package:housing_platform_mobile/core/services/reservation_service.dart';
import 'package:housing_platform_mobile/core/widgets/action_buttons.dart';
import 'package:housing_platform_mobile/features/exhibition/screens/reservation_entry_screen.dart';
import 'package:housing_platform_mobile/features/exhibition/screens/reservation_status_screen.dart';
import 'package:housing_platform_mobile/features/exhibition/screens/reserve_package_screen.dart';

const gold = SponsorshipPackage(id: 'gold', name: 'Gold (2nd tier)', type: 'GOLD', basePrice: 900000);
const silver = SponsorshipPackage(id: 'silver', name: 'Silver (3rd tier)', type: 'SILVER', basePrice: 250000);
const special = SponsorshipPackage(id: 'special', name: 'Special participant', type: 'SPECIAL', basePrice: 100000);

const hall = BoothMapData(
  booths: [
    Booth(code: 'A101', block: 'A', boothType: 'PREMIUM', priceEtb: 600000),
    Booth(code: 'A103', block: 'A', boothType: 'CORNER', priceEtb: 400000),
    Booth(code: 'A104', block: 'A', boothType: 'CORNER', priceEtb: 400000, status: 'SOLD'),
    Booth(code: 'A105', block: 'A', boothType: 'CORNER', priceEtb: 400000, status: 'HELD'),
    Booth(code: 'B204', block: 'B', boothType: 'STANDARD', priceEtb: 250000),
    Booth(code: 'B205', block: 'B', boothType: 'STANDARD', priceEtb: 250000),
    Booth(code: '07', block: 'P', boothType: 'STANDARD', priceEtb: 250000),
  ],
  counts: {'AVAILABLE': 5, 'TOTAL': 7},
);

ReservationStatus statusOf({String status = 'AGREEMENT_SENT', bool depositPaid = false, bool checkout = true, List<ReservationPayment> payments = const []}) =>
    ReservationStatus.fromJson({
      'reference': 'EBC-R-0042',
      'packageName': 'Gold (2nd tier)',
      'company': 'Abay Cement PLC',
      'contactName': 'Abebe Kebede',
      'amount': 900000,
      'amountPaid': depositPaid ? 90000 : 0,
      'outstanding': depositPaid ? 810000 : 900000,
      'depositAmount': 90000,
      'depositPercent': 10,
      'onlineMax': 500000,
      'nextOnlineAmount': 500000,
      'depositPaid': depositPaid,
      'currency': 'ETB',
      'status': status,
      'boothCodes': ['A103', 'B204'],
      'checkoutAvailable': checkout,
      'payments': [
        for (final p in payments)
          {'txRef': p.txRef, 'purpose': p.purpose, 'amount': p.amount, 'currency': 'ETB', 'status': p.status, 'checkoutUrl': p.checkoutUrl}
      ],
      'bankAccounts': [
        {'bank': 'Awash Bank', 'number': '01304814267901'}
      ],
      'payee': 'Dream Team Trading PLC',
      'paymentDueAt': '2027-01-04T00:00:00',
    });

/// Nothing here reaches the network: every call is answered from memory.
class FakeReservations extends ReservationService {
  FakeReservations() : super(ApiClient());
  Object? failure;
  Object? statusFailure;
  OpenReservation? open;
  ReservationStatus current = statusOf();
  final List<Map<String, dynamic>> reserved = [];
  final List<Map<String, dynamic>> updated = [];
  final List<String> lookups = [];
  final List<Map<String, dynamic>> statusCalls = [];
  final List<Map<String, dynamic>> checkouts = [];

  ReservationConfirmation _confirm(ReserveRequest r, String reference) => ReservationConfirmation(
        reference: reference,
        packageName: [gold, silver, special].firstWhere((p) => p.id == r.sponsorshipId).name,
        amount: 900000,
        email: r.email.trim(),
        boothCodes: r.boothCodes,
        bankAccounts: const [BankAccount(bank: 'Awash Bank', number: '01304814267901')],
        payee: 'Dream Team Trading PLC',
        depositAmount: 90000,
        checkoutAvailable: true,
      );

  @override
  Future<List<SponsorshipPackage>> packages() async => const [gold, silver, special];

  @override
  Future<BoothMapData> boothMap() async => hall;

  @override
  Future<OpenReservation?> openReservation(String email) async {
    lookups.add(email);
    return open != null && open!.email == email ? open : null;
  }

  @override
  Future<ReservationConfirmation> reserve(ReserveRequest request) async {
    if (failure != null) throw failure!;
    reserved.add(request.toJson());
    return _confirm(request, 'EBC-R-0042');
  }

  @override
  Future<ReservationConfirmation> updateOwn(String reference, String email, ReserveRequest request) async {
    updated.add({...request.toJson(), 'reference': reference, 'identifiedBy': email});
    return _confirm(request, reference);
  }

  @override
  Future<ReservationStatus> status(String reference, String email, {bool refresh = false}) async {
    statusCalls.add({'reference': reference, 'email': email, 'refresh': refresh});
    if (statusFailure != null) throw statusFailure!;
    return current;
  }

  @override
  Future<String?> checkout(String reference, String email, {required String purpose, String? method}) async {
    if (failure != null) throw failure!;
    checkouts.add({'reference': reference, 'email': email, 'purpose': purpose, 'method': method});
    return 'https://checkout.example/$purpose';
  }
}

class MemoryReservationStore extends ReservationStore {
  MemoryReservationStore([this.saved]) : super(const FlutterSecureStorage());
  SavedReservation? saved;
  @override
  Future<SavedReservation?> read() async => saved;
  @override
  Future<void> save(String reference, String email) async => saved = (reference: reference, email: email);
  @override
  Future<void> clear() async => saved = null;
}

Future<void> pump(WidgetTester tester, Widget screen, {FakeReservations? service, MemoryReservationStore? store}) async {
  tester.view.physicalSize = const Size(1080, 9000);
  tester.view.devicePixelRatio = 2.5;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      reservationServiceProvider.overrideWithValue(service ?? FakeReservations()),
      reservationStoreProvider.overrideWithValue(store ?? MemoryReservationStore()),
    ],
    child: MaterialApp(home: screen),
  ));
  await tester.pumpAndSettle();
}

Future<void> fillContact(WidgetTester tester, {String email = 'abebe@example.com'}) async {
  await tester.enterText(find.byKey(const Key('reserve-company')), 'Abay Cement PLC');
  await tester.enterText(find.byKey(const Key('reserve-contact')), 'Abebe Kebede');
  await tester.enterText(find.byKey(const Key('reserve-email')), email);
  // The email lookup waits for typing to stop.
  await tester.pump(const Duration(milliseconds: 450));
  await tester.pumpAndSettle();
}

void main() {
  group('reservation model', () {
    test('a package carries the booths and booth types the backend gives it', () {
      expect(boothsForPackage('EXCLUSIVE'), 6);
      expect(boothsForPackage('platinum'), 3);
      expect(gold.boothsIncluded, 2);
      expect(special.boothsIncluded, 0);
      expect(boothsForPackage(null), 1);
      expect(gold.boothTypes, ['CORNER', 'STANDARD']);
      expect(boothTypesForPackage('PLATINUM'), contains('PREMIUM'));
      expect(gold.summary, '900,000 ETB · 2 booths');
      expect(special.summary, '100,000 ETB');
      expect(boothsWorth(hall.booths, ['A103', 'B204']), 650000);
    });

    test('the request leaves out what was not filled in and says it came from the app', () {
      final json = const ReserveRequest(sponsorshipId: 'gold', company: ' Abay ', contactName: 'Abebe', email: 'a@b.et ', phone: ' ', boothCodes: ['A103']).toJson();
      expect(json, {'sponsorshipId': 'gold', 'company': 'Abay', 'contactName': 'Abebe', 'email': 'a@b.et', 'boothCodes': ['A103'], 'locale': 'en', 'source': 'app'});
    });

    test('a conflict is a reservation on file only when it names one', () {
      expect(ExistingReservation.fromDetails(null), isNull);
      expect(ExistingReservation.fromDetails({'other': 1}), isNull);
      final x = ExistingReservation.fromDetails({'existingReference': 'EBC-R-0007', 'existingEmail': 'a@b.et', 'existingBoothCodes': ['A103']})!;
      expect((x.reference, x.email), ('EBC-R-0007', 'a@b.et'));
      expect(x.boothCodes, ['A103']);
    });

    test('status and agreement link', () {
      final s = statusOf(payments: const [ReservationPayment(txRef: 'tx1', checkoutUrl: 'https://c/1')]);
      expect(s.statusLabel, 'Agreement sent');
      expect(s.outstanding, 900000);
      expect(s.payments.single.resumable, isTrue);
      expect(s.paymentDueAt, DateTime(2027, 1, 4));
      expect(reservationAgreementUrl('EBC R/1', 'a+b@c.et', lang: 'am'),
          endsWith('/sponsorship-reservations/EBC%20R%2F1/agreement.pdf?email=a%2Bb%40c.et&lang=am'));
    });
  });

  group('reserve a package', () {
    testWidgets('nothing is sent until a package and the contact details are there', (tester) async {
      final service = FakeReservations();
      await pump(tester, const ReservePackageScreen(), service: service);
      await tester.tap(find.byKey(const Key('reserve-submit')));
      await tester.pump();
      expect(find.text('Please choose a package first.'), findsOneWidget);

      await tester.tap(find.byKey(const Key('pkg-gold')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('reserve-submit')));
      await tester.pump();
      expect(find.text('Please enter your company.'), findsOneWidget);
      expect(find.text('Please enter a valid email address.'), findsOneWidget);
      expect(service.reserved, isEmpty);
    });

    testWidgets('booths follow the package rules; the reservation is sent, shown and remembered', (tester) async {
      final service = FakeReservations();
      final store = MemoryReservationStore();
      await pump(tester, const ReservePackageScreen(), service: service, store: store);
      expect(find.byKey(const Key('booth-A103')), findsNothing);

      await tester.tap(find.byKey(const Key('pkg-gold')));
      await tester.pump();
      expect(find.text('Pick up to 2 booths'), findsOneWidget);
      expect(find.text('Block A · 2 of 4 free'), findsOneWidget);
      expect(find.text('Along the walls · 1 of 1 free'), findsOneWidget);

      await tester.tap(find.byKey(const Key('booth-A104')));
      await tester.pump();
      expect(find.text('A104 is sold.'), findsOneWidget);
      await tester.tap(find.byKey(const Key('booth-A101')));
      await tester.pump();
      expect(find.text('A101 is not included in this package.'), findsOneWidget);

      await tester.tap(find.byKey(const Key('booth-A103')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('booth-B204')));
      await tester.pump();
      expect(find.text('Picked: A103, B204'), findsOneWidget);
      expect(find.text('Booths worth 650,000 ETB of the 900,000 ETB package.'), findsOneWidget);
      await tester.tap(find.byKey(const Key('booth-B205')));
      await tester.pump();
      expect(find.text('This package includes 2 booths. Unpick one to choose B205.'), findsOneWidget);
      expect(find.text('Picked: A103, B204'), findsOneWidget);

      await fillContact(tester);
      await tester.tap(find.byKey(const Key('reserve-submit')));
      await tester.pumpAndSettle();
      expect(service.reserved.single, {
        'sponsorshipId': 'gold',
        'company': 'Abay Cement PLC',
        'contactName': 'Abebe Kebede',
        'email': 'abebe@example.com',
        'boothCodes': ['A103', 'B204'],
        'locale': 'en',
        'source': 'app',
      });
      expect(find.byKey(const Key('reserve-confirmed')), findsOneWidget);
      expect(find.text('EBC-R-0042'), findsOneWidget);
      expect(find.text('Booths A103, B204 are held for you for 10 business days.'), findsOneWidget);
      expect(find.text('01304814267901'), findsOneWidget);
      expect(store.saved, (reference: 'EBC-R-0042', email: 'abebe@example.com'));

      await tester.tap(find.byKey(const Key('reserve-pay-deposit')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('reservation-status')), findsOneWidget);
      expect(service.statusCalls.single['reference'], 'EBC-R-0042');
    });

    testWidgets('a one-booth package swaps the pick; a package without booths shows no plan', (tester) async {
      await pump(tester, const ReservePackageScreen());
      await tester.tap(find.byKey(const Key('pkg-silver')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('booth-B204')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('booth-B205')));
      await tester.pump();
      expect(find.text('Picked: B205'), findsOneWidget);
      // A corner booth costs more than the whole Silver package.
      await tester.tap(find.byKey(const Key('booth-A103')));
      await tester.pump();
      expect(find.text('A103 is not included in this package.'), findsOneWidget);

      await tester.tap(find.byKey(const Key('pkg-special')));
      await tester.pump();
      expect(find.byKey(const Key('booth-B204')), findsNothing);
    });

    testWidgets('a failure is shown in the form and what was typed and picked is kept', (tester) async {
      final service = FakeReservations()..failure = const ApiException('Booth A103 was just taken.');
      final store = MemoryReservationStore();
      await pump(tester, const ReservePackageScreen(), service: service, store: store);
      await tester.tap(find.byKey(const Key('pkg-gold')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('booth-A103')));
      await fillContact(tester);
      await tester.tap(find.byKey(const Key('reserve-submit')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('reserve-error')), findsOneWidget);
      expect(find.text('Booth A103 was just taken.'), findsOneWidget);
      expect(find.text('Abay Cement PLC'), findsOneWidget);
      expect(find.text('Picked: A103'), findsOneWidget);
      expect(find.byKey(const Key('reserve-confirmed')), findsNothing);
      expect(store.saved, isNull);
    });

    testWidgets('an email with an open reservation loads it, and the form updates it', (tester) async {
      final service = FakeReservations()
        ..open = const OpenReservation(
          reference: 'EBC-R-0007',
          email: 'abebe@example.com',
          sponsorshipId: 'gold',
          company: 'Abay Cement Share Company',
          contactName: 'Abebe K.',
          boothCodes: ['A105', 'B204'],
        );
      await pump(tester, const ReservePackageScreen(), service: service);
      await fillContact(tester);
      expect(service.lookups, ['abebe@example.com']);
      expect(find.byKey(const Key('reserve-updating')), findsOneWidget);
      expect(find.text('We loaded your reservation EBC-R-0007.'), findsOneWidget);
      expect(find.text('Abay Cement Share Company'), findsOneWidget);
      // Its package is chosen and its own booths are picked, the held one included.
      expect(tester.widget<ChoiceCard>(find.byKey(const Key('pkg-gold'))).selected, isTrue);
      expect(find.text('Picked: A105, B204'), findsOneWidget);

      // A smaller package cannot carry both booths: the ones that no longer fit are named.
      await tester.tap(find.byKey(const Key('pkg-silver')));
      await tester.pump();
      expect(find.text('Picked: B204'), findsOneWidget);
      expect(find.byKey(const Key('booth-dropped')), findsOneWidget);

      await tester.tap(find.byKey(const Key('pkg-gold')));
      await tester.pump();
      expect(find.text('Update my reservation'), findsOneWidget);
      await tester.tap(find.byKey(const Key('reserve-submit')));
      await tester.pumpAndSettle();
      expect(service.reserved, isEmpty);
      expect(service.updated.single['reference'], 'EBC-R-0007');
      expect(service.updated.single['identifiedBy'], 'abebe@example.com');
      expect(service.updated.single['boothCodes'], ['A105', 'B204']);
      expect(find.byKey(const Key('reserve-confirmed')), findsOneWidget);
    });

    testWidgets('a reservation that is already signed cannot be changed here', (tester) async {
      final service = FakeReservations()
        ..open = const OpenReservation(reference: 'EBC-R-0007', email: 'abebe@example.com', sponsorshipId: 'gold', status: 'SIGNED', editable: false);
      await pump(tester, const ReservePackageScreen(), service: service);
      await fillContact(tester);
      expect(find.byKey(const Key('reserve-locked')), findsOneWidget);
      expect(find.text('Reservation EBC-R-0007 is already signed; changes now go through the team.'), findsOneWidget);
      await tester.tap(find.byKey(const Key('reserve-submit')));
      await tester.pumpAndSettle();
      expect(service.reserved, isEmpty);
      expect(service.updated, isEmpty);
    });

    testWidgets('when the organization already holds a reservation, the form offers to update it', (tester) async {
      final service = FakeReservations()
        ..failure = const ExistingReservationException(
          ExistingReservation(reference: 'EBC-R-0007', email: 'office@abay.et', packageName: 'Silver (3rd tier)', boothCodes: ['B204']),
          'An open reservation exists',
        );
      final store = MemoryReservationStore();
      await pump(tester, const ReservePackageScreen(), service: service, store: store);
      await tester.tap(find.byKey(const Key('pkg-gold')));
      await fillContact(tester);
      await tester.tap(find.byKey(const Key('reserve-submit')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('reserve-existing')), findsOneWidget);
      expect(find.text('Your organization already has reservation EBC-R-0007.'), findsOneWidget);
      expect(find.textContaining('Package: Silver (3rd tier) · Booths: B204.'), findsOneWidget);
      expect(find.text('Abay Cement PLC'), findsOneWidget);

      await tester.tap(find.byKey(const Key('reserve-update-existing')));
      await tester.pumpAndSettle();
      expect(service.updated.single['reference'], 'EBC-R-0007');
      expect(service.updated.single['identifiedBy'], 'office@abay.et');
      expect(service.updated.single['email'], 'abebe@example.com');
      expect(service.updated.single['sponsorshipId'], 'gold');
      expect(find.byKey(const Key('reserve-confirmed')), findsOneWidget);
      expect(store.saved?.reference, 'EBC-R-0007');
    });
  });

  group('my reservation', () {
    testWidgets('found by reference and email, shown, and remembered on this phone', (tester) async {
      final service = FakeReservations()..statusFailure = const NotFoundException('Reservation not found with id: EBC-R-0042');
      final store = MemoryReservationStore();
      await pump(tester, const ReservationStatusScreen(), service: service, store: store);
      await tester.tap(find.byKey(const Key('reservation-find')));
      await tester.pump();
      expect(find.text('Enter the reference from your confirmation email.'), findsOneWidget);
      expect(service.statusCalls, isEmpty);

      await tester.enterText(find.byKey(const Key('reservation-reference')), 'EBC-R-0042');
      await tester.enterText(find.byKey(const Key('reservation-email')), 'abebe@example.com');
      await tester.tap(find.byKey(const Key('reservation-find')));
      await tester.pumpAndSettle();
      expect(find.text('We could not find a reservation for that reference and email.'), findsOneWidget);
      expect(find.text('EBC-R-0042'), findsOneWidget);
      expect(store.saved, isNull);

      service.statusFailure = null;
      await tester.tap(find.byKey(const Key('reservation-find')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('reservation-status')), findsOneWidget);
      expect(find.text('Gold (2nd tier)'), findsOneWidget);
      expect(find.text('Abay Cement PLC · Abebe Kebede'), findsOneWidget);
      expect(find.text('Booths A103, B204'), findsOneWidget);
      expect(find.text('Agreement sent'), findsOneWidget);
      expect(find.text('900,000 ETB'), findsNWidgets(2));
      expect(find.text('4 Jan 2027'), findsOneWidget);
      expect(find.byKey(const Key('reservation-online-cap')), findsOneWidget);
      expect(store.saved, (reference: 'EBC-R-0042', email: 'abebe@example.com'));
    });

    testWidgets('opens on the remembered reservation; the deposit is paid in the browser and the status refreshed on return', (tester) async {
      final service = FakeReservations();
      final opened = <Uri>[];
      await pump(
        tester,
        ReservationStatusScreen(openUrl: (u) async {
          opened.add(u);
          return true;
        }),
        service: service,
        store: MemoryReservationStore((reference: 'EBC-R-0042', email: 'abebe@example.com')),
      );
      expect(find.byKey(const Key('reservation-status')), findsOneWidget);
      expect(find.byKey(const Key('reservation-find')), findsNothing);

      await tester.tap(find.text('M-Pesa'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('reservation-pay-deposit')));
      await tester.pumpAndSettle();
      expect(service.checkouts.single, {'reference': 'EBC-R-0042', 'email': 'abebe@example.com', 'purpose': 'DEPOSIT', 'method': 'MPESA'});
      expect(opened.single.toString(), 'https://checkout.example/DEPOSIT');

      service.current = statusOf(status: 'DEPOSIT_PAID', depositPaid: true);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(service.statusCalls.last, {'reference': 'EBC-R-0042', 'email': 'abebe@example.com', 'refresh': true});
      expect(find.text('Payment received. Thank you!'), findsOneWidget);
      expect(find.text('Deposit paid'), findsOneWidget);
      expect(find.text('Balance due: 810,000 ETB'), findsOneWidget);
      expect(find.byKey(const Key('reservation-pay-deposit')), findsNothing);

      await tester.tap(find.byKey(const Key('reservation-pay-balance')));
      await tester.pumpAndSettle();
      expect(service.checkouts.last['purpose'], 'BALANCE');
    });

    testWidgets('a payment that cannot start says so on the page; the agreement opens outside the app', (tester) async {
      final service = FakeReservations()..failure = const ApiException('Online payment is switched off.');
      final opened = <Uri>[];
      await pump(
        tester,
        ReservationStatusScreen(reference: 'EBC-R-0042', email: 'abebe@example.com', openUrl: (u) async {
          opened.add(u);
          return true;
        }),
        service: service,
      );
      await tester.tap(find.byKey(const Key('reservation-pay-deposit')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('reservation-pay-error')), findsOneWidget);
      expect(find.text('Online payment is switched off.'), findsOneWidget);
      expect(find.byKey(const Key('reservation-status')), findsOneWidget);
      expect(opened, isEmpty);

      // Coming back to the app without a checkout open asks the server nothing.
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(service.statusCalls, hasLength(1));

      await tester.tap(find.byKey(const Key('reservation-agreement-am')));
      await tester.pumpAndSettle();
      expect(opened.single.toString(), endsWith('/sponsorship-reservations/EBC-R-0042/agreement.pdf?email=abebe%40example.com&lang=am'));
    });

    testWidgets('a pending payment can be resumed; a paid reservation offers no checkout; a failed refresh keeps the page', (tester) async {
      final service = FakeReservations()
        ..current = statusOf(payments: const [ReservationPayment(txRef: 'tx-1', status: 'PENDING', amount: 90000, checkoutUrl: 'https://checkout.example/tx-1')]);
      final opened = <Uri>[];
      await pump(
        tester,
        ReservationStatusScreen(reference: 'EBC-R-0042', email: 'abebe@example.com', openUrl: (u) async {
          opened.add(u);
          return true;
        }),
        service: service,
      );
      await tester.tap(find.byKey(const Key('reservation-resume-tx-1')));
      await tester.pumpAndSettle();
      expect(opened.single.toString(), 'https://checkout.example/tx-1');
      expect(service.checkouts, isEmpty);

      service.statusFailure = const ApiException('The server is busy.');
      await tester.tap(find.byKey(const Key('reservation-refresh')));
      await tester.pumpAndSettle();
      expect(find.text('The server is busy.'), findsOneWidget);
      expect(find.byKey(const Key('reservation-status')), findsOneWidget);

      service
        ..statusFailure = null
        ..current = statusOf(status: 'PAID', depositPaid: true, checkout: false);
      await tester.tap(find.byKey(const Key('reservation-refresh')));
      await tester.pumpAndSettle();
      expect(find.text('Paid in full. Your place is confirmed; see you in February.'), findsOneWidget);
      expect(find.byKey(const Key('reservation-pay-balance')), findsNothing);

      await tester.tap(find.byKey(const Key('reservation-another')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('reservation-find')), findsOneWidget);
    });
  });

  testWidgets('the entry screen offers Reserve and Check my reservation', (tester) async {
    await pump(tester, const ReservationEntryScreen());
    await tester.tap(find.byKey(const Key('reservation-entry-status')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('reservation-find')), findsOneWidget);
    Navigator.of(tester.element(find.byKey(const Key('reservation-find')))).pop();
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('reservation-entry-reserve')));
    await tester.pumpAndSettle();
    expect(find.text('Choose a package'), findsOneWidget);
  });
}
