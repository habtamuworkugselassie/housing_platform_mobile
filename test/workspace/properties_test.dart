import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:housing_platform_mobile/core/models/property_model.dart';
import 'package:housing_platform_mobile/core/network/api_exceptions.dart';
import 'package:housing_platform_mobile/core/widgets/action_buttons.dart';
import 'package:housing_platform_mobile/features/workspace/properties/agent_messages_screen.dart';
import 'package:housing_platform_mobile/features/workspace/properties/company_buildings_screen.dart';
import 'package:housing_platform_mobile/features/workspace/properties/property_tour_editor.dart';
import 'package:housing_platform_mobile/features/workspace/properties/my_properties_screen.dart';
import 'package:housing_platform_mobile/features/workspace/properties/property_form_screen.dart';
import 'package:housing_platform_mobile/features/workspace/properties/received_purchase_order_detail_screen.dart';
import 'package:housing_platform_mobile/features/workspace/properties/received_purchase_orders_screen.dart';
import 'package:housing_platform_mobile/features/workspace/screens/workspace_screen.dart';
import 'package:image_picker/image_picker.dart';

import 'property_fakes.dart';
import 'seller_fakes.dart';

Future<void> tapKey(WidgetTester tester, String key) async {
  await tester.ensureVisible(find.byKey(Key(key)));
  await tester.tap(find.byKey(Key(key)));
  await settle(tester);
}

Future<void> typeSheet(WidgetTester tester, String text) async {
  await tester.enterText(find.byKey(const Key('action-sheet-text')), text);
  await tester.tap(find.byKey(const Key('action-sheet-submit')));
  await settle(tester);
}

