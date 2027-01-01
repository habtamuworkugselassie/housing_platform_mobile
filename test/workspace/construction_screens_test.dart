import 'package:flutter/material.dart' hide Text;
import 'package:housing_platform_mobile/core/i18n/text.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:housing_platform_mobile/core/models/seller_model.dart';
import 'package:housing_platform_mobile/core/network/api_exceptions.dart';
import 'package:housing_platform_mobile/core/services/construction_service.dart';
import 'package:housing_platform_mobile/core/services/join_request_service.dart';
import 'package:housing_platform_mobile/features/orders/screens/product_order_detail_screen.dart';
import 'package:housing_platform_mobile/features/workspace/construction/inventory_screen.dart';
import 'package:housing_platform_mobile/features/workspace/construction/material_orders_screen.dart';
import 'package:housing_platform_mobile/features/workspace/construction/project_detail_screen.dart';
import 'package:housing_platform_mobile/features/workspace/construction/project_orders_screen.dart';
import 'package:housing_platform_mobile/features/workspace/construction/projects_screen.dart';
import 'package:housing_platform_mobile/features/workspace/screens/workspace_screen.dart';
import 'package:housing_platform_mobile/features/workspace/supply/supplier_dashboard_screen.dart';

import 'construction_fakes.dart';
import 'seller_fakes.dart';

Future<void> tapKey(WidgetTester tester, String key) async {
  await tester.ensureVisible(find.byKey(Key(key)));
  await tester.tap(find.byKey(Key(key)));
  await settle(tester);
}

