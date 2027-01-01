import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:housing_platform_mobile/core/network/api_client.dart';
import 'package:housing_platform_mobile/core/services/notification_service.dart';
import 'package:housing_platform_mobile/features/workspace/construction/project_detail_screen.dart';
import 'package:housing_platform_mobile/features/notifications/notifications_screen.dart';
import 'package:housing_platform_mobile/features/orders/screens/my_quotes_screen.dart';
import 'package:housing_platform_mobile/features/orders/screens/product_order_detail_screen.dart';
import 'package:housing_platform_mobile/features/purchase/screens/purchase_order_detail_screen.dart';
import 'package:housing_platform_mobile/features/workspace/screens/seller_order_detail_screen.dart';

class FakeNotifications extends NotificationService {
  FakeNotifications() : super(ApiClient());
  List<AppNotification> items = [];
  Object? failure;
  final read = <String>[];
  bool allRead = false;
  @override
  Future<List<AppNotification>> list({int size = 30}) async => failure != null ? throw failure! : items;
  @override
  Future<int> unreadCount() async => items.where((n) => !n.isRead).length;
  @override
  Future<void> markRead(String id) async => read.add(id);
  @override
  Future<void> markAllRead() async => allRead = true;
}

Future<void> pump(WidgetTester tester, FakeNotifications service) async {
  await tester.pumpWidget(ProviderScope(
    overrides: [notificationServiceProvider.overrideWithValue(service)],
    child: const MaterialApp(home: NotificationsScreen()),
  ));
  await tester.pumpAndSettle();
}

void main() {
  test('a notification leads to the screen the app has for its address, or to none', () {
    expect(screenForNotification('/workspace/purchases/o1'), isA<PurchaseOrderDetailScreen>());
    expect(screenForNotification('/workspace/marketplace/my-orders/m1'), isA<ProductOrderDetailScreen>());
    expect(screenForNotification('/workspace/marketplace/orders/m2'), isA<SellerOrderDetailScreen>());
    expect(screenForNotification('/workspace/construction/projects/pr1'), isA<ProjectDetailScreen>());
    expect(screenForNotification('/workspace/marketplace/my-quotes/q1'), isA<MyQuotesScreen>());
    // An older notification keeps the address it was written with.
    expect(screenForNotification('/my/orders/m1'), isA<ProductOrderDetailScreen>());
    expect(screenForNotification('/seller/orders/m2'), isA<SellerOrderDetailScreen>());
    expect(screenForNotification('/my/purchases/o1'), isA<PurchaseOrderDetailScreen>());
    expect(screenForNotification('/workspace/somewhere/else'), isNull);
    expect(screenForNotification(null), isNull);
  });

  test('a notification is read from what the server sends', () {
    final n = AppNotification.fromJson({'id': 'n1', 'title': 'Order accepted', 'message': 'PPO-1', 'isRead': false, 'actionUrl': '/workspace/purchases/o1', 'createdAt': '2026-12-19T09:00:00'});
    expect(n.isRead, isFalse);
    expect(n.createdAt, DateTime(2026, 12, 19, 9));
    expect(n.read().isRead, isTrue);
  });

  testWidgets('lists notifications; opening one marks it read; all can be marked read', (tester) async {
    final service = FakeNotifications()
      ..items = const [
        AppNotification(id: 'n1', title: 'Something new', message: 'No screen for this one', actionUrl: '/workspace/somewhere/else'),
        AppNotification(id: 'n2', title: 'Quote answered', message: 'Abay Cement sent a quote', isRead: true),
      ];
    await pump(tester, service);
    expect(find.text('Something new'), findsOneWidget);
    expect(find.text('Quote answered'), findsOneWidget);
    expect(find.byKey(const Key('notifications-read-all')), findsOneWidget);

    await tester.tap(find.byKey(const Key('notification-n1')));
    await tester.pumpAndSettle();
    expect(service.read, ['n1']);
    // Nothing is unread any more, so there is nothing left to mark.
    expect(find.byKey(const Key('notifications-read-all')), findsNothing);
  });

  testWidgets('marks everything read', (tester) async {
    final service = FakeNotifications()..items = const [AppNotification(id: 'n1', title: 'Order accepted', message: 'PPO-1')];
    await pump(tester, service);
    await tester.tap(find.byKey(const Key('notifications-read-all')));
    await tester.pumpAndSettle();
    expect(service.allRead, isTrue);
    expect(find.byKey(const Key('notifications-read-all')), findsNothing);
  });

  testWidgets('says so when there is nothing', (tester) async {
    await pump(tester, FakeNotifications());
    expect(find.text('Nothing yet'), findsOneWidget);
  });

  testWidgets('says so when the list cannot be read', (tester) async {
    await pump(tester, FakeNotifications()..failure = Exception('offline'));
    expect(find.text('Could not load your notifications'), findsOneWidget);
    expect(find.text('offline'), findsOneWidget);
  });
}