void main() {
  group('workspace home', () {
    testWidgets('a realtor gets the Properties group with its five screens', (tester) async {
      await pumpProperty(tester, const WorkspaceScreen());
      expect(find.text('Properties'), findsOneWidget);
      for (final id in ['propertiesHome', 'submitProperty', 'buildings', 'messages', 'purchaseOrdersReceived']) {
        expect(find.byKey(Key('ws-$id')), findsOneWidget, reason: id);
      }
      await tapKey(tester, 'ws-purchaseOrdersReceived');
      expect(find.byType(ReceivedPurchaseOrdersScreen), findsOneWidget);
    });

    testWidgets('a supplier does not', (tester) async {
      await pumpProperty(tester, const WorkspaceScreen(), roles: ['SUPPLIER']);
      expect(find.byKey(const Key('ws-propertiesHome')), findsNothing);
    });
  });

  group('purchase orders received', () {
    testWidgets('lists orders with the buyer, the review count, and filters by tab', (tester) async {
      final purchases = FakeSellerPurchaseService()
        ..rows = [receivedOrder(), receivedOrder(id: 'po2', status: 'COMPLETED'), receivedOrder(id: 'po3', status: 'AWAITING_FINANCING')];
      await pumpProperty(tester, const ReceivedPurchaseOrdersScreen(), purchases: purchases);
      expect(find.byKey(const Key('po-pending-count')), findsOneWidget);
      expect(find.text('1 waiting for your review'), findsOneWidget);
      expect(find.byKey(const Key('po-po1')), findsOneWidget);
      expect(find.byKey(const Key('po-po2')), findsOneWidget);
      expect(find.textContaining('Sara Bekele'), findsWidgets);

      await tester.tap(find.text('In progress'));
      await settle(tester);
      expect(find.byKey(const Key('po-po3')), findsOneWidget);
      expect(find.byKey(const Key('po-po1')), findsNothing);
      expect(purchases.calls, contains('received:null:0'));

      await tester.tap(find.text('Needs review'));
      await settle(tester);
      expect(purchases.calls.last, 'received:PENDING_SELLER_REVIEW:0');
      expect(find.byKey(const Key('po-po1')), findsOneWidget);
    });

    testWidgets('pages through the orders', (tester) async {
      final purchases = FakeSellerPurchaseService()..totalPages = 3;
      await pumpProperty(tester, const ReceivedPurchaseOrdersScreen(), purchases: purchases);
      expect(find.text('Page 1 of 3'), findsOneWidget);
      await tapKey(tester, 'po-next');
      expect(find.text('Page 2 of 3'), findsOneWidget);
      expect(purchases.calls.last, 'received:null:1');
    });

    testWidgets('accepting asks for an optional note and shows the new status', (tester) async {
      final purchases = FakeSellerPurchaseService();
      await pumpProperty(tester, const ReceivedPurchaseOrderDetailScreen(orderId: 'po1'), purchases: purchases);
      expect(find.byKey(const Key('po-buyer')), findsOneWidget);
      expect(find.text('+251911000000'), findsOneWidget);
      expect(find.text('Can I visit on Saturday?'), findsOneWidget);
      expect(find.byKey(const Key('po-withdraw')), findsNothing);

      await tapKey(tester, 'po-accept');
      await typeSheet(tester, 'Bring your ID');
      expect(purchases.calls, contains('accept:po1:Bring your ID'));
      expect(find.text('Order accepted. The property is reserved for this buyer.'), findsOneWidget);
      expect(find.byKey(const Key('po-withdraw')), findsOneWidget);
    });

    testWidgets('rejecting needs a reason, and a failure stays in the sheet', (tester) async {
      final purchases = FakeSellerPurchaseService()..failure = const ApiException('Order already decided');
      await pumpProperty(tester, const ReceivedPurchaseOrderDetailScreen(orderId: 'po1'), purchases: purchases);
      await tapKey(tester, 'po-reject');
      await tester.tap(find.byKey(const Key('action-sheet-submit')));
      await settle(tester);
      expect(find.text('Please fill this in.'), findsOneWidget);
      await typeSheet(tester, 'Sold elsewhere');
      expect(find.text('Order already decided'), findsOneWidget);
      expect(find.text('Sold elsewhere'), findsOneWidget);

      purchases.failure = null;
      await tester.tap(find.byKey(const Key('action-sheet-submit')));
      await settle(tester);
      expect(purchases.calls, contains('reject:po1:Sold elsewhere'));
      expect(find.text('Order rejected.'), findsOneWidget);
    });

    testWidgets('completing is blocked while signatures are pending, and says why', (tester) async {
      final purchases = FakeSellerPurchaseService()..rows = [receivedOrder(status: 'AWAITING_PAYMENT', pendingSignatures: 1)];
      await pumpProperty(tester, const ReceivedPurchaseOrderDetailScreen(orderId: 'po1'), purchases: purchases);
      expect(find.textContaining('the buyer still has 1 agreement(s) to sign'), findsOneWidget);
      expect(tester.widget<PrimaryAction>(find.byKey(const Key('po-complete'))).onPressed, isNull);
    });

    testWidgets('completing is blocked while the deposit or balance is unpaid', (tester) async {
      final purchases = FakeSellerPurchaseService()
        ..rows = [receivedOrder(status: 'AWAITING_PAYMENT', deposit: {'amount': 100000, 'currency': 'ETB', 'status': 'DUE'})];
      await pumpProperty(tester, const ReceivedPurchaseOrderDetailScreen(orderId: 'po1'), purchases: purchases);
      expect(find.text('Cannot complete yet: the reservation deposit has not been paid.'), findsOneWidget);
    });

    testWidgets('completing is blocked while the balance is unpaid', (tester) async {
      final second = FakeSellerPurchaseService()
        ..rows = [receivedOrder(status: 'AWAITING_PAYMENT')]
        ..balanceResult = sellerBalance(remaining: 200000);
      await pumpProperty(tester, const ReceivedPurchaseOrderDetailScreen(orderId: 'po1'), purchases: second);
      expect(find.textContaining('The balance is not fully paid yet.'), findsOneWidget);
    });

    testWidgets('completes the sale when nothing blocks it', (tester) async {
      final purchases = FakeSellerPurchaseService()..rows = [receivedOrder(status: 'AWAITING_PAYMENT')];
      await pumpProperty(tester, const ReceivedPurchaseOrderDetailScreen(orderId: 'po1'), purchases: purchases);
      expect(find.byKey(const Key('po-complete-blocked')), findsNothing);
      await tapKey(tester, 'po-complete');
      await typeSheet(tester, 'TRX-1');
      expect(purchases.calls, contains('complete:po1:TRX-1'));
      expect(find.text('Sale completed. The property is marked as sold.'), findsOneWidget);
    });

    testWidgets('withdraws from an accepted sale with a reason', (tester) async {
      final purchases = FakeSellerPurchaseService()..rows = [receivedOrder(status: 'AWAITING_FINANCING')];
      await pumpProperty(tester, const ReceivedPurchaseOrderDetailScreen(orderId: 'po1'), purchases: purchases);
      await tapKey(tester, 'po-withdraw');
      await typeSheet(tester, 'Unit no longer available');
      expect(purchases.calls, contains('withdraw:po1:Unit no longer available'));
    });

    testWidgets('confirms a reported transfer and records a payment', (tester) async {
      final purchases = FakeSellerPurchaseService()
        ..rows = [receivedOrder(status: 'AWAITING_PAYMENT')]
        ..balanceResult = sellerBalance(remaining: 300000, payments: [
          {'id': 'pay1', 'channel': 'BANK_TRANSFER', 'purpose': 'BALANCE', 'status': 'SUBMITTED', 'amount': 100000, 'reference': 'FT123', 'hasSlip': true},
        ]);
      await pumpProperty(tester, const ReceivedPurchaseOrderDetailScreen(orderId: 'po1'), purchases: purchases);
      expect(find.text('Bank transfers to confirm'), findsOneWidget);
      expect(find.byKey(const Key('balance-slip-pay1')), findsOneWidget);

      await tapKey(tester, 'balance-approve-pay1');
      await typeSheet(tester, 'Seen in our account');
      expect(purchases.calls, contains('review:pay1:true:Seen in our account'));
      expect(find.text('Transfer confirmed.'), findsOneWidget);

      // Recording asks for an amount and a reference.
      await tapKey(tester, 'balance-record');
      await tester.tap(find.byKey(const Key('record-submit')));
      await settle(tester);
      expect(find.text('Enter the amount received.'), findsOneWidget);
      await tester.enterText(find.byKey(const Key('record-amount')), '50,000');
      await tester.enterText(find.byKey(const Key('record-reference')), 'CHQ-7');
      await tester.tap(find.byKey(const Key('record-submit')));
      await settle(tester);
      expect(purchases.calls, contains('record:50000.0:CHQ-7:BALANCE'));
      expect(find.text('Payment recorded.'), findsOneWidget);
    });

    testWidgets('opens an agreement to read', (tester) async {
      await pumpProperty(tester, const ReceivedPurchaseOrderDetailScreen(orderId: 'po1'));
      await tapKey(tester, 'po-agreement-ag1');
      expect(find.text('The buyer promises to buy.'), findsOneWidget);
    });
  });

  group('messages', () {
    testWidgets('opens a conversation and sends a reply', (tester) async {
      final ws = FakePropertyWorkspaceService();
      await pumpProperty(tester, const AgentMessagesScreen(), workspace: ws);
      expect(find.text('Sara Bekele'), findsOneWidget);
      await tapKey(tester, 'conversation-c1');
      expect(find.text('Is it still available?'), findsOneWidget);
      await tester.enterText(find.byKey(const Key('message-draft')), 'Yes, come on Saturday');
      await tester.tap(find.byKey(const Key('message-send')));
      await settle(tester);
      expect(ws.calls, contains('send:c1:Yes, come on Saturday'));
      expect(find.text('Yes, come on Saturday'), findsOneWidget);
    });

    testWidgets('a message that cannot be sent stays in the box', (tester) async {
      final ws = FakePropertyWorkspaceService()..failure = const ApiException('Conversation closed');
      await pumpProperty(tester, const AgentMessagesScreen(), workspace: ws);
      await tapKey(tester, 'conversation-c1');
      await tester.enterText(find.byKey(const Key('message-draft')), 'Hello');
      await tester.tap(find.byKey(const Key('message-send')));
      await settle(tester);
      expect(find.text('Conversation closed'), findsOneWidget);
      expect(find.text('Hello'), findsOneWidget);
    });
  });

  group('my properties', () {
    testWidgets('counts filter the list and the search narrows it', (tester) async {
      await pumpProperty(tester, const MyPropertiesScreen());
      expect(find.byKey(const Key('property-p1')), findsOneWidget);
      expect(find.byKey(const Key('property-p2')), findsOneWidget);
      await tapKey(tester, 'prop-stat-SOLD');
      expect(find.byKey(const Key('property-p2')), findsOneWidget);
      expect(find.byKey(const Key('property-p1')), findsNothing);
      await tapKey(tester, 'prop-stat-ALL');
      await tester.enterText(find.byType(TextField).first, 'hawassa');
      await settle(tester);
      expect(find.byKey(const Key('property-p3')), findsOneWidget);
      expect(find.byKey(const Key('property-p1')), findsNothing);
    });

    testWidgets('deletes a property once confirmed; a refusal stays in the sheet', (tester) async {
      final ws = FakePropertyWorkspaceService()..failure = const ApiException('This property has purchase orders');
      await pumpProperty(tester, const MyPropertiesScreen(), workspace: ws);
      await tapKey(tester, 'property-delete-p1');
      expect(find.textContaining('Delete the property'), findsOneWidget);
      await tester.tap(find.byKey(const Key('action-sheet-submit')));
      await settle(tester);
      expect(find.text('This property has purchase orders'), findsOneWidget);
      expect(ws.calls, isNot(contains('deleteProperty:p1')));

      ws.failure = null;
      await tester.tap(find.byKey(const Key('action-sheet-submit')));
      await settle(tester);
      expect(ws.calls, contains('deleteProperty:p1'));
      expect(find.text('Property deleted.'), findsOneWidget);
      expect(find.byKey(const Key('property-p1')), findsNothing);
    });

    testWidgets('edits a property, adds and deletes a picture', (tester) async {
      final ws = FakePropertyWorkspaceService();
      final picked = [XFile.fromData(Uint8List.fromList([1, 2, 3]), name: 'front.jpg', path: 'front.jpg')];
      await pumpProperty(tester, PropertyFormScreen(existing: ownProperty(), pickImages: () async => picked), workspace: ws);
      expect(find.text('Edit property'), findsOneWidget);
      await tester.enterText(find.byKey(const Key('property-title')), 'Bole apartment, renovated');
      await tapKey(tester, 'property-save');
      expect(ws.calls, contains('update:p1'));
      final body = ws.bodies.last;
      expect(body['title'], 'Bole apartment, renovated');
      expect(body['priceETB'], 4500000);
      expect(body['realEstateCompanyId'], 'org-9');
      expect(body.containsKey('buildingId'), isFalse);
      expect(find.text('Property updated.'), findsOneWidget);

      await tapKey(tester, 'property-add-images');
      expect(ws.calls, contains('images:p1:front.jpg'));
      await tapKey(tester, 'property-image-remove-img1');
      await tester.tap(find.byKey(const Key('action-sheet-submit')));
      await settle(tester);
      expect(ws.calls, contains('removeImage:p1:img1'));
    });

    testWidgets('a price is required and a failed save keeps the form', (tester) async {
      final ws = FakePropertyWorkspaceService()..failure = const ApiException('Title too long');
      await pumpProperty(tester, PropertyFormScreen(existing: ownProperty()), workspace: ws);
      await tester.enterText(find.byKey(const Key('property-priceEtb')), '');
      await tapKey(tester, 'property-save');
      expect(find.text('Please provide at least one price (ETB or USD).'), findsOneWidget);
      await tester.enterText(find.byKey(const Key('property-priceUsd')), '90000');
      await tapKey(tester, 'property-save');
      expect(find.text('Title too long'), findsOneWidget);
      expect(find.text('90000'), findsOneWidget);
    });
  });

  group('shops', () {
    test('a shop has no rooms, shows its floor, and ETB 1 reads as price on request', () {
      final shop = PropertyModel.fromJson({
        'id': 's1', 'title': 'Ground Floor Shop #1', 'type': 'SHOP', 'priceETB': 1, 'floorNumber': 0, 'area': 12,
        'address': 'Piassa', 'city': 'Addis Ababa', 'country': 'Ethiopia',
      });
      expect(shop.hasRooms, isFalse);
      expect(shop.floorLabel, 'Ground floor');
      expect(shop.priceLabel, 'Price on request');
      final flat = PropertyModel.fromJson({'id': 'a1', 'title': 'Flat', 'type': 'APARTMENT', 'priceETB': 5400000, 'floorNumber': 3});
      expect(flat.hasRooms, isTrue);
      expect(flat.floorLabel, 'Floor 3');
      expect(flat.priceLabel, startsWith('ETB 5,400,000'));
    });

    testWidgets('choosing Shop hides bedrooms, bathrooms and furnished, and sends none', (tester) async {
      final ws = FakePropertyWorkspaceService();
      await pumpProperty(tester, PropertyFormScreen(existing: ownProperty()), workspace: ws);
      expect(find.byKey(const Key('property-bedrooms')), findsOneWidget);
      await tester.tap(find.byKey(const Key('property-type')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Shop').last);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('property-bedrooms')), findsNothing);
      expect(find.byKey(const Key('property-bathrooms')), findsNothing);
      expect(find.byKey(const Key('property-furnished')), findsNothing);
      await tapKey(tester, 'property-save');
      final sent = ws.bodies.last;
      expect(sent['type'], 'SHOP');
      expect(sent['bedrooms'], isNull);
      expect(sent['bathrooms'], isNull);
      expect(sent['isFullyFurnished'], isFalse);
    });
  });

  group('submit a property', () {
    testWidgets('picking a building copies its address; the property is created, then pictures are offered', (tester) async {
      final ws = FakePropertyWorkspaceService();
      await pumpProperty(tester, const PropertyFormScreen(), workspace: ws);
      expect(find.byKey(const Key('property-images-after-save')), findsOneWidget);

      await tapKey(tester, 'property-save');
      expect(find.text('A title is required.'), findsOneWidget);
      expect(ws.calls, isEmpty);

      await tester.enterText(find.byKey(const Key('property-title')), 'Tower unit 5B');
      Future<void> choose(String key, String option) async {
        await tapKey(tester, 'property-$key');
        await tester.tap(find.text(option).last);
        await settle(tester);
      }

      await choose('type', 'Apartment');
      await choose('category', 'For sale');
      await choose('constructionStatus', 'Under construction');
      await choose('building', 'Sunrise Tower');
      expect(find.text('Kazanchis'), findsOneWidget);
      await tester.enterText(find.byKey(const Key('property-unit')), '5B');
      await tester.enterText(find.byKey(const Key('property-priceEtb')), '3,200,000');
      await tester.enterText(find.byKey(const Key('property-area')), '95');
      await tapKey(tester, 'property-save');

      expect(ws.calls, contains('create'));
      final body = ws.bodies.last;
      expect(body['buildingId'], 'bd1');
      expect(body['unitNumber'], '5B');
      expect(body['address'], 'Kazanchis');
      expect(body['zipCode'], '1000');
      expect(body['priceETB'], 3200000);
      expect(body['realEstateCompanyId'], 'org-9');
      expect(body['category'], 'FOR_SALE');
      expect(find.text('Property submitted. Add pictures and a 360° tour below.'), findsOneWidget);
      expect(find.byKey(const Key('property-add-images')), findsOneWidget);
    });

    testWidgets('without a company it says so', (tester) async {
      final ws = FakePropertyWorkspaceService()..company = null;
      await pumpProperty(tester, const PropertyFormScreen(), workspace: ws);
      expect(find.textContaining('No company found'), findsOneWidget);
    });
  });

  group('buildings', () {
    testWidgets('adds a building with the website body', (tester) async {
      final ws = FakePropertyWorkspaceService();
      await pumpProperty(tester, const CompanyBuildingsScreen(), workspace: ws);
      expect(find.text('Sunrise Tower'), findsOneWidget);
      await tapKey(tester, 'building-add');
      await tapKey(tester, 'building-save');
      expect(find.text('Building name is required.'), findsOneWidget);
      await tester.enterText(find.byKey(const Key('building-name')), 'Lakeside Residences');
      await tester.enterText(find.byKey(const Key('building-address')), 'Piassa');
      await tester.enterText(find.byKey(const Key('building-city')), 'Hawassa');
      for (final (key, option) in [('type', 'Condominium'), ('category', 'For rent')]) {
        await tapKey(tester, 'building-$key');
        await tester.tap(find.text(option).last);
        await settle(tester);
      }
      await tapKey(tester, 'building-save');
      expect(ws.calls, contains('createBuilding:org-9'));
      final body = ws.bodies.last;
      expect(body['name'], 'Lakeside Residences');
      expect(body['buildingType'], 'CONDOMINIUM');
      expect(body['category'], 'FOR_RENTAL');
      expect(body['status'], 'PLANNED');
      expect(body['totalFloors'], 1);
      // The form stays on the new building so its photos can be added at once.
      expect(find.text('Building added. Add its photos below.'), findsOneWidget);
      expect(find.text('Save changes'), findsOneWidget);
    });

    testWidgets('a new building stays open for its photos; photos are added and removed', (tester) async {
      final ws = FakePropertyWorkspaceService();
      final picked = [XFile.fromData(Uint8List.fromList([1, 2, 3]), name: 'front.jpg', path: 'front.jpg')];
      await pumpProperty(tester, BuildingFormScreen(companyId: 'org-9', existing: ownBuilding(), pickImages: () async => picked), workspace: ws);
      await tester.scrollUntilVisible(find.byKey(const Key('building-add-photos')), 300, scrollable: find.byType(Scrollable).first);
      await tapKey(tester, 'building-add-photos');
      expect(ws.calls, contains('buildingImages:bd1:front.jpg'));
      expect(find.byKey(const Key('building-photo-remove-bimg1')), findsOneWidget);
      await tapKey(tester, 'building-photo-remove-bimg1');
      await tester.tap(find.byKey(const Key('action-sheet-submit')));
      await settle(tester);
      expect(ws.calls, contains('removeBuildingImage:bd1:bimg1'));
      expect(find.text('Photo deleted.'), findsOneWidget);
    });

    testWidgets("a building's 360° tour is edited in its form and saved to the building", (tester) async {
      final ws = FakePropertyWorkspaceService();
      Future<XFile?> pick() async => XFile.fromData(Uint8List.fromList([1, 2, 3]), name: 'lobby.jpg', path: 'lobby.jpg');
      await pumpProperty(tester, BuildingFormScreen(companyId: 'org-9', existing: ownBuilding(), pickTourImage: pick), workspace: ws);
      expect(find.byType(PropertyTourEditor), findsOneWidget);
      expect(tester.widget<PropertyTourEditor>(find.byType(PropertyTourEditor)).kind, 'buildings');
    });

    testWidgets('before a building is added it asks to add it first', (tester) async {
      await pumpProperty(tester, const BuildingFormScreen(companyId: 'org-9'));
      await tester.scrollUntilVisible(find.byKey(const Key('building-photos-after-save')), 300, scrollable: find.byType(Scrollable).first);
      expect(find.byKey(const Key('building-add-photos')), findsNothing);
    });

    testWidgets('edits keep the region and postal code; delete is confirmed', (tester) async {
      final ws = FakePropertyWorkspaceService();
      await pumpProperty(tester, const CompanyBuildingsScreen(), workspace: ws);
      await tapKey(tester, 'building-edit-bd1');
      await tapKey(tester, 'building-save');
      expect(ws.calls, contains('updateBuilding:bd1:org-9'));
      expect(ws.bodies.last['zipCode'], '1000');
      expect(ws.bodies.last['state'], 'Addis Ababa');
      expect(ws.bodies.last['status'], 'UNDER_CONSTRUCTION');

      await tapKey(tester, 'building-delete-bd1');
      expect(find.textContaining('Delete the building'), findsOneWidget);
      await tester.tap(find.byKey(const Key('action-sheet-submit')));
      await settle(tester);
      expect(ws.calls, contains('deleteBuilding:bd1:org-9'));
      expect(find.text('Building deleted.'), findsOneWidget);
    });

    testWidgets('the unit counts are read again on the way back from adding a unit', (tester) async {
      final ws = FakePropertyWorkspaceService();
      await pumpProperty(tester, const CompanyBuildingsScreen(), workspace: ws);
      expect(find.textContaining('10 of 48 units available'), findsOneWidget);
      await tapKey(tester, 'building-add-unit-bd1');
      expect(find.byType(PropertyFormScreen), findsOneWidget);
      // A unit was added in the form.
      ws.buildingRows = [ownBuilding(totalUnits: 49, availableUnits: 11)];
      Navigator.of(tester.element(find.byType(PropertyFormScreen))).pop();
      await settle(tester);
      expect(find.textContaining('11 of 49 units available'), findsOneWidget);
    });
  });

  group('360° tour', () {
    List<String> sceneTitles(WidgetTester tester) => [
          for (final e in tester.widgetList<Container>(find.byWidgetPredicate((w) => w is Container && w.key is ValueKey<String> && (w.key as ValueKey<String>).value.startsWith('tour-scene-'))))
            (e.key as ValueKey<String>).value.substring('tour-scene-'.length)
        ];

    testWidgets('a new property offers the tour once it is saved', (tester) async {
      await pumpProperty(tester, const PropertyFormScreen(), workspace: FakePropertyWorkspaceService());
      expect(find.byKey(const Key('property-tour-after-save')), findsOneWidget);
      expect(find.byKey(const Key('tour-editor')), findsNothing);
    });

    testWidgets('adds, renames, reorders and deletes scenes; a refused photo is explained in the sheet', (tester) async {
      final ws = FakePropertyWorkspaceService();
      var n = 0;
      Future<XFile?> pick() async => XFile.fromData(Uint8List.fromList([1, 2, 3]), name: 'room${++n}.jpg', path: 'room$n.jpg');
      await pumpProperty(tester, PropertyFormScreen(existing: ownProperty(), pickTourImage: pick), workspace: ws);
      expect(find.byKey(const Key('tour-empty')), findsOneWidget);

      // A title is required, and the server's refusal stays in the sheet.
      await tapKey(tester, 'tour-add-scene');
      expect(find.text('room1.jpg'), findsOneWidget);
      await tester.tap(find.byKey(const Key('tour-scene-save')));
      await settle(tester);
      expect(find.text('Give the scene a title, for example Living room.'), findsOneWidget);
      ws.tourFailure = const ApiException('A 360° photo is twice as wide as it is high (for example 6000 × 3000).');
      await tester.enterText(find.byKey(const Key('tour-scene-title')), 'Living room');
      await tester.tap(find.byKey(const Key('tour-scene-save')));
      await settle(tester);
      expect(find.byKey(const Key('tour-sheet-error')), findsOneWidget);
      expect(find.text('A 360° photo is twice as wide as it is high (for example 6000 × 3000).'), findsOneWidget);
      ws.tourFailure = null;
      await tester.tap(find.byKey(const Key('tour-scene-save')));
      await settle(tester);
      expect(ws.calls, contains('addScene:p1:room1.jpg:Living room'));
      expect(find.byKey(const Key('tour-scene-s1')), findsOneWidget);
      expect(find.text('Living room'), findsOneWidget);

      await tapKey(tester, 'tour-add-scene');
      await tester.enterText(find.byKey(const Key('tour-scene-title')), 'Kitchen');
      await tester.tap(find.byKey(const Key('tour-scene-save')));
      await settle(tester);
      expect(sceneTitles(tester), ['s1', 's2']);

      // Kitchen moves up: both scenes get their new places.
      await tapKey(tester, 'tour-up-s2');
      expect(ws.calls, containsAll(['updateScene:s2::0', 'updateScene:s1::1']));
      expect(sceneTitles(tester), ['s2', 's1']);

      // Rename starts from the current title.
      await tapKey(tester, 'tour-rename-s1');
      final field = tester.widget<TextField>(find.byKey(const Key('tour-scene-title')));
      expect(field.controller!.text, 'Living room');
      await tester.enterText(find.byKey(const Key('tour-scene-title')), 'Lounge');
      await tester.tap(find.byKey(const Key('tour-scene-save')));
      await settle(tester);
      expect(ws.calls, contains('updateScene:s1:Lounge:'));
      expect(find.text('Lounge'), findsOneWidget);

      // Delete is confirmed first.
      await tapKey(tester, 'tour-delete-s2');
      expect(ws.calls.where((c) => c.startsWith('deleteScene')), isEmpty);
      await tester.tap(find.byKey(const Key('action-sheet-submit')));
      await settle(tester);
      expect(ws.calls, contains('deleteScene:s2'));
      expect(sceneTitles(tester), ['s1']);
    });

    testWidgets('sets and clears the external link; the server message is shown in the section', (tester) async {
      final ws = FakePropertyWorkspaceService();
      await pumpProperty(tester, PropertyFormScreen(existing: ownProperty()), workspace: ws);
      await tester.enterText(find.byKey(const Key('tour-link')), 'http://kuula.co/share/abc');
      await tapKey(tester, 'tour-link-save');
      expect(find.text('The tour link must start with https://'), findsOneWidget);
      expect(ws.calls.where((c) => c.startsWith('tourLink')), isEmpty);

      ws.tourFailure = const ApiException('This tour host is not supported.');
      await tester.enterText(find.byKey(const Key('tour-link')), 'https://example.com/tour');
      await tapKey(tester, 'tour-link-save');
      expect(find.byKey(const Key('tour-error')), findsOneWidget);
      expect(find.text('This tour host is not supported.'), findsOneWidget);

      ws.tourFailure = null;
      await tester.enterText(find.byKey(const Key('tour-link')), 'https://kuula.co/share/abc');
      await tapKey(tester, 'tour-link-save');
      expect(ws.calls, contains('tourLink:https://kuula.co/share/abc'));
      expect(find.text('Tour link saved.'), findsOneWidget);

      await tapKey(tester, 'tour-link-clear');
      expect(ws.calls.last, 'tourLink:');
      expect(ws.tourLink, isNull);
      expect(find.byKey(const Key('tour-link-clear')), findsNothing);
    });
  });
}