void main() {
  group('workspace groups', () {
    testWidgets('a developer gets Construction with projects, material orders and inventory', (tester) async {
      await pumpConstruction(tester, const WorkspaceScreen(), FakeConstructionService());
      expect(find.text('Construction'), findsOneWidget);
      for (final id in ['projects', 'myTasks', 'materialOrders', 'inventory']) {
        expect(find.byKey(Key('ws-$id')), findsOneWidget, reason: id);
      }
      expect(find.byKey(const Key('ws-supplier')), findsNothing);
    });

    testWidgets('a contractor without a selling role gets projects only', (tester) async {
      await pumpConstruction(tester, const WorkspaceScreen(), FakeConstructionService(),
          roles: ['BUYER'], organization: const MyOrganization(id: 'o', name: 'Selam Builders', type: 'CONTRACTOR', status: 'APPROVED'));
      expect(find.byKey(const Key('ws-projects')), findsOneWidget);
      expect(find.byKey(const Key('ws-myTasks')), findsOneWidget);
      expect(find.byKey(const Key('ws-materialOrders')), findsNothing);
    });

    testWidgets('a supplier gets Supply: dashboard, orders, inventory', (tester) async {
      await pumpConstruction(tester, const WorkspaceScreen(), FakeConstructionService(), roles: ['SUPPLIER'], organization: abay);
      for (final id in ['supplier', 'supplyOrders', 'supplyInventory']) {
        expect(find.byKey(Key('ws-$id')), findsOneWidget, reason: id);
      }
      expect(find.byKey(const Key('ws-projects')), findsNothing);
    });
  });

  group('projects', () {
    testWidgets('lists projects, filters by status and creates one with the company id', (tester) async {
      final c = FakeConstructionService();
      await pumpConstruction(tester, const ConstructionProjectsScreen(), c);
      expect(find.text('Bole Heights'), findsOneWidget);
      expect(find.text('1 of 2 phases completed'), findsOneWidget);
      await tester.tap(find.text('In progress'));
      await settle(tester);
      expect(c.calls.last, 'projects:0:IN_PROGRESS');
      expect(find.text('No projects found.'), findsOneWidget);

      await tapKey(tester, 'project-add');
      await tapKey(tester, 'project-save');
      expect(find.text('Enter a name.'), findsOneWidget);
      expect(find.text('Choose a type.'), findsOneWidget);
      await tester.enterText(find.byKey(const Key('project-name')), 'CMC villas');
      await tester.tap(find.byKey(const Key('project-type')));
      await settle(tester);
      await tester.tap(find.text('Renovation').last);
      await settle(tester);
      await tester.enterText(find.byKey(const Key('project-budget')), '1,500,000');
      await tester.enterText(find.byKey(const Key('project-city')), 'Addis Ababa');
      await tapKey(tester, 'project-save');
      expect(c.bodies.single, {
        'name': 'CMC villas',
        'description': '',
        'type': 'RENOVATION',
        'currency': 'ETB',
        'budget': 1500000.0,
        'startDate': null,
        'plannedEndDate': null,
        'locationAddress': '',
        'locationCity': 'Addis Ababa',
        'locationCountry': 'Ethiopia',
        'realEstateCompanyId': 'org-9',
      });
      expect(find.text('Project "CMC villas" created.'), findsOneWidget);
    });

    testWidgets('a failed create keeps what was typed', (tester) async {
      final c = FakeConstructionService()..failure = const ValidationException('Project type is required');
      await pumpConstruction(tester, const ProjectFormScreen(), c);
      await tester.enterText(find.byKey(const Key('project-name')), 'CMC villas');
      await tester.tap(find.byKey(const Key('project-type')));
      await settle(tester);
      await tester.tap(find.text('Repair').last);
      await settle(tester);
      await tapKey(tester, 'project-save');
      expect(find.text('Project type is required'), findsOneWidget);
      expect(find.text('CMC villas'), findsOneWidget);
    });
  });

  group('project detail', () {
    testWidgets('phases in order; progress and status are saved from sheets', (tester) async {
      final c = FakeConstructionService();
      await pumpConstruction(tester, const ProjectDetailScreen(projectId: 'pr1'), c);
      expect(find.text('1. Foundation'), findsOneWidget);
      expect(find.text('2. Framing'), findsOneWidget);
      expect(tester.getTopLeft(find.text('1. Foundation')).dy, lessThan(tester.getTopLeft(find.text('2. Framing')).dy));

      await tapKey(tester, 'phase-progress-ph2');
      await tester.drag(find.byKey(const Key('completion-slider')), const Offset(120, 0));
      await settle(tester);
      final shown = tester.widget<Text>(find.byKey(const Key('completion-value'))).data!;
      await tapKey(tester, 'completion-submit');
      expect(c.calls.last, 'completion:ph2:${shown.replaceAll('%', '')}');

      c.failure = const ValidationException('Cannot complete a cancelled project');
      await tapKey(tester, 'project-status');
      await tapKey(tester, 'status-COMPLETED');
      await tapKey(tester, 'status-submit');
      expect(find.text('Cannot complete a cancelled project'), findsOneWidget);
      c.failure = null;
      await tapKey(tester, 'status-submit');
      expect(c.calls.last, 'status:pr1:COMPLETED');
      expect(find.text('Status changed to Completed.'), findsOneWidget);
    });

    testWidgets('adds a phase with the next order number and the project id', (tester) async {
      final c = FakeConstructionService();
      await pumpConstruction(tester, const ProjectDetailScreen(projectId: 'pr1'), c);
      await tapKey(tester, 'phase-add');
      expect(find.text('3'), findsOneWidget);
      await tester.enterText(find.byKey(const Key('phase-name')), 'Roofing');
      await tester.tap(find.byKey(const Key('phase-type')));
      await settle(tester);
      await tester.tap(find.text('Roofing').last);
      await settle(tester);
      await tapKey(tester, 'phase-save');
      expect(c.calls.last, 'addPhase:pr1');
      expect(c.bodies.single['projectId'], 'pr1');
      expect(c.bodies.single['sequence'], 3);
      expect(c.bodies.single['type'], 'ROOFING');
      expect(find.text('Phase added.'), findsOneWidget);
    });

    testWidgets('waiting for the company admin: the project and its phases show, nothing can be changed', (tester) async {
      await pumpConstruction(tester, const ProjectDetailScreen(projectId: 'pr1'), FakeConstructionService(),
          pendingJoin: const JoinRequest(id: 'j1', organizationId: 'o1', status: 'PENDING'));
      expect(find.text('Bole Heights'), findsOneWidget);
      expect(find.text('1. Foundation'), findsOneWidget);
      expect(find.byKey(const Key('project-orders')), findsOneWidget);
      for (final key in ['project-status', 'phase-add', 'phase-progress-ph1', 'phase-edit-ph1', 'phase-progress-ph2', 'phase-edit-ph2']) {
        expect(find.byKey(Key(key)), findsNothing, reason: key);
      }
    });

    testWidgets('project orders open the buyer order page', (tester) async {
      await pumpConstruction(tester, const ProjectDetailScreen(projectId: 'pr1'), FakeConstructionService());
      await tapKey(tester, 'project-orders');
      expect(find.text('ORD-2026-00o1'), findsOneWidget);
      await tapKey(tester, 'project-order-o1');
      expect(find.byType(ProductOrderDetailScreen), findsOneWidget);
    });

    testWidgets('the project orders are read again on the way back from one', (tester) async {
      final c = FakeConstructionService();
      await pumpConstruction(tester, const ProjectOrdersScreen(projectId: 'pr1'), c);
      expect(find.text('Placed'), findsOneWidget);
      await tapKey(tester, 'project-order-o1');
      // The buyer cancelled the order on its page.
      c.projectOrderRows = [sellerOrder(status: 'CANCELLED')];
      Navigator.of(tester.element(find.byType(ProductOrderDetailScreen))).pop();
      await settle(tester);
      expect(find.text('Placed'), findsNothing);
      expect(find.text('Cancelled'), findsOneWidget);
    });
  });

  group('inventory', () {
    testWidgets('highlights low stock and takes stock out as a negative change', (tester) async {
      final c = FakeConstructionService();
      await pumpConstruction(tester, const MaterialInventoryScreen(), c);
      expect(find.text('1 materials at or below their minimum stock'), findsOneWidget);
      expect(find.text('Low stock'), findsOneWidget);
      await tapKey(tester, 'inventory-low');
      expect(find.byKey(const Key('inventory-i2')), findsNothing);

      await tapKey(tester, 'inventory-adjust-i1');
      await tester.tap(find.text('Take out'));
      await settle(tester);
      await tester.enterText(find.byKey(const Key('adjust-quantity')), '60');
      await tapKey(tester, 'adjust-submit');
      expect(find.text('Only 40 on hand.'), findsOneWidget);
      await tester.enterText(find.byKey(const Key('adjust-quantity')), '15');
      await tester.enterText(find.byKey(const Key('adjust-reason')), 'Used on floor 3');
      await tapKey(tester, 'adjust-submit');
      expect(c.calls.last, 'adjust:i1:-15.0:Used on floor 3');
      expect(find.text('Cement 42.5N is now 25 bag.'), findsOneWidget);
    });

    testWidgets('"set to" sends the difference; a failure stays in the sheet', (tester) async {
      final c = FakeConstructionService()..failure = const ValidationException('Cannot adjust inventory below zero');
      await pumpConstruction(tester, const MaterialInventoryScreen(), c);
      await tapKey(tester, 'inventory-adjust-i1');
      await tester.tap(find.text('Set to'));
      await settle(tester);
      await tester.enterText(find.byKey(const Key('adjust-quantity')), '100');
      await tapKey(tester, 'adjust-submit');
      expect(find.text('Cannot adjust inventory below zero'), findsOneWidget);
      expect(find.text('100'), findsOneWidget);
      c.failure = null;
      await tapKey(tester, 'adjust-submit');
      expect(c.calls.last, 'adjust:i1:60.0:');
    });
  });

  group('material orders', () {
    testWidgets('a supplier sees the orders sent to it, filtered by status, and opens one', (tester) async {
      final c = FakeConstructionService();
      await pumpConstruction(tester, const MaterialOrdersScreen(), c, roles: ['SUPPLIER'], organization: abay);
      expect(c.calls.first, 'orders:::sup-1:20');
      expect(find.text('MO-m1'), findsOneWidget);
      await tester.ensureVisible(find.text('Delivered').first);
      await settle(tester);
      await tester.tap(find.text('Delivered').first);
      await settle(tester);
      expect(c.calls.last, 'orders:DELIVERED::sup-1:20');
      await tapKey(tester, 'material-order-m2');
      expect(find.byType(MaterialOrderDetailScreen), findsOneWidget);
      expect(find.text('Items (1)'), findsOneWidget);
    });

    testWidgets('the supplier moves an order on, and a refusal is shown on the page', (tester) async {
      final c = FakeConstructionService();
      await pumpConstruction(tester, const MaterialOrdersScreen(), c, roles: ['SUPPLIER'], organization: abay);
      await tapKey(tester, 'material-order-m1');
      // The supplier confirms; recording what arrived is for the ordering side.
      expect(find.byKey(const Key('receive-it1')), findsNothing);
      await tester.ensureVisible(find.byKey(const Key('order-step-CONFIRMED')));
      await tapKey(tester, 'order-step-CONFIRMED');
      expect(c.calls, contains('orderStatus:m1:CONFIRMED'));
      // The page now offers the next step, and the list behind it was read again.
      expect(find.byKey(const Key('order-step-PROCESSING')), findsOneWidget);
      expect(c.calls.last, startsWith('orders:'));

      c.orderActionFails = const ApiException('You are not allowed to set this order to PROCESSING');
      await tester.ensureVisible(find.byKey(const Key('order-step-PROCESSING')));
      await tapKey(tester, 'order-step-PROCESSING');
      expect(find.textContaining('not allowed'), findsOneWidget);
    });

    testWidgets('the ordering side records what arrived, never more than was ordered, and cancelling asks first', (tester) async {
      final c = FakeConstructionService();
      await pumpConstruction(tester, const MaterialOrdersScreen(), c);
      await tapKey(tester, 'material-order-m2'); // delivered
      expect(find.byKey(const Key('order-step-CONFIRMED')), findsNothing);
      await tapKey(tester, 'receive-it1');
      await tester.enterText(find.byKey(const Key('receive-qty')), '50');
      await tapKey(tester, 'receive-save');
      expect(find.text('Enter how many arrived: no more than were ordered.'), findsOneWidget);
      expect(c.calls.where((x) => x.startsWith('orderReceive')), isEmpty);

      await tapKey(tester, 'receive-it1');
      await tester.enterText(find.byKey(const Key('receive-qty')), '15');
      await tapKey(tester, 'receive-save');
      expect(c.calls, contains('orderReceive:m2:it1:15.0'));
      expect(find.textContaining('15 received'), findsOneWidget);
    });

    testWidgets('cancelling an order asks first', (tester) async {
      final c = FakeConstructionService();
      await pumpConstruction(tester, const MaterialOrdersScreen(), c);
      await tapKey(tester, 'material-order-m1'); // waiting for the supplier
      await tester.ensureVisible(find.byKey(const Key('order-step-CANCELLED')));
      await tapKey(tester, 'order-step-CANCELLED');
      await tester.tap(find.text('Not now'));
      await settle(tester);
      expect(c.calls.where((x) => x.startsWith('orderStatus')), isEmpty);

      await tapKey(tester, 'order-step-CANCELLED');
      await tapKey(tester, 'confirm-yes');
      expect(c.calls, contains('orderStatus:m1:CANCELLED'));
    });

    testWidgets('a developer can filter by project', (tester) async {
      final c = FakeConstructionService();
      await pumpConstruction(tester, const MaterialOrdersScreen(), c);
      expect(c.calls.where((x) => x.startsWith('orders')).first, 'orders::::20');
      await tester.tap(find.byKey(const Key('material-order-project')));
      await settle(tester);
      await tester.tap(find.text('Bole Heights').last);
      await settle(tester);
      expect(c.calls.last, 'orders::pr1::20');
    });
  });

  testWidgets('supplier dashboard shows the figures, recent orders and stock', (tester) async {
    final c = FakeConstructionService();
    await pumpConstruction(tester, const SupplierDashboardScreen(), c, roles: ['SUPPLIER'], organization: abay);
    expect(find.byKey(const Key('supplier-name')), findsOneWidget);
    expect(find.descendant(of: find.byKey(const Key('kpi-total-orders')), matching: find.text('3')), findsOneWidget);
    expect(find.descendant(of: find.byKey(const Key('kpi-pending-orders')), matching: find.text('1')), findsOneWidget);
    expect(find.descendant(of: find.byKey(const Key('kpi-processing-orders')), matching: find.text('1')), findsOneWidget);
    expect(find.descendant(of: find.byKey(const Key('kpi-revenue')), matching: find.text('ETB 5,000')), findsOneWidget);
    expect(c.calls, containsAll(['orders:::sup-1:10', 'orders:::sup-1:1000']));
    expect(find.text('Low stock'), findsOneWidget);
    await tapKey(tester, 'supplier-go-inventory');
    expect(find.byType(MaterialInventoryScreen), findsOneWidget);
  });

  testWidgets('supplier dashboard counts again on the way back from the orders, and says so when it cannot', (tester) async {
    final c = FakeConstructionService();
    await pumpConstruction(tester, const SupplierDashboardScreen(), c, roles: ['SUPPLIER'], organization: abay);
    await tapKey(tester, 'kpi-pending-orders');
    expect(find.byType(MaterialOrdersScreen), findsOneWidget);
    // The supplier confirmed the pending order there.
    c.orderRows = [materialOrder(status: 'CONFIRMED'), ...c.orderRows.skip(1)];
    Navigator.of(tester.element(find.byType(MaterialOrdersScreen))).pop();
    await settle(tester);
    expect(find.descendant(of: find.byKey(const Key('kpi-pending-orders')), matching: find.text('0')), findsOneWidget);

    // A re-read that fails keeps the figures and tells the reader.
    await tapKey(tester, 'supplier-go-orders');
    c.listFailure = const ApiException('The server is not answering.');
    Navigator.of(tester.element(find.byType(MaterialOrdersScreen))).pop();
    await settle(tester);
    expect(find.text('The server is not answering.'), findsOneWidget);
    expect(find.descendant(of: find.byKey(const Key('kpi-total-orders')), matching: find.text('3')), findsOneWidget);
  });

  group('service requests', () {
    test('adjust and completion go in the query, as the server reads them', () async {
      final api = RecordingApiClient();
      final s = ConstructionService(api);
      await s.adjustInventory('i1', -15, reason: 'Used on floor 3');
      await s.setPhaseCompletion('pr1', 'ph2', 40);
      await s.setProjectStatus('pr1', 'ON_HOLD');
      expect(api.requests, [
        'PUT /material-inventory/i1/adjust?quantityChange=-15.0&reason=Used+on+floor+3',
        'PUT /construction-projects/pr1/phases/ph2/completion?completionPercentage=40',
        'PUT /construction-projects/pr1/status?status=ON_HOLD',
      ]);
    });
  });
}
