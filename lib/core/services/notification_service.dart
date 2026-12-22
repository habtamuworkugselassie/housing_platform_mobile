import 'package:housing_platform_mobile/core/utils/server_time.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../network/api_client.dart';
import '../providers/auth_provider.dart';

/// Something the platform told this account: an order moved on, a payment arrived, a quote was
/// answered. [actionUrl] is the website's address for where it is dealt with.
class AppNotification {
  final String id;
  final String title;
  final String message;
  final bool isRead;
  final String? actionUrl;
  final DateTime? createdAt;

  const AppNotification({required this.id, required this.title, required this.message, this.isRead = false, this.actionUrl, this.createdAt});

  factory AppNotification.fromJson(Map<String, dynamic> j) => AppNotification(
        id: '${j['id']}',
        title: '${j['title'] ?? ''}',
        message: '${j['message'] ?? ''}',
        isRead: j['isRead'] == true,
        actionUrl: j['actionUrl'] as String?,
        createdAt: serverTime(j['createdAt']),
      );

  AppNotification read() => AppNotification(id: id, title: title, message: message, isRead: true, actionUrl: actionUrl, createdAt: createdAt);
}

/// The account's notifications (`/notifications`): signed-in accounts only.
class NotificationService {
  final ApiClient _api;
  NotificationService(this._api);

  Future<List<AppNotification>> list({int size = 30}) async {
    final data = (await _api.get('/notifications', queryParameters: {'page': 0, 'size': size})).data;
    final content = data is Map ? data['content'] : null;
    if (content is! List) return [];
    return content.whereType<Map>().map((e) => AppNotification.fromJson(Map<String, dynamic>.from(e))).toList();
  }

  Future<int> unreadCount() async {
    final data = (await _api.get('/notifications/unread-count')).data;
    return data is num ? data.toInt() : int.tryParse('$data') ?? 0;
  }

  Future<void> markRead(String id) async => _api.put('/notifications/$id/read');

  Future<void> markAllRead() async => _api.put('/notifications/read-all');
}

final notificationServiceProvider = Provider<NotificationService>((ref) => NotificationService(ref.read(apiClientProvider)));

/// How many are unread, for the account menu. A count that cannot be read is simply 0.
final unreadNotificationsProvider = FutureProvider.autoDispose<int>((ref) async {
  if (!ref.watch(authProvider).isAuthenticated) return 0;
  try {
    return await ref.read(notificationServiceProvider).unreadCount();
  } catch (_) {
    return 0;
  }
});
