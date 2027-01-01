import 'package:flutter/material.dart' hide Text;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:housing_platform_mobile/core/i18n/text.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/services/notification_service.dart';
import '../../core/theme/theme.dart';
import '../../core/widgets/custom_back_button.dart';
import '../orders/screens/my_quotes_screen.dart';
import '../orders/screens/product_order_detail_screen.dart';
import '../purchase/screens/purchase_order_detail_screen.dart';
import '../workspace/construction/project_detail_screen.dart';
import '../workspace/screens/seller_order_detail_screen.dart';
import '../workspace/screens/seller_quotes_screen.dart';

/// The screen a notification's address leads to, when the app has one. The addresses are the
/// website's (`/workspace/...`), written by the server; an address the app does not know opens
/// nothing, and the notification is still marked read.
Widget? screenForNotification(String? actionUrl) {
  if (actionUrl == null) return null;
  final path = Uri.tryParse(actionUrl)?.path ?? actionUrl;
  final parts = path.split('/').where((p) => p.isNotEmpty).toList();
  String? after(List<String> prefix) {
    if (parts.length != prefix.length + 1) return null;
    for (var i = 0; i < prefix.length; i++) {
      if (parts[i] != prefix[i]) return null;
    }
    return parts.last;
  }

  // Each kind is tried at its address today and at the one it had before the workspace: a
  // notification keeps the address it was written with.
  final purchase = after(['workspace', 'purchases']) ?? after(['my', 'purchases']);
  if (purchase != null) return PurchaseOrderDetailScreen(orderId: purchase);
  final myOrder = after(['workspace', 'marketplace', 'my-orders']) ?? after(['my', 'orders']);
  if (myOrder != null) return ProductOrderDetailScreen(orderId: myOrder);
  final sellerOrder = after(['workspace', 'marketplace', 'orders']) ?? after(['seller', 'orders']);
  if (sellerOrder != null) return SellerOrderDetailScreen(orderId: sellerOrder);
  if (after(['workspace', 'marketplace', 'my-quotes']) != null) return const MyQuotesScreen();
  if (path == '/workspace/marketplace/quotes') return const SellerQuotesScreen();
  // A construction task or issue given to the person.
  final project = after(['workspace', 'construction', 'projects']);
  if (project != null) return ProjectDetailScreen(projectId: project);
  return null;
}

/// What the platform told this account, newest first.
class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  List<AppNotification> _items = [];
  bool _loading = true;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final items = await ref.read(notificationServiceProvider).list();
      if (mounted) setState(() => _items = items);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _open(AppNotification n) async {
    if (!n.isRead) {
      setState(() => _items = [for (final i in _items) i.id == n.id ? i.read() : i]);
      // Reading it is not worth stopping the person for: a failure shows as unread next time.
      ref.read(notificationServiceProvider).markRead(n.id).then((_) => ref.invalidate(unreadNotificationsProvider)).catchError((_) {});
    }
    final screen = screenForNotification(n.actionUrl);
    if (screen != null && mounted) {
      await Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
    }
  }

  Future<void> _readAll() async {
    setState(() => _busy = true);
    try {
      await ref.read(notificationServiceProvider).markAllRead();
      ref.invalidate(unreadNotificationsProvider);
      if (mounted) setState(() => _items = [for (final i in _items) i.read()]);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final anyUnread = _items.any((n) => !n.isRead);
    return Scaffold(
      appBar: AppBar(
        leading: const CustomBackButton(),
        title: const Text('Notifications'),
        actions: [
          if (anyUnread)
            TextButton(
              key: const Key('notifications-read-all'),
              onPressed: _busy ? null : _readAll,
              child: const Text('Mark all as read'),
            ),
        ],
      ),
      body: RefreshIndicator(onRefresh: _load, child: _body()),
    );
  }

  Widget _body() {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) return _message(LucideIcons.wifiOff, 'Could not load your notifications', _error!);
    if (_items.isEmpty) {
      return _message(LucideIcons.bell, 'Nothing yet', 'Updates on your orders, payments and quotes appear here.');
    }
    return ListView.separated(
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemCount: _items.length,
      separatorBuilder: (_, __) => const Divider(height: 1),
      itemBuilder: (_, i) {
        final n = _items[i];
        return ListTile(
          key: Key('notification-${n.id}'),
          leading: Icon(n.isRead ? LucideIcons.bell : LucideIcons.bellRing, color: n.isRead ? AppTheme.textSecondary : AppTheme.primaryColor, size: 20),
          title: Text(n.title, style: TextStyle(fontWeight: n.isRead ? FontWeight.w600 : FontWeight.w800, color: AppTheme.textPrimary)),
          subtitle: Text(n.message, style: const TextStyle(color: AppTheme.textSecondary)),
          trailing: screenForNotification(n.actionUrl) == null ? null : const Icon(LucideIcons.chevronRight, size: 18, color: AppTheme.textSecondary),
          onTap: () => _open(n),
        );
      },
    );
  }

  Widget _message(IconData icon, String title, String text) => ListView(
        children: [
          const SizedBox(height: 120),
          Icon(icon, size: 44, color: AppTheme.textSecondary),
          const SizedBox(height: 12),
          Center(child: Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppTheme.textPrimary))),
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32),
            child: Text(text, textAlign: TextAlign.center, style: const TextStyle(color: AppTheme.textSecondary)),
          ),
        ],
      );
}
